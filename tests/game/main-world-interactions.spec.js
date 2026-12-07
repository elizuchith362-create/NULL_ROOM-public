const { test, expect } = require('@playwright/test');
const fs = require('node:fs');
const path = require('node:path');

const SCRIPT_PATH = path.resolve(__dirname, '../../.github/workflows/main_world.gd');
const SCENE_PATH = path.resolve(__dirname, '../../.github/workflows/main_world.tscn');
const HOST_PATH = path.resolve(__dirname, '../../godot/nullroom_godot_host.js');

test('Godot bedroom uses a large virtual joystick and contextual interaction button', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');

  expect(script).toContain('VirtualJoystickBase');
  expect(script).toContain('VirtualJoystickKnob');
  expect(script).toContain('JOYSTICK_RADIUS');
  expect(script).toContain('_update_virtual_joystick(event.position)');
  expect(script).toContain('interaction_button.visible = can_interact');
  expect(script).toContain('computer_requested.connect(_open_computer_terminal)');
  expect(script).toContain('_notify_web_host("world-ready")');
  expect(script).not.toContain('["↑", Vector2(104, -190)');
});

test('Godot bedroom scene wires every existing interactable and keeps the single bedside light', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const interactables = [
    'computer', 'door', 'lamp', 'wardrobe', 'mirror', 'clock',
    'bookshelf', 'window', 'nightstand', 'desk', 'bed'
  ];

  for (const name of interactables) {
    expect(script, name + ' interaction handler').toContain(name + '_interaction');
    expect(scene, name + ' interaction area').toContain('groups = ["' + name + '_interaction"]');
  }

  expect((scene.match(/type="OmniLight3D"/g) || []).length).toBe(1);
  expect(scene).toContain('fog_mode = 1');
  expect(scene).not.toContain('VolumetricFog');
});

test('Godot computer launch synchronizes the existing game iframe and its movement mode', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const host = fs.readFileSync(HOST_PATH, 'utf8');

  expect(script).toContain('nullroom_move_mode');
  expect(script).toContain('_toggle_game_move_mode');
  expect(script).toContain('_is_web_game_bridge_enabled()');
  expect(host).toContain('syncLegacyGameActive(true)');
  expect(host).toContain("type: 'nullroom-game-active'");
  expect(host).toContain("localStorage.getItem('nullroom_move_mode')");
});

test('Godot bedroom delegates chapter progression to the original story system', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const index = fs.readFileSync(path.resolve(__dirname, '../../index.html'), 'utf8');

  expect(index).toContain('window.NULLROOM_LEGACY_STORY');
  expect(index).toContain('startWardrobeChapterEvent()');
  expect(index).toContain('startClockChapterEvent()');
  expect(index).toContain('startComputerChapter4Event()');
  expect(index).toContain('setWardrobeOpened(value)');
  expect(script).toContain('_legacy_story_flag("dark_ruins_level2_complete")');
  expect(script).toContain('_call_legacy_story("startWardrobeChapterEvent")');
  expect(script).toContain('_call_legacy_story("startClockChapterEvent")');
  expect(script).toContain('_call_legacy_story("startComputerChapter4Event")');
  expect(script).toContain('window.parent.NULLROOM_LEGACY_STORY');
});

test('Godot interaction dialogs release the mouse and can be dismissed with Escape', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');

  expect(script).toContain('func _close_inspection_panel()');
  expect(script).toContain('event.keycode == KEY_ESCAPE and _is_modal_open()');
  expect(script).toContain('Input.mouse_mode = Input.MOUSE_MODE_VISIBLE');
  expect(script).toContain('Input.mouse_mode = Input.MOUSE_MODE_CAPTURED');
});

test('Godot interaction and computer panels adapt to narrow mobile viewports', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');

  expect(script).toContain('func _get_modal_panel_width()');
  expect(script).toContain('viewport_width - 32.0');
  expect(script).toContain('inspection_panel.offset_left = -panel_width * 0.5');
  expect(script).toContain('computer_panel.offset_right = panel_width * 0.5');
  expect(script).toContain('maxf(160.0, panel_width - 48.0)');
  expect(script).not.toContain('inspection_panel.offset_left = -220');
  expect(script).not.toContain('computer_panel.offset_right = 220');
});
