#!/usr/bin/env python3
"""Stage opt-in Web text overrides without changing gameplay data or source defaults."""
from __future__ import annotations
import argparse
import hashlib
import json
import re
import subprocess
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
MARK = 'const NullRoomAuthorText = preload("res://nullroom_author_text.gd")'
ID = re.compile(r'(?:room\.(?:godot|loader|web)|ruins)\.[0-9a-f]{16}\Z')
CJK = re.compile(r'[\u3400-\u9fff]')
TOKEN = re.compile(r'"(?:[^"\\\r\n]|\\.)*"|\#.*')
FUNCTION = re.compile(r'^(?:static )?func ([a-zA-Z0-9_]+)\(')
FORMAT = re.compile(r'%(?!%)\d*(?:\.\d+)?[bcdeEfFgGosuxX]')
SOURCES = ('main_world.gd', 'title_screen.gd')


def read_defaults(path: Path) -> dict[str, str]:
    if not path.is_file():
        return {}
    payload = json.loads(path.read_text(encoding='utf-8'))
    if not isinstance(payload, dict) or payload.get('version') != 1 or not isinstance(payload.get('overrides'), dict):
        raise ValueError('Required schema: {version:1,overrides:{id:text}}')
    changes = payload['overrides']
    if any(not ID.fullmatch(k) or not isinstance(v,str) or len(v)>8000 for k,v in changes.items()):
        raise ValueError('Invalid ID, non-text value or entry over 8,000 characters')
    return changes


class GDScriptText:
    def __init__(self, defaults):
        self.defaults = defaults
        self.entries = {}

    def compile(self, path, text):
        title = path.name == 'title_screen.gd'
        func = ''
        result = []
        for line in text.splitlines(keepends=True):
            match = FUNCTION.match(line)
            if match:
                func = match[1]
            room_story = (
                func in {'_interact_with_target','_interact_with_locked_door','_toggle_bedside_lamp',
                         '_show_mirror_choice_dialogue','_on_mirror_choice_selected','_show_wardrobe_panel',
                         '_toggle_window_blind','_start_clock_chapter_event'}
                or bool(re.search(r'_show_interaction_text\(|["\'](?:text|display_name)["\']\s*:',line))
            )
            desktop = func.startswith(('_build_computer_', '_open_computer_terminal','_refresh_computer_desktop','_game_move_mode_label','_computer_set_start_menu'))
            hud = func in {'_build_hud','_build_mobile_controls', '_set_interaction_hint','_process'} and (
                '.text' in line or 'hint_text' in line or 'button_text' in line or 'mirror_choice_labels' in line
            )
            in_title = title and func and ('.text' in line or 'var labels' in line or '.tooltip_text' in line)
            if not (in_title if title else room_story or desktop or hud):
                result.append(line)
                continue
            # Avoid conditions, paths, internal tags, format strings, and status or variant identifiers.
            if re.search(r'\.(?:contains|begins_with|ends_with|is_in_group|find)\(|\b(?:print|push_warning|push_error)\(|[!=]=\s*"', line) and not ('_show_interaction_text(' in line):
                result.append(line)
                continue
            spans=[]
            for token in TOKEN.finditer(line):
                raw=token.group()
                if raw.startswith('#'):
                    break
                try:
                    value = json.loads(raw)
                except ValueError:
                    continue
                if not CJK.search(value) or FORMAT.search(value) or value.startswith(('res://','user://')):
                    continue
                group=('Godot · 标题与设置' if title else '主世界 · 电脑桌面' if desktop else
                       '主世界 · 操作提示' if hud else
                       '主世界 · 时钟' if 'clock' in func else
                       '主世界 · 镜子' if 'mirror' in func else
                       '主世界 · 衣柜' if 'wardrobe' in func else
                       '主世界 · 卧室调查')
                key='room.godot.'+hashlib.sha256(value.encode()).hexdigest()[:16]
                default=self.defaults.get(key,value)
                self.entries.setdefault(key,dict(id=key,group=group,label=func.lstrip('_'),text=default))
                spans.append((token.start(),token.end(),f'NullRoomAuthorText.lookup("{key}", {json.dumps(default,ensure_ascii=False)})'))
            for a,b,sub in reversed(spans):
                line=line[:a]+sub+line[b:]
            result.append(line)
        if MARK in text:
            raise ValueError(f'{path} already compiled')
        result.insert(1, '\n' + MARK + '\n')
        return ''.join(result)


def main():
    ap=argparse.ArgumentParser()
    sub=ap.add_subparsers(dest='mode',required=True)
    gp=sub.add_parser('godot')
    gp.add_argument('target', type=Path)
    gp.add_argument('--inventory', type=Path)
    web=sub.add_parser('web')
    web.add_argument('target', type=Path)
    web.add_argument('--inventory', type=Path)
    args=ap.parse_args()
    defaults=read_defaults(ROOT/'game-text-overrides.json')
    stage=GDScriptText(defaults)
    for name in (() if args.mode == 'web' and args.inventory else SOURCES):
        source=ROOT/'.github/workflows'/name
        if args.mode == 'godot':
            dest=args.target/name
            prepared=stage.compile(dest,dest.read_text(encoding='utf-8'))
            dest.write_text(prepared,encoding='utf-8')
        else:
            stage.compile(source,source.read_text(encoding='utf-8'))
    if args.mode == 'godot' and args.inventory:
        args.inventory.parent.mkdir(parents=True,exist_ok=True)
        args.inventory.write_text(json.dumps(list(stage.entries.values()), ensure_ascii=False),encoding='utf-8')
    if args.mode == 'web':
        with tempfile.TemporaryDirectory() as temp:
            records=Path(temp)/'entries.json'
            draft=Path(temp)/'defaults.json'
            draft.write_text(json.dumps(defaults,ensure_ascii=False),encoding='utf-8')
            subprocess.run(['node', str(ROOT/'scripts/compile_web_text.cjs'), str(args.target),str(args.target),str(records),str(draft)],check=True)
            browser_entries=json.loads(records.read_text(encoding='utf-8'))
        native_entries=json.loads(args.inventory.read_text(encoding='utf-8')) if args.inventory else list(stage.entries.values())
        entries=sorted([*native_entries,*browser_entries],key=lambda e:(e['group'],e['label'],e['id']))
        unknown=set(defaults)-{entry['id'] for entry in entries}
        if unknown:
            raise ValueError('Published override contains unknown entries: '+', '.join(sorted(unknown)))
        target=args.target/'tools/text-editor/catalog.json'
        target.parent.mkdir(parents=True,exist_ok=True)
        target.write_text(json.dumps(dict(version=1,entries=entries),indent=2,ensure_ascii=False)+'\n',encoding='utf-8')
        print(len(entries),'authored entries')


if __name__ == '__main__':
    main()
