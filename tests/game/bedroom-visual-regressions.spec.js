const { test, expect } = require('@playwright/test');
const fs = require('node:fs');
const path = require('node:path');

const SCRIPT_PATH = path.resolve(__dirname, '../../.github/workflows/main_world.gd');
const SCENE_PATH = path.resolve(__dirname, '../../.github/workflows/main_world.tscn');

test('窗帘始终有可用的室内布帘，并支持重复升降', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const readyBlock = script.slice(script.indexOf('func _ready()'), script.indexOf('func _process('));
  const curtainSetup = script.slice(
    script.indexOf('func _setup_imported_window_visual()'),
    script.indexOf('func _setup_legacy_computer_screen()')
  );
  const curtainFallback = script.slice(
    script.indexOf('func _setup_fallback_window_blind()'),
    script.indexOf('func _toggle_window_blind()')
  );
  const curtainToggle = script.slice(
    script.indexOf('func _toggle_window_blind()'),
    script.indexOf('func _toggle_wardrobe_interaction()')
  );

  expect(scene).toContain('[node name="LeftWall" type="StaticBody3D" parent="Room"]');
  expect(scene).toContain('[node name="LeftWallFront" type="StaticBody3D" parent="Room"]');
  expect(scene).toContain('[node name="LeftWallSill" type="StaticBody3D" parent="Room"]');
  expect(scene).toContain('[node name="LeftWallHeader" type="StaticBody3D" parent="Room"]');
  expect(scene).toMatch(/id="LeftWallRearMesh"\]\nsize = Vector3\(0\.428571, 2\.6, 2\.74\)/);
  expect(scene).toMatch(/id="LeftWallFrontMesh"\]\nsize = Vector3\(0\.428571, 2\.6, 4\.74\)/);
  expect(scene).toMatch(/id="LeftWallSillMesh"\]\nsize = Vector3\(0\.428571, 0\.69, 2\.52\)/);
  expect(scene).toMatch(/id="LeftWallHeaderMesh"\]\nsize = Vector3\(0\.428571, 0\.09, 2\.52\)/);

  expect(readyBlock).toContain('_setup_imported_window_visual()');
  expect(readyBlock).toContain('if window_blind_mesh == null:');
  expect(readyBlock).toContain('_setup_fallback_window_blind()');
  expect(curtainSetup).toContain('fitted_window_center.x = wall_inner_face_x + aperture_depth_world * 0.5 + 0.005');
  expect(script).toContain('player.rotation.y = atan2(-direction.x, -direction.z)');
  expect(curtainSetup).toContain('roller_root.global_position = Vector3(');
  expect(curtainSetup).toContain('wall_inner_face_x + aperture_depth_world');
  expect(curtainSetup).toContain(') + 0.08');
  expect(curtainSetup).toContain('roller_root.global_rotation = curtains.global_rotation');
  expect(curtainSetup).not.toContain('roller_root.position.z = (');

  expect(curtainFallback).toContain('Room/LeftWall/Collision');
  expect(curtainFallback).toContain('Room/LeftWallSill/Collision');
  expect(curtainFallback).toContain('Room/LeftWallHeader/Collision');
  expect(curtainFallback).toContain('curtain_root.global_position = Vector3(');
  expect(curtainFallback).toContain('window_blind_mesh = cloth');

  expect(curtainToggle).toContain('window_blind_raised_position if window_blind_is_raised else window_blind_lowered_position');
  expect(curtainToggle).toContain('tween_property(window_blind_mesh, "position", target_position, 0.82)');
  expect(curtainToggle).toContain('tween_property(window_blind_mesh, "scale:y", target_scale_y, 0.82)');
  expect(curtainToggle).toContain('target_scale_y := 0.07 if window_blind_is_raised else 1.0');
});

test('衣柜双门铰链落在门板背侧，错误切分会触发动画备用结构', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const wardrobeSetup = script.slice(
    script.indexOf('func _setup_imported_wardrobe_visual()'),
    script.indexOf('func _add_wardrobe_box(')
  );
  const wardrobeFallback = script.slice(
    script.indexOf('func _activate_animated_wardrobe_fallback('),
    script.indexOf('func _setup_imported_wardrobe_visual(')
  );
  const wardrobeAnimation = script.slice(
    script.indexOf('func _set_wardrobe_visual_state('),
    script.indexOf('func _remove_window_moon_geometry(')
  );

  expect(wardrobeSetup).toContain('left_hinge_depth_z := left_door_bounds.position.z + left_door_bounds.size.z * 0.06');
  expect(wardrobeSetup).toContain('right_hinge_depth_z := right_door_bounds.position.z + right_door_bounds.size.z * 0.06');
  expect(wardrobeSetup).toContain('left_hinge_depth_z * WARDROBE_MODEL_SCALE.z');
  expect(wardrobeSetup).toContain('right_hinge_depth_z * WARDROBE_MODEL_SCALE.z');
  expect(wardrobeSetup).not.toContain('left_front_hinge_z');
  expect(wardrobeSetup).not.toContain('right_front_hinge_z');

  expect(wardrobeSetup).toContain('minimum_leaf_width := source_bounds.size.x * 0.25');
  expect(wardrobeSetup).toContain('minimum_leaf_height := source_bounds.size.y * 0.65');
  expect(wardrobeSetup).toContain('extracted door leaves failed geometric validation');
  expect(wardrobeAnimation).toContain('_activate_animated_wardrobe_fallback(wardrobe, "door pivots were unavailable when interaction started")');
  expect(wardrobeAnimation).toContain('not is_instance_valid(wardrobe_left_door_pivot)');
  expect(wardrobeAnimation).toContain('not is_instance_valid(wardrobe_right_door_pivot)');
  expect(wardrobeFallback).toContain('child_name.begins_with("WardrobeDoor")');
  expect(wardrobeFallback).toContain('child_name == "WardrobeTopTrim"');
  expect(wardrobeFallback).toContain('wardrobe_imported_closed_model.visible = false');
  expect(wardrobeAnimation).toContain('wardrobe_left_door_pivot, "rotation_degrees:y"');
  expect(wardrobeAnimation).toContain('wardrobe_right_door_pivot, "rotation_degrees:y"');
});

test('电脑模型按桌面父级缩放补偿比例并居中', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const computerSetup = script.slice(
    script.indexOf('func _setup_imported_computer_set_visual()'),
    script.indexOf('func _find_imported_array_mesh(')
  );
  const interactionFit = script.slice(
    script.indexOf('func _fit_furniture_interaction_bounds()'),
    script.indexOf('func _get_interaction_target_range(')
  );

  expect(script).toContain('COMPUTER_SET_SCALE := Vector3(2.10, 1.75, 1.12)');
  expect(script).toContain('COMPUTER_SET_ALIGNMENT_X: float = 0.289');
  expect(script).toContain('COMPUTER_SET_DEPTH_ALIGNMENT_Z: float = -0.074');
  expect(computerSetup).toContain('computer_set.position = Vector3(COMPUTER_SET_ALIGNMENT_X, COMPUTER_SET_TABLETOP_Y, COMPUTER_SET_DEPTH_ALIGNMENT_Z)');
  expect(computerSetup).toContain('computer_set.scale = COMPUTER_SET_SCALE');
  expect(computerSetup).toContain('computer_interaction.position = Vector3(0.02, 1.28, 0.22)');
  expect(computerSetup).toContain('computer_screen_light.position = Vector3(0.02, 1.43, 0.30)');
  expect(interactionFit).toContain('BedroomFurniture/Desk/ImportedVintageComputerSet');
  expect(scene).toContain('[node name="Desk" type="StaticBody3D" parent="BedroomFurniture"]');
});

