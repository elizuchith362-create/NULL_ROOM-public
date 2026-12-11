import pathlib
import sys
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / 'scripts'))

from build_text_catalog import GDScriptText, read_defaults


class CatalogTests(unittest.TestCase):
    def test_only_display_copy_is_processed(self):
        source = ROOT / '.github/workflows/main_world.gd'
        stage = GDScriptText({})
        generated = stage.compile(source, source.read_text())
        self.assertIn('NullRoomAuthorText.lookup(', generated)
        self.assertIn('heading_text.contains("镜")', generated)
        self.assertIn('choice_id": "avoid"', generated)
        self.assertNotIn('NullRoomAuthorText.lookup(', generated.split('func _ready() -> void', 1)[0])

    def test_selected_native_stories_are_included(self):
        source = ROOT / '.github/workflows/main_world.gd'
        stage = GDScriptText({})
        stage.compile(source, source.read_text())
        lines={entry['text'] for entry in stage.entries.values()}
        self.assertIn('你把窗帘放了下来。', lines)
        self.assertIn('别再看了。', lines)
        self.assertTrue(any(line.startswith('雾气中慢慢显出') for line in lines))
        self.assertTrue(any('柜门打开了' in line for line in lines))

    def test_published_values_are_validated(self):
        import tempfile
        with tempfile.TemporaryDirectory() as d:
            file = pathlib.Path(d)/'overrides.json'
            file.write_text('{"version":1,"overrides":{"room.godot.998b176e25b74702":7}}')
            with self.assertRaises(ValueError):
                read_defaults(file)


if __name__ == '__main__':
    unittest.main()
