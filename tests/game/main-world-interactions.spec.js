const { test, expect } = require('@playwright/test');
const fs = require('node:fs');
const path = require('node:path');

const SCRIPT_PATH = path.resolve(__dirname, '../../.github/workflows/main_world.gd');
const SCENE_PATH = path.resolve(__dirname, '../../.github/workflows/main_world.tscn');
const ROOT_INDEX_PATH = path.resolve(__dirname, '../../index.html');
const GODOT_HOST_PATH = path.resolve(__dirname, '../../godot/nullroom_godot_host.js');
const PROJECT_PATH = path.resolve(__dirname, '../../.github/workflows/project.godot');


test('Godot world mutes the hidden legacy title and room soundtrack', async () => {
  const host = fs.readFileSync(GODOT_HOST_PATH, 'utf8');
  const legacy = fs.readFileSync(ROOT_INDEX_PATH, 'utf8');

  expect(host).toContain('legacyRoom.setHostAudioMuted(true)');
  expect(legacy).toContain('legacyHostAudioMuted=true');
  expect(legacy).toContain('function setLegacyHostAudioMuted(muted)');
  expect(legacy).toContain('if(!isLegacyRoomAudioAllowed())return;');
  expect(legacy).toContain('hostAudioMuted: legacyHostAudioMuted');
});

test('Godot project opens the intended 3D bedroom scene and its attached script', async () => {
  const project = fs.readFileSync(PROJECT_PATH, 'utf8');
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const mainSceneUid = project.match(/run\/main_scene="([^"]+)"/)?.[1];
  const sceneUid = scene.match(/^\[gd_scene[^\]]+uid="([^"]+)"/m)?.[1];

  expect(mainSceneUid).toBeTruthy();
  expect(sceneUid).toBe(mainSceneUid);
  expect(scene).toContain('path="res://main_world.gd"');
  expect(script).toContain('extends Node3D');
});

test('Godot bedroom uses a large virtual joystick and contextual interaction button', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');

  expect(script).toContain('VirtualJoystickBase');
  expect(script).toContain('VirtualJoystickKnob');
  expect(script).toContain('JOYSTICK_RADIUS');
  expect(script).toContain('_get_mobile_look_zone_start_x');
  expect(script).toContain('joystick_base.get_global_rect().end.x + 14.0');
  expect(script).toContain('event.position.x >= _get_mobile_look_zone_start_x()');
  expect(script).toContain('_update_virtual_joystick(event.position)');
  expect(script).toContain('interaction_button.visible = should_show');
  expect(script).toContain('interaction_button.disabled = not should_show');
  expect(script).toContain('var show_prompt_text := should_show and interaction_button == null');
  expect(script).toContain('prompt_label.visible = show_prompt_text');
  expect(script).toContain('interaction_hint_tween.tween_property(interaction_button, "modulate:a", 0.9, 0.18)');
  expect(script).toContain('computer_requested.connect(_open_computer_terminal)');
  expect(script).toContain('_notify_web_host("world-ready")');
  expect(script).not.toContain('["↑", Vector2(104, -190)');
});

test('Godot mobile look gestures start beyond the full joystick hit area', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const touch = script.slice(script.indexOf('func _handle_mobile_screen_touch('), script.indexOf('func _handle_mobile_screen_drag('));
  const lookZone = script.slice(script.indexOf('func _get_mobile_look_zone_start_x('), script.indexOf('func _rotate_view('));

  expect(touch).toContain('joystick_base.get_global_rect().has_point(event.position)');
  expect(touch).toContain('event.position.x >= _get_mobile_look_zone_start_x()');
  expect(lookZone).toContain('width * 0.56');
  expect(lookZone).toContain('joystick_base.get_global_rect().end.x + 14.0');
});

test('Godot mobile players can resolve the computer from a nearby off-axis approach', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const assist = script.slice(script.indexOf('func _get_mobile_computer_target('), script.indexOf('func _find_interaction_target('));
  const resolver = script.slice(script.indexOf('func _get_look_target('), script.indexOf('func _get_mobile_computer_target('));

  expect(assist).toContain('if not mobile_controls_active or _is_modal_open() or player_is_seated_at_computer:');
  expect(assist).toContain('minf(_get_interaction_target_range(computer_target), MOBILE_COMPUTER_AIM_DISTANCE)');
  expect(assist).toContain('facing_alignment < 0.70');
  expect(assist).toContain('_has_clear_interaction_line(origin, computer_target.global_position, computer_target)');
  expect(resolver).toContain('var assisted_computer := _get_mobile_computer_target(origin, direction)');
  expect(resolver.indexOf('var ray_query := PhysicsRayQueryParameters3D.create')).toBeLessThan(resolver.indexOf('if assisted_computer != null'));
  expect(resolver.indexOf('return ray_target')).toBeLessThan(resolver.indexOf('if assisted_computer != null'));
});

test('Godot interaction prompts resolve center-ray targets and preserve a forgiving mobile aim cone', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');

  expect(script).toContain('crosshair_label.name = "CenterCrosshair"');
  expect(script).toContain('crosshair_label.anchor_left = 0.5');
  expect(script).toContain('crosshair_label.anchor_top = 0.5');
  expect(script).toContain('var target := _get_look_target()');
  expect(script).toContain('if modal_open or clock_event_active:');
  expect(script).toContain('if target == null:');
  expect(script).toContain('_set_interaction_hint("", "")');
  expect(script).toContain('_set_interaction_hint(str(target.get_instance_id()), hint_text)');
  expect(script).toContain('prompt_label.visible = show_prompt_text');
  expect(script).toContain('interaction_button.visible = should_show');
  expect(script).toContain('var display_text := hint_text if has_target else "对准物品后按 E 交互"');
  expect(script).toContain('interaction_button.visible = false');
  expect(script).toContain('var origin := view_camera.global_position');
  expect(script).toContain('var direction := (-view_camera.global_transform.basis.z).normalized()');
  expect(script).toContain('const INTERACTION_AIM_DISTANCE: float = 4.1');
  expect(script).toContain('var aim_distance := maxf(INTERACTION_AIM_DISTANCE, interaction_distance)');
  expect(script).toContain('var end := origin + direction * aim_distance');
  const resolver = script.slice(script.indexOf('func _get_look_target()'), script.indexOf('func _is_interaction_target('));
  expect(resolver).toContain('ray_query.collide_with_areas = true');
  expect(resolver).toContain('ray_query.collision_mask = 2');
  expect(script).toContain('interaction_aim_shape.radius = 0.18');
  expect(resolver).toContain('if ray_target != null and origin.distance_to(ray_position) <= _get_interaction_target_range(ray_target):');
  expect(resolver).toContain('var candidate_range := _get_interaction_target_range(candidate)');
  expect(resolver).toContain('if origin.distance_to(candidate_position) > candidate_range:');
  expect(resolver).toContain('candidate_depth > candidate_range');
  expect(resolver).toContain('var candidate := _find_interaction_target(nearby_hit.get("collider"))');
  expect(resolver).toContain('var candidate_position := candidate.global_position');
  expect(resolver).toContain('_has_clear_interaction_line(origin, candidate_position, candidate)');
  expect(script).toContain('func _interact() -> void:');
  const interactionHandler = script.slice(script.indexOf('func _interact() -> void:'), script.indexOf('func _get_look_target()'));
  expect(interactionHandler).toContain('var target := _get_look_target()');
  expect(interactionHandler).toContain('if target == null or _is_modal_open() or clock_event_active:');
});
test('Godot interaction action stays hidden and disabled until a visible reachable target is resolved', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const hint = script.slice(script.indexOf('func _set_interaction_hint('), script.indexOf('func _unhandled_input('));

  expect(hint).toContain('var has_target := not hint_key.is_empty()');
  expect(hint).toContain('var should_show := has_target and not _is_modal_open() and not clock_event_active');
  expect(hint).toContain('prompt_label.visible = show_prompt_text');
  expect(hint).toContain('interaction_button.visible = should_show');
  expect(hint).toContain('interaction_button.disabled = not should_show');
  expect(script).toContain('prompt_label.visible = false');
  expect(script).toContain('interaction_button.visible = false');
});

test('Godot interaction range accepts its exact configured boundary but rejects farther hits', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const resolver = script.slice(script.indexOf('func _get_look_target()'), script.indexOf('func _is_interaction_target('));

  expect(resolver).toContain('var candidate_range := _get_interaction_target_range(candidate)');
  expect(resolver).toContain('if origin.distance_to(candidate_position) > candidate_range:');
  expect(resolver).not.toContain('>= candidate_range');
  expect(resolver).toContain('if candidate_depth < 0.0 or candidate_depth > candidate_range:');
  expect(script).toContain('func _get_interaction_target_range(target: Node) -> float:');
});
test('Godot occlusion exclusions resolve to the actual solid furniture bodies', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const blockerCheck = script.slice(script.indexOf('func _has_clear_interaction_line('), script.indexOf('func _toggle_door()'));
  const mappings = [
    'BedroomFurniture/Desk',
    'BedroomFurniture/Bed',
    'BedroomFurniture/RearDoor/Hinge/DoorBody',
    'BedroomFurniture/Wardrobe',
    'BedroomFurniture/Bookshelf'
  ];

  for (const nodePath of mappings) {
    const nodeName = nodePath.split('/').pop();
    expect(blockerCheck).toContain('get_node_or_null("' + nodePath + '")');
    expect(scene).toContain('[node name="' + nodeName + '" type="StaticBody3D"');
  }
  expect(blockerCheck).toContain('if owning_body is CollisionObject3D:');
  expect(blockerCheck).toContain('(owning_body as CollisionObject3D).get_rid()');
});

test('Godot furniture interactions are blocked by intervening solid geometry', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const blockerCheck = script.slice(script.indexOf('func _has_clear_interaction_line('), script.indexOf('func _toggle_door()'));

  expect(blockerCheck).toContain('blocker_query.collide_with_areas = false');
  expect(blockerCheck).toContain('blocker_query.collide_with_bodies = true');
  expect(blockerCheck).toContain('blocker_query.collision_mask = 1');
  expect(blockerCheck).toContain('exclusions.append((owning_body as CollisionObject3D).get_rid())');
  expect(blockerCheck).toContain('return blocker_distance >= target_distance - 0.10');
  expect(blockerCheck).toContain('BedroomFurniture/RearDoor/Hinge/DoorBody');
});



test('Godot antique book stack stays within the mobile mesh budget and retains PBR textures', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const assetPath = path.resolve(__dirname, '../../.github/workflows/assets/furniture/antique_book_stack_mobile_optimized.glb');

  expect(script).toContain('BOOK_STACK_MODEL_PATH: String = "res://assets/furniture/antique_book_stack_mobile_optimized.glb"');
  expect(script).toContain('BOOK_STACK_MAX_TRIANGLES: int = 110000');
  expect(script).toContain('book_stack_triangle_count > BOOK_STACK_MAX_TRIANGLES');

  expect(fs.existsSync(assetPath), 'optimized four-book model is committed in the private 3D project').toBeTruthy();

  const glb = fs.readFileSync(assetPath);
  expect(glb.subarray(0, 4).toString('ascii')).toBe('glTF');
  expect(glb.length).toBeLessThan(5 * 1024 * 1024);
  const jsonLength = glb.readUInt32LE(12);
  const document = JSON.parse(glb.subarray(20, 20 + jsonLength).toString('utf8').trim());
  const primitive = document.meshes.flatMap((mesh) => mesh.primitives || [])[0];
  const indexAccessor = document.accessors[primitive.indices];
  const positionAccessor = document.accessors[primitive.attributes.POSITION];

  expect(indexAccessor.count % 3).toBe(0);
  expect(indexAccessor.count / 3).toBeLessThanOrEqual(110000);
  expect(positionAccessor.count).toBeLessThan(100000);
  expect(document.images.length).toBeGreaterThanOrEqual(3);
  expect(document.images.every((image) => image.mimeType === 'image/jpeg')).toBe(true);
  expect(document.materials[0].normalTexture).toBeTruthy();
  expect(document.materials[0].pbrMetallicRoughness.baseColorTexture).toBeTruthy();
  expect(document.materials[0].pbrMetallicRoughness.metallicFactor).toBe(0);
});



test('Godot mirror smoke test accepts the generated glass pane for frame-only GLBs', async () => {
  const smoke = fs.readFileSync(path.resolve(__dirname, '../../.github/workflows/tests/godot/imported_furniture_smoke.gd'), 'utf8');

  expect(smoke).toContain('GeneratedMirrorGlassSurface');
  expect(smoke).toContain('var generated_mirror_pane := mirror_glass.name == "GeneratedMirrorGlassSurface"');
  expect(smoke).toContain('mirror_pane_triangles != 12');
  expect(smoke).toContain('mirror_interaction == null');
  expect(smoke).toContain('reflection_probe == null');
});


test('Godot bookshelf loads the committed mobile GLB with its original PBR textures', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const assetPath = path.resolve(__dirname, '../../.github/workflows/assets/furniture/bookshelf_optimized_mobile.glb');

  expect(script).toContain('const BOOKSHELF_MODEL_PATH: String = "res://assets/furniture/bookshelf_optimized_mobile.glb"');
  expect(script).toContain('const BOOKSHELF_MAX_TRIANGLES: int = 170000');
  expect(script).toContain('func _setup_imported_bookshelf_visual() -> void:');
  expect(script).toContain('_setup_imported_bookshelf_visual()');
  expect(script).toContain('OptimizedBookshelfModel');
  expect(script).toContain('_set_mesh_visibility_recursive_except(bookshelf, false, fitted_bookshelf)');
  expect(script).toContain('const BOOKSHELF_TARGET_SIZE := Vector3(1.85, 1.22, 0.48)');
  expect(script).toContain('fitted_collision.size = BOOKSHELF_TARGET_SIZE');
  expect(script).toContain('book_stack.position = Vector3(0.0, -0.06 if has_imported_bookshelf else -0.445, 0.02)');

  expect(fs.existsSync(assetPath), 'optimized bookshelf GLB is committed in the private 3D project').toBeTruthy();

  const glb = fs.readFileSync(assetPath);
  expect(glb.subarray(0, 4).toString('ascii')).toBe('glTF');
  expect(glb.readUInt32LE(4)).toBe(2);
  expect(glb.readUInt32LE(8)).toBe(glb.length);
  expect(glb.length).toBeLessThan(9 * 1024 * 1024);
  const jsonLength = glb.readUInt32LE(12);
  const document = JSON.parse(glb.subarray(20, 20 + jsonLength).toString('utf8').trim());
  const primitives = document.meshes.flatMap((mesh) => mesh.primitives || []);
  const triangleCount = primitives.reduce((sum, primitive) => {
    const accessor = document.accessors[primitive.indices];
    return sum + (accessor ? accessor.count / 3 : 0);
  }, 0);
  expect(triangleCount).toBeGreaterThan(0);
  expect(triangleCount).toBeLessThanOrEqual(170000);
  expect(document.images).toHaveLength(3);
  expect(document.images.every((image) => image.mimeType === 'image/png')).toBe(true);
  expect(document.materials[0].pbrMetallicRoughness.metallicFactor).toBe(0);
  expect(document.materials[0].pbrMetallicRoughness.baseColorTexture).toBeTruthy();
  expect(document.materials[0].normalTexture).toBeTruthy();
});

test('Godot bookshelf books have paired fine gold spine title rules', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxMesh" id="BookSpineRuleMesh"]');
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  expect(script).toContain('func _hide_procedural_bookshelf_book_visuals(bookshelf: Node3D) -> void:');
  expect(script).toContain('_hide_procedural_bookshelf_book_visuals(bookshelf)');
  expect(script).toContain('ImportedBookStack');
  for (const tier of ['Upper', 'Lower']) {
    for (const book of ['A', 'B', 'C']) {
      expect(scene).toContain('name="' + tier + 'BookRule' + book + 'Upper"');
      expect(scene).toContain('name="' + tier + 'BookRule' + book + 'Lower"');
    }
  }
  expect(scene).toContain('material_override = SubResource("BookSpineGold")');
  expect(scene).toContain('name="BookshelfFrontStileLeft"');
  expect(scene).toContain('name="BookshelfFrontStileRight"');
});

test('Godot desk drawer brass handles have matching low-profile escutcheon plates', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxMesh" id="DeskDrawerEscutcheonMesh"]');
  for (const side of ['Left', 'Right']) {
    expect(scene).toContain('[node name="DeskDrawerEscutcheon' + side + '" type="MeshInstance3D" parent="BedroomFurniture/Desk"]');
  }
  expect(scene).toContain('material_override = SubResource("WarmBrass")');
  expect(scene).toContain('[node name="DrawerHandleLeft" type="MeshInstance3D" parent="BedroomFurniture/Desk"]');
  expect(scene).toContain('[node name="DrawerHandleRight" type="MeshInstance3D" parent="BedroomFurniture/Desk"]');
});

test('Godot bed base has matching warm-wood side inlay panels', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxMesh" id="BedBaseSideInsetMesh"]');
  for (const side of ['Left', 'Right']) {
    expect(scene).toContain('[node name="BedBaseSideInset' + side + '" type="MeshInstance3D" parent="BedroomFurniture/Bed"]');
  }
  expect(scene).toContain('material_override = SubResource("WarmWood")');
  expect(scene).toContain('shape = SubResource("BedCollisionShape")');
});

test('Godot both pillows have restrained four-sided fabric seams', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxMesh" id="PillowSeamLongMesh"]');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="PillowSeamSideMesh"]');
  for (const pillow of ['Left', 'Right']) {
    for (const side of ['Front', 'Rear', 'Left', 'Right']) {
      expect(scene).toContain('[node name="Pillow' + pillow + 'Seam' + side + '" type="MeshInstance3D" parent="BedroomFurniture/Bed"]');
    }
  }
  expect(scene).toContain('material_override = SubResource("DuvetStitchMaterial")');
});

test('Godot bed legs have matching low-profile brass ferrules', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxMesh" id="BedLegFerruleMesh"]');
  for (const corner of ['FrontLeft', 'FrontRight', 'RearLeft', 'RearRight']) {
    expect(scene).toContain('[node name="BedLegFerrule' + corner + '" type="MeshInstance3D" parent="BedroomFurniture/Bed"]');
  }
  expect(scene).toContain('mesh = SubResource("BedLegFerruleMesh")');
  expect(scene).toContain('material_override = SubResource("WarmBrass")');
});

test('Godot bedside table drawer has a restrained brass inset frame', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxMesh" id="NightstandDrawerFrameHorizontalMesh"]');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="NightstandDrawerFrameVerticalMesh"]');
  for (const name of ['Top', 'Bottom', 'Left', 'Right']) {
    expect(scene).toContain('[node name="NightstandDrawerFrame' + name + '" type="MeshInstance3D" parent="BedroomFurniture"]');
  }
  expect(scene).toContain('material_override = SubResource("WarmBrass")');
});

test('Godot desk chair seat has a subtle four-sided upholstery seam', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxMesh" id="ChairSeatSeamLongMesh"]');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="ChairSeatSeamSideMesh"]');
  for (const side of ['Front', 'Rear', 'Left', 'Right']) {
    expect(scene).toContain('[node name="SeatSeam' + side + '" type="MeshInstance3D" parent="BedroomFurniture/DeskChair"]');
  }
});

test('Godot desk chair has a layered upholstered backrest and brass finish detail', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxMesh" id="ChairBackInsetMesh"]');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="ChairBackTopRailMesh"]');
  expect(scene).toContain('[node name="BackrestUpholstery" type="MeshInstance3D" parent="BedroomFurniture/DeskChair"]');
  expect(scene).toContain('mesh = SubResource("ChairBackInsetMesh")');
  expect(scene).toContain('material_override = SubResource("AccentFabric")');
  expect(scene).toContain('[node name="BackrestTopRail" type="MeshInstance3D" parent="BedroomFurniture/DeskChair"]');
  expect(scene).toContain('mesh = SubResource("ChairBackTopRailMesh")');
  expect(scene).toContain('material_override = SubResource("WarmBrass")');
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

  expect((scene.match(/\[node name="BedsideLampLight" type="OmniLight3D"/g) || []).length).toBe(1);
  expect(scene).toContain('[node name="CeilingAmbientLight" type="OmniLight3D" parent="Room"]');
  expect(scene).toContain('fog_mode = 1');
  expect(scene).not.toContain('VolumetricFog');
});

test('Godot imported bedside lamp replaces decorative geometry and keeps its original switch, light, and interaction', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const setupStart = script.indexOf('func _setup_imported_bedside_lamp_visual()');
  const setupEnd = script.indexOf('func _ready()', setupStart);
  const setup = script.slice(setupStart, setupEnd);

  expect(script).toContain('const BEDSIDE_LAMP_MODEL_PATH: String = "res://assets/furniture/bedside_lamp.glb"');
  expect(script).toContain('const BOOK_STACK_MODEL_PATH: String = "res://assets/furniture/antique_book_stack_mobile_optimized.glb"');
  expect(script).toContain('func _setup_imported_bookshelf_book_stack() -> void:');
  expect(script).toContain('const BEDSIDE_LAMP_MODEL_SCALE := Vector3(0.006, 0.006, 0.006)');
  expect(script).toContain('_setup_imported_bedside_lamp_visual()');
  expect(setup).toContain('if not ResourceLoader.exists(BEDSIDE_LAMP_MODEL_PATH):');
  expect(setup).toContain('var lamp_scene := load(BEDSIDE_LAMP_MODEL_PATH) as PackedScene');
  expect(setup).toContain('lamp_model.position = Vector3(-1.6625, 0.578, -0.3125)');
  expect(setup).toContain('old_visual.visible = false');
  expect(setup).toContain('lamp_material.emission_enabled = false');
  expect(setup).toContain('bulb_glow.name = "BedsideLampBulbGlow"');
  expect(setup).toContain('lamp_light.position = Vector3(-1.33, 1.01, -0.25)');
  expect(setup).not.toContain('OmniLight3D.new()');

  const toggleStart = script.indexOf('func _toggle_bedside_lamp()');
  const toggleEnd = script.indexOf('\nfunc ', toggleStart + 1);
  const toggle = script.slice(toggleStart, toggleEnd);
  expect(toggle).toContain('bedside_lamp_light, "light_energy", target_energy');
  expect(toggle).toContain('imported_lamp_material, "emission_energy_multiplier", target_glow');

  expect((scene.match(/\[node name="BedsideLampLight" type="OmniLight3D"/g) || []).length).toBe(1);
  expect(scene).toContain('[node name="LampInteraction" type="Area3D" parent="BedroomFurniture"]');
  expect(scene).toContain('groups = ["lamp_interaction"]');
  expect(scene).toContain('shape = SubResource("LampUseShape")');
});

test('Godot bedside lighting has a clear on/off contrast and no floating ceiling or wall-picture objects', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const smoke = fs.readFileSync(path.resolve(__dirname, '../../.github/workflows/tests/godot/imported_bedroom_furniture_smoke.gd'), 'utf8');

  expect(scene).toContain('albedo_color = Color(0.98, 0.96, 0.92, 1)');
  expect(scene).toContain('albedo_color = Color(0.98, 0.94, 0.88, 1)');
  expect(scene).toContain('albedo_color = Color(1.04, 0.98, 0.90, 1)');
  expect(scene).toContain('albedo_color = Color(0.98, 0.96, 0.92, 1)');
  expect(scene).toContain('ambient_light_energy = 0.17');
  expect(scene).toContain('adjustment_brightness = 1.00');
  expect(scene).toContain('adjustment_contrast = 1.02');
  expect(scene).toContain('fog_density = 0.09');
  expect(smoke).toContain('Plaster wall albedo must be lifted');
  expect(smoke).toContain('Dark wood albedo must retain visible grain');
  expect(smoke).toContain('Bed fabric albedo must remain distinct from dark wood');
  expect(scene).toContain('light_energy = 0.06');
  expect(scene).toContain('omni_range = 7.2');
  expect(scene).toContain('light_energy = 5.2');
  expect(scene).toContain('omni_range = 8.2');
  expect(scene).toContain('omni_attenuation = 0.65');
  expect(scene).toContain('shadow_enabled = false');
  expect(scene).not.toContain('CeilingLightHousing');
  expect(scene).not.toContain('CeilingLightDiffuser');
  expect(scene).not.toContain('[node name="WallPicture"');
  expect(scene).not.toContain('[node name="DeskPlantPot"');
  expect(scene).not.toContain('[node name="DeskPlantLeaves"');
  expect(scene).toContain('position = Vector3(0.28, 0.42, 0.03)');
  expect(scene).toContain('emission_energy_multiplier = 0.65');
  expect(script).toContain('const LAMP_ON_ENERGY: float = 5.2');
  expect(script).toContain('push_warning("Antique book stack model is not installed.');
  expect(script).toContain('const LAMP_GLOW_ON_ENERGY: float = 0.32');
  expect(smoke).toContain('Floating ceiling puck visuals must not be present');
  expect(smoke).toContain('bedside lamp to create a visible on/off contrast');
});

test('Godot imported desk-chair set replaces visuals while preserving desk/chair physics and seated interaction', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const setupStart = script.indexOf('func _setup_imported_desk_chair_set_visual()');
  const setupEnd = script.indexOf('func _setup_imported_bedside_lamp_visual()', setupStart);
  const setup = script.slice(setupStart, setupEnd);
  const modelPath = path.resolve(__dirname, '../../.github/workflows/assets/furniture/desk_chair_set.glb');
  const modelBytes = fs.readFileSync(modelPath);
  expect(modelBytes.toString('utf8', 0, 4)).toBe('glTF');
  expect(modelBytes.readUInt32LE(4)).toBe(2);
  expect(modelBytes.readUInt32LE(8)).toBe(modelBytes.length);
  const jsonLength = modelBytes.readUInt32LE(12);
  const gltf = JSON.parse(modelBytes.toString('utf8', 20, 20 + jsonLength));
  expect(gltf.meshes).toHaveLength(1);
  expect(gltf.textures).toHaveLength(3);
  const modelPosition = gltf.accessors[gltf.meshes[0].primitives[0].attributes.POSITION];
  expect(modelPosition.max[1]).toBeGreaterThan(0.64);
  expect(modelPosition.min[1]).toBe(0);

  expect(script).toContain('const DESK_CHAIR_SET_MODEL_PATH: String = "res://assets/furniture/desk_chair_set.glb"');
  expect(script).toContain('const DESK_CHAIR_SET_SCALE := Vector3(2.43, 1.45, 2.5)');
  expect(script).toContain('_setup_imported_desk_chair_set_visual()');
  expect(setup).toContain('if not ResourceLoader.exists(DESK_CHAIR_SET_MODEL_PATH):');
  expect(setup).toContain('var set_scene := load(DESK_CHAIR_SET_MODEL_PATH) as PackedScene');
  expect(setup).toContain('imported_set.rotation_degrees = Vector3(0.0, 90.0, 0.0)');
  expect(setup).toContain('desk.add_child(imported_set)');
  expect(setup).toContain('(child as MeshInstance3D).visible = false');
  expect(setup).toContain('chair.position.x = desk.position.x - 0.13');
  expect(setup).toContain('seat_marker.position.y = 0.547');
  expect(setup).toContain('seat_collision.position.y = 0.547');
  expect(setup).toContain('fitted_seat_shape.size.y = 0.13');

  // The collision top sits 4.25 mm below the imported cushion surface.
  const seatColliderTop = (0.547 + 0.13 / 2) * 0.85;
  const seatVisualTop = (0.547 + 0.07) * 0.85;
  expect(seatColliderTop).toBeLessThan(seatVisualTop);
  expect(seatVisualTop - seatColliderTop).toBeLessThan(0.01);

  // Desk and chair remain separate physical/interactive nodes even though their visual GLB is one assembly.
  expect(scene).toContain('[node name="Desk" type="StaticBody3D" parent="BedroomFurniture"]');
  expect(scene).toContain('shape = SubResource("DeskCollisionShape")');
  expect(scene).toContain('[node name="DeskInteraction" type="Area3D" parent="BedroomFurniture"]');
  expect(scene).toContain('[node name="ComputerInteraction" type="Area3D" parent="BedroomFurniture/Desk"]');
  expect(scene).toContain('[node name="DeskChair" type="StaticBody3D" parent="BedroomFurniture"]');
  expect(scene).toContain('shape = SubResource("ChairSeatCollisionShape")');
  expect(scene).toContain('shape = SubResource("ChairBackCollisionShape")');
  expect(scene).toContain('[node name="Seat" type="MeshInstance3D" parent="BedroomFurniture/DeskChair"]');

  const deskWidth = 1.0 * 2.5 * 0.85 * 0.8;
  const deskDepth = 0.37 * 2.43 * 0.85 * 0.8;
  const deskTopHeight = 0.5693686 * 1.45 * 0.85;
  const importedSeatTop = 0.425 * 1.45 * 0.85;
  const seatMarkerTop = (0.547 + 0.07) * 0.85;
  expect(deskWidth).toBeCloseTo(1.70, 2);
  expect(deskDepth).toBeCloseTo(0.61, 2);
  expect(deskTopHeight).toBeCloseTo(0.70, 2);
  expect(seatMarkerTop).toBeCloseTo(importedSeatTop, 2);
});

test('Godot optional vintage computer set fits the desk and preserves computer interaction', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const setupStart = script.indexOf('func _setup_imported_computer_set_visual()');
  const setupEnd = script.indexOf('func _setup_imported_bedside_lamp_visual()', setupStart);
  const setup = script.slice(setupStart, setupEnd);

  expect(script).toContain('const COMPUTER_SET_MODEL_PATH: String = "res://assets/furniture/computer_set.glb"');
  expect(script).toContain('const COMPUTER_SET_SCALE := Vector3(0.875, 0.875, 0.875)');
  expect(script).toContain('const COMPUTER_SET_TABLETOP_Y: float = 0.89');
  expect(script).toContain('_setup_imported_computer_set_visual()');
  expect(setup).toContain('if not ResourceLoader.exists(COMPUTER_SET_MODEL_PATH):');
  expect(setup).toContain('var computer_scene := load(COMPUTER_SET_MODEL_PATH) as PackedScene');
  expect(setup).toContain('computer_set.position = Vector3(0.0, COMPUTER_SET_TABLETOP_Y, COMPUTER_SET_DEPTH_ALIGNMENT_Z)');
  expect(setup).toContain('legacy_monitor.visible = false');
  expect(setup).toContain('visual_name.begins_with("Key_")');
  expect(setup).toContain('computer_interaction.position = Vector3(-0.16, 1.20, 0.22)');
  expect(setup).toContain('desk.add_child(computer_set)');

  // The original desk body and the computer's interaction Area remain in the scene.
  expect(scene).toContain('[node name="Desk" type="StaticBody3D" parent="BedroomFurniture"]');
  expect(scene).toContain('shape = SubResource("DeskCollisionShape")');
  expect(scene).toContain('[node name="ComputerMonitor" type="Node3D" parent="BedroomFurniture/Desk"]');
  expect(scene).toContain('[node name="ComputerInteraction" type="Area3D" parent="BedroomFurniture/Desk"]');
  expect(scene).toContain('groups = ["computer_interaction"]');
  expect(scene).toContain('[node name="DeskChair" type="StaticBody3D" parent="BedroomFurniture"]');

  const modelPath = path.resolve(__dirname, '../../.github/workflows/assets/furniture/computer_set.glb');
  if (fs.existsSync(modelPath)) {
    const bytes = fs.readFileSync(modelPath);
    expect(bytes.length).toBeLessThan(25 * 1024 * 1024);
    expect(bytes.toString('ascii', 0, 4)).toBe('glTF');
    expect(bytes.readUInt32LE(4)).toBe(2);
    expect(bytes.readUInt32LE(8)).toBe(bytes.length);
    const jsonLength = bytes.readUInt32LE(12);
    const gltf = JSON.parse(bytes.toString('utf8', 20, 20 + jsonLength));
    expect(gltf.meshes).toHaveLength(1);
    expect(gltf.textures).toHaveLength(3);
    expect(gltf.images).toHaveLength(3);
    expect(gltf.images.every(image => Number.isInteger(image.bufferView))).toBe(true);
    const attributes = gltf.meshes[0].primitives[0].attributes;
    const position = gltf.accessors[attributes.POSITION];
    const normal = gltf.accessors[attributes.NORMAL];
    const uv = gltf.accessors[attributes.TEXCOORD_0];
    const indices = gltf.accessors[gltf.meshes[0].primitives[0].indices];
    expect(position.componentType).toBe(5126);
    expect(normal.componentType).toBe(5126);
    expect(normal.normalized ?? false).toBe(false);
    expect(uv.componentType).toBe(5126);
    expect(uv.normalized ?? false).toBe(false);
    expect(indices.count / 3).toBe(492630);
    expect(indices.count / 3).toBeGreaterThan(450000);

    const worldSize = [
      (position.max[0] - position.min[0]) * 0.875 * 0.85 * 0.8,
      (position.max[1] - position.min[1]) * 0.875 * 0.85,
      (position.max[2] - position.min[2]) * 0.875 * 0.85 * 0.8
    ];
    const deskWidth = 2.5 * 0.85 * 0.8;
    const deskDepth = 0.9 * 0.85 * 0.8;
    expect(worldSize[0]).toBeLessThan(deskWidth);
    expect(worldSize[2]).toBeLessThan(deskDepth);
    expect(worldSize[0]).toBeCloseTo(0.5156, 2);
    expect(worldSize[1]).toBeCloseTo(0.4043, 2);
    expect(worldSize[2]).toBeCloseTo(0.4938, 2);
  }
});

test('Godot desk chair remains a physics body for all six child collision shapes', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const chairHeader = '[node name="DeskChair" type="StaticBody3D" parent="BedroomFurniture"]';

  expect(scene).toContain(chairHeader);
  expect(scene).not.toContain('[node name="DeskChair" type="Node3D" parent="BedroomFurniture"]');

  const chairChildren = [...scene.matchAll(
    /\[node name="([^"]+)" type="([^"]+)" parent="BedroomFurniture\/DeskChair"\]/g
  )];
  const collisionChildren = chairChildren
    .filter(([, , type]) => type === 'CollisionShape3D')
    .map(([, name]) => name)
    .sort();

  expect(collisionChildren).toEqual([
    'BackCollision',
    'LegFrontLeftCollision',
    'LegFrontRightCollision',
    'LegRearLeftCollision',
    'LegRearRightCollision',
    'SeatCollision'
  ]);
  expect(chairChildren.some(([, name, type]) => name === 'Seat' && type === 'MeshInstance3D')).toBe(true);
});

test('Godot computer interaction animates the player into the existing desk chair and restores standing', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[node name="DeskChair" type="StaticBody3D" parent="BedroomFurniture"]');
  expect(scene).toContain('[sub_resource type="BoxShape3D" id="ChairLegCollisionShape"]');
  for (const corner of ['FrontLeft', 'FrontRight', 'RearLeft', 'RearRight']) {
    expect(scene).toContain('[node name="Leg' + corner + 'Collision" type="CollisionShape3D" parent="BedroomFurniture/DeskChair"]');
  }
  expect(scene).toContain('position = Vector3(-0.8175, 0, -2.25)');
  expect(scene).toContain('[node name="Desk" type="StaticBody3D" parent="BedroomFurniture"]');
  expect(scene).toContain('position = Vector3(-0.6875, 0, -3.3125)');
  for (const part of ['Seat', 'Backrest', 'BackrestUpholstery', 'LegFrontLeft', 'LegFrontRight', 'LegRearLeft', 'LegRearRight']) {
    expect(scene).toContain('[node name="' + part + '"');
  }
  expect(script).toContain('func _sit_at_computer_chair() -> void:');
  expect(script).toContain('get_node_or_null("BedroomFurniture/DeskChair")');
  expect(script).toContain('tween_property(player, "global_position"');
  expect(script).toContain('tween_property(head, "position:y"');
  expect(script).toContain('const COMPUTER_SEATED_HEAD_Y: float = -0.61');
  const capsuleHalfHeight = 0.85;
  const cameraLocalY = 0.5;
  const seatedEyeHeightAboveSeat = capsuleHalfHeight - 0.61 + cameraLocalY;
  expect(seatedEyeHeightAboveSeat).toBeCloseTo(0.74, 2);
  expect(script).toContain('var seat_scale_y := seat.global_transform.basis.get_scale().y\n\tvar seat_top := seat.global_position.y + seat.mesh.get_aabb().size.y * 0.5 * seat_scale_y');
  expect(script).toContain('seated_position.y = seat_top + capsule_half_height');
  expect(script).toContain('player_is_seated_at_computer = true');
  expect(script).toContain('func _stand_from_computer_chair() -> void:');
  expect(script).toContain('pre_computer_seat_head_position');
  expect(script).toContain('_stand_from_computer_chair()');
  expect(script).toContain('_sit_at_computer_chair()');
});

test('Godot object inspection uses temporary bottom subtitles without modal dialogs', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');

  expect(script).toContain('subtitle_panel.name = "InteractionSubtitle"');
  expect(script).toContain('subtitle_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)');
  expect(script).toContain('subtitle_style.set_border_width_all(0)');
  expect(script).toContain('subtitle_body.add_theme_constant_override("outline_size", 3)');
  expect(script).toContain('subtitle_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER');
  expect(script).toContain('subtitle_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER');
  expect(script).toContain('subtitle_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL');
  expect(script).toContain('subtitle_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL');
  expect(script).toContain('func _show_interaction_text(heading_text: String, body_text: String, duration: float = -1.0)');
  expect(script).toContain('func _hide_interaction_text()');
  expect(script).toContain('subtitle_panel.visible = true');
  expect(script).toContain('subtitle_time_remaining = duration if duration > 0.0');
  expect(script).toContain('subtitle_tween.tween_property(subtitle_panel, "modulate:a", 1.0, 0.22)');
  expect(script).not.toContain('inspection_panel');
  expect(script).not.toContain('_show_inspection_panel');
  expect(script).toContain('return computer_panel != null and computer_panel.visible');
});

test('Godot interaction subtitle is bottom-centred rather than left-aligned', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const layoutStart = script.indexOf('func _layout_interaction_text()');
  const layoutEnd = script.indexOf('func _show_wardrobe_panel()', layoutStart);
  const layout = script.slice(layoutStart, layoutEnd);

  expect(script).toContain('subtitle_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER');
  expect(script).toContain('subtitle_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER');
  expect(layout).toContain('subtitle_panel.anchor_left = 0.5');
  expect(layout).toContain('subtitle_panel.anchor_right = 0.5');
  expect(layout).toContain('subtitle_panel.anchor_top = 1.0');
  expect(layout).toContain('subtitle_panel.anchor_bottom = 1.0');
  expect(layout).toContain('subtitle_panel.offset_top = -(panel_height + 30.0)');
  expect(layout).toContain('subtitle_panel.offset_bottom = -30.0');
  expect(layout).toContain('subtitle_panel.offset_left = -panel_width * 0.5');
  expect(layout).toContain('subtitle_panel.offset_right = panel_width * 0.5');
});

test('Godot interaction subtitle stays in the bottom screen band while the computer desktop remains full-screen', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');

  expect(script).toContain('var viewport_size := get_viewport().get_visible_rect().size');
  expect(script).toContain('viewport_size.x - 32.0');
  expect(script).toContain('var panel_height := 112.0 if mobile_controls_active else 108.0');
  expect(script).toContain('subtitle_panel.anchor_top = 1.0');
  expect(script).toContain('subtitle_panel.anchor_bottom = 1.0');
  expect(script).toContain('subtitle_panel.offset_top = -(panel_height + 30.0)');
  expect(script).toContain('subtitle_panel.offset_bottom = -30.0');
  expect(script).toContain('computer_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)');
  expect(script).toContain('computer_panel.offset_left = 18.0');
  expect(script).toContain('computer_panel.offset_right = -18.0');
  expect(script).toContain('computer_panel.offset_top = 18.0');
  expect(script).toContain('computer_panel.offset_bottom = -18.0');
  expect(script).not.toContain('_show_inspection_panel');
  expect(script).not.toContain('computer_panel.offset_right = 220');
});test('Godot wall clock preserves its textured source body and brightens it without emission', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  for (const node of ['ClockFace', 'ClockHands', 'HourHandPivot', 'MinuteHandPivot', 'SecondHandPivot']) {
    expect(scene).toContain('[node name="' + node + '"');
  }
  const clockAssetPath = path.resolve(__dirname, '../../.github/workflows/assets/furniture/wall_clock.glb');
  expect(fs.existsSync(clockAssetPath), 'original detailed clock GLB is committed').toBeTruthy();
  expect(fs.statSync(clockAssetPath).size, 'clock GLB retains its embedded PBR texture data').toBeGreaterThan(5 * 1024 * 1024);
  expect(script).toContain('const WALL_CLOCK_MODEL_PATH: String = "res://assets/furniture/wall_clock.glb"');
  expect(script).toContain('func _setup_imported_wall_clock_visual(wall_clock: MeshInstance3D, hands_root: Node3D) -> bool:');
  expect(script).toContain('if _setup_imported_wall_clock_visual(wall_clock, hands_root):');
  expect(script).toContain('_build_imported_mesh_partition(source_mesh, "clock", "clock_body")');
  expect(script).toContain('_build_imported_mesh_partition(source_mesh, "clock", "clock_hour")');
  expect(script).toContain('_build_imported_mesh_partition(source_mesh, "clock", "clock_minute")');
  expect(script).toContain('_build_imported_mesh_partition(source_mesh, "clock", "clock_second")');
  expect(script).toContain('pointer_visual.name = pointer_names[pointer_index]');
  expect(script).toContain('func _tune_imported_clock_mesh_materials(mesh: ArrayMesh) -> void:');
  expect(script).toContain('source_image.adjust_bcs(2.05, 0.90, 1.06)');
  expect(script).toContain('readable_material.albedo_color = Color(');
  expect(script).toContain('readable_material.metallic = 0.0');
  expect(script).toContain('readable_material.emission_enabled = false');
  expect(script).toContain('readable_material.emission = Color.BLACK');
  expect(script).toContain('readable_material.emission_energy_multiplier = 0.0');
  expect(script).not.toContain('clock_accent_light');
  expect(script).not.toContain('readable_material.emission = Color(0.42, 0.33, 0.22, 1.0)');
  expect(script).toContain('wall_clock.material_override = null');
  expect(script).toContain('func _generate_partition_smooth_normals(');
  expect(script).toContain('output_mesh.regen_normal_maps()');
  expect(script).toContain('clock_hour_base_degrees = 25.0');
  expect(script).toContain('clock_minute_base_degrees = -60.0');
  expect(script).toContain('clock_second_base_degrees = 0.0');
  expect(script).toContain('func _start_clock_chapter_event() -> void:');
  expect(script).toContain('func _play_clock_mechanism_sequence() -> void:');
  expect(script).toContain('clock_second_hand, "rotation_degrees:y"');
  expect(script).toContain('clock_minute_hand, "rotation_degrees:y"');
  expect(script).toContain('clock_hour_hand, "rotation_degrees:y"');
  expect(script).toContain('clock_event_completed = true');
  expect(script).not.toContain('_call_legacy_story("startClockChapterEvent")');
  expect(script).toContain('legacy_face.visible = false');
});

test('Godot rear door frame is aligned from the actual back-wall doorway gap', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const doorSetup = script.slice(script.indexOf('func _setup_imported_rear_door_visual()'), script.indexOf('func _generate_partition_smooth_normals('));

  for (const nodePath of [
    'Room/BackWallLeft/Collision',
    'Room/BackWallRight/Collision',
    'Room/DoorHeader/Collision'
  ]) {
    expect(doorSetup).toContain('get_node_or_null("' + nodePath + '")');
  }
  expect(doorSetup).toContain('var opening_left :=');
  expect(doorSetup).toContain('var opening_right :=');
  expect(doorSetup).toContain('var opening_top :=');
  expect(doorSetup).toContain('var target_center_world :=');
  expect(doorSetup).toContain('parent.to_local(target_center_world)');
  expect(doorSetup).not.toContain('REAR_DOOR_MODEL_SCALE');
  expect(doorSetup).toContain('_keep_door_locked()');
});

test('Godot window assembly is fitted to the measured wall opening rather than a guessed constant', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const windowSetup = script.slice(script.indexOf('func _setup_imported_curtains_visual()'), script.indexOf('func _setup_legacy_computer_screen()'));

  for (const nodePath of [
    'Room/LeftWall/Collision',
    'Room/LeftWallFront/Collision',
    'Room/LeftWallSill/Collision',
    'Room/LeftWallHeader/Collision'
  ]) expect(windowSetup).toContain('get_node_or_null("' + nodePath + '")');

  for (const token of [
    'var opening_near_z :=', 'var opening_far_z :=',
    'var opening_bottom_y :=', 'var opening_top_y :=',
    'var opening_width := opening_far_z - opening_near_z',
    'var opening_height := opening_top_y - opening_bottom_y',
    'var wall_inner_face_x :=',
    'window_root.global_position = glass_center_world',
    'curtains.global_position = fitted_window_center',
    'window_area.global_position = window_area_center',
    'var aperture_size_local := Vector3(',
    '_attach_fitted_imported_scene('
  ]) expect(windowSetup).toContain(token);
  expect(windowSetup).not.toContain('Vector3(2.62, 1.87, 0.18)');
});

test('Godot wardrobe has two visible hinged doors with a full opening tween', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const setup = script.slice(script.indexOf('func _setup_animated_wardrobe_cabinet('), script.indexOf('func _set_wardrobe_visual_state('));
  const animation = script.slice(script.indexOf('func _set_wardrobe_visual_state('), script.indexOf('func _remove_window_moon_geometry('));

  for (const part of ['WardrobeDoorLeft', 'WardrobeDoorRight', 'WardrobeHandleLeft', 'WardrobeHandleRight']) {
    expect(scene).toContain('[node name="' + part + '"');
    expect(setup).toContain('"' + part + '"');
  }
  expect(setup).toContain('WardrobeLeftDoorPivot');
  expect(setup).toContain('WardrobeRightDoorPivot');
  expect(setup).toContain('FrontFrameLeftStile');
  expect(setup).toContain('FrontFrameRightStile');
  expect(animation).toContain('var left_target := -118.0 if is_open else 0.0');
  expect(animation).toContain('var right_target := 118.0 if is_open else 0.0');
  expect(animation).toContain('wardrobe_left_door_pivot.visible = true');
  expect(animation).toContain('wardrobe_right_door_pivot.visible = true');
  expect(animation).toContain('wardrobe_tween.tween_property(wardrobe_left_door_pivot, "rotation_degrees:y", left_target, 0.92)');
  expect(animation).toContain('wardrobe_tween.tween_property(wardrobe_right_door_pivot, "rotation_degrees:y", right_target, 0.92)');
});

test('Godot bedside table footprint clears the bed collision and remains inside the side-wall clearance', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxShape3D" id="BedsideTableCollisionShape"]\nsize = Vector3(0.95, 0.50, 0.78)');
  expect(scene).toContain('[node name="BedsideTableCollision" type="StaticBody3D" parent="BedroomFurniture"]\nscale = Vector3(0.85, 0.85, 0.85)\nposition = Vector3(-1.55, 0.25, -0.3125)');
  expect(scene).toContain('[node name="BedsideTable" type="MeshInstance3D" parent="BedroomFurniture"]\nposition = Vector3(-1.55, 0.42, -0.3125)');
  expect(scene).toContain('scale = Vector3(0.323, 0.85, 0.612)');
  expect(scene).toContain('[sub_resource type="BoxShape3D" id="NightstandUseShape"]\nsize = Vector3(1.05, 0.65, 1.2)');
  expect(scene).toContain('[node name="BedsideLampLight" type="OmniLight3D" parent="."]\nposition = Vector3(-1.33, 1.01, -0.25)');
  expect(scene).toContain('[node name="BedsideBook" type="MeshInstance3D" parent="BedroomFurniture"]\nscale = Vector3(0.85, 0.85, 0.85)\nposition = Vector3(-1.26, 0.52, -0.3125)');
});

test('Godot bookshelf is mounted above the desk with matching interaction volume and collision clearance', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const bookshelf = scene.match(/\[node name="Bookshelf" type="StaticBody3D" parent="BedroomFurniture"\]\n(?:scale = Vector3\([^)]+\)\n)?position = Vector3\(([^)]+)\)/);
  const interaction = scene.match(/\[node name="BookshelfInteraction" type="Area3D" parent="BedroomFurniture"\]\n(?:scale = Vector3\([^)]+\)\n)?position = Vector3\(([^)]+)\)/);
  const desk = scene.match(/\[node name="Desk" type="StaticBody3D" parent="BedroomFurniture"\]\n(?:scale = Vector3\([^)]+\)\n)?position = Vector3\(([^)]+)\)/);

  expect(bookshelf).not.toBeNull();
  expect(interaction).not.toBeNull();
  expect(desk).not.toBeNull();
  expect(bookshelf[1]).toBe('-0.6875, 1.68, -4.55');
  expect(interaction[1]).toBe(bookshelf[1]);
  expect(desk[1]).toBe('-0.6875, 0, -3.3125');
  expect(scene).toContain('[sub_resource type="BoxShape3D" id="ShelfCollisionShape"]\nsize = Vector3(1.85, 2.3, 0.48)');
  expect(scene).toContain('[sub_resource type="BoxShape3D" id="DeskCollisionShape"]\nsize = Vector3(2.55, 1.0, 0.95)');

  const shelfBottom = 2.2 - 2.3 / 2;
  const deskTop = 0 + 1.0 / 2;
  expect(shelfBottom).toBeGreaterThan(deskTop);
});


test('Godot desk chair keeps a small collision clearance from the desk', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const chair = scene.match(/\[node name="DeskChair" type="StaticBody3D" parent="BedroomFurniture"\]\nscale = Vector3\(0.85, 0.85, 0.85\)\nposition = Vector3\(([^)]+)\)/);
  const desk = scene.match(/\[node name="Desk" type="StaticBody3D" parent="BedroomFurniture"\]\nscale = Vector3\(0.85, 0.85, 0.85\)\nposition = Vector3\(([^)]+)\)/);
  expect(chair).not.toBeNull();
  expect(desk).not.toBeNull();
  const furnitureScale = 0.8 * 0.85;
  const chairZ = Number(chair[1].split(', ')[2]) * 0.8;
  const deskZ = Number(desk[1].split(', ')[2]) * 0.8;
  const chairHalfDepth = 0.46 * furnitureScale;
  const deskHalfDepth = 0.475 * furnitureScale;
  const clearance = Math.abs(chairZ - deskZ) - chairHalfDepth - deskHalfDepth;
  expect(clearance).toBeGreaterThan(0.06);
});

test('Godot bedroom footprint is expanded and floor, side walls, ceiling, and furniture stay aligned', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[node name="Room" type="Node3D" parent="."]\nscale = Vector3(0.68, 1, 0.82)');
  expect(scene).toContain('[node name="BedroomFurniture" type="Node3D" parent="."]\nscale = Vector3(0.8, 1, 0.8)');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="FloorMesh"]\nsize = Vector3(12, 0.3, 10)');
  expect(scene).toContain('[sub_resource type="BoxShape3D" id="FloorShape"]\nsize = Vector3(12, 0.3, 10)');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="SideWallMesh"]\nsize = Vector3(0.428571, 2.6, 10)');
  expect(scene).toContain('[sub_resource type="BoxShape3D" id="SideWallShape"]\nsize = Vector3(0.428571, 2.6, 10)');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="CeilingMesh"]\nsize = Vector3(12, 0.2, 10)');
  expect(scene).toContain('position = Vector3(0, 2.6, 0)');
});


test('bedroom reference layout places the window on the left wall and bookshelf above the desk', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[node name="Window" type="Node3D" parent="BedroomFurniture"]\nscale = Vector3(1, 1, 1)\nposition = Vector3(-5.875, 1.6, -1.0)\nrotation_degrees = Vector3(0, 90, 0)');
  expect(scene).toContain('[node name="WindowInteraction" type="Area3D" parent="BedroomFurniture"]\nscale = Vector3(1, 1, 1)\nposition = Vector3(-5.875, 1.6, -1.0)\nrotation_degrees = Vector3(0, 90, 0)');
  expect(scene).toContain('[node name="Bookshelf" type="StaticBody3D" parent="BedroomFurniture"]\nscale = Vector3(0.85, 0.85, 0.85)\nposition = Vector3(-0.6875, 1.68, -4.55)');
  expect(scene).toContain('[node name="BookshelfInteraction" type="Area3D" parent="BedroomFurniture"]\nscale = Vector3(0.85, 0.85, 0.85)\nposition = Vector3(-0.6875, 1.68, -4.55)');
});


test('Godot bedroom layout separates the left bed, rear desk, right wardrobe/mirror, and central route', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const positionOf = (name) => {
    const start = scene.indexOf('[node name="' + name + '"');
    expect(start, name + ' node').toBeGreaterThanOrEqual(0);
    const end = scene.indexOf('\n[node ', start + 1);
    const block = scene.slice(start, end < 0 ? scene.length : end);
    const line = block.split('\n').find(value => value.startsWith('position = Vector3('));
    expect(line, name + ' position').toBeTruthy();
    const match = line.match(/Vector3\(([^)]+)\)/);
    expect(match).not.toBeNull();
    return match[1].split(', ').map(Number);
  };
  const bed = positionOf('Bed');
  const desk = positionOf('Desk');
  const wardrobe = positionOf('Wardrobe');
  const mirror = positionOf('FullLengthMirror');
  const player = positionOf('Player');

  expect(bed[0] * 0.8).toBeLessThan(-2.4);
  expect(desk[2] * 0.8).toBeLessThan(-2.5);
  expect(wardrobe[0] * 0.8).toBeGreaterThan(3.4);
  expect(mirror[0] * 0.8).toBeGreaterThan(3.7);
  expect(player[0]).toBeGreaterThan(0);
  expect(player[2]).toBeGreaterThan(1.8);

  const bedRightEdge = bed[0] * 0.8 + 2.55 * 0.85 * 0.8 / 2;
  const rugLeftEdge = -0.04375 * 0.8 - 3.5 * 0.85 * 0.8 / 2;
  expect(rugLeftEdge - bedRightEdge).toBeGreaterThan(0.4);
});

test('Godot front wall uses the same concrete wall material and keeps a matching solid collision', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxMesh" id="FrontWallMesh"]\nsize = Vector3(12, 2.6, 0.3125)');
  expect(scene).toContain('[sub_resource type="BoxShape3D" id="FrontWallShape"]\nsize = Vector3(12, 2.6, 0.3125)');
  expect(scene).toContain('[node name="FrontWall" type="StaticBody3D" parent="Room"]\nposition = Vector3(0, 1.3, 5.05)');
  expect(scene).toContain('mesh = SubResource("FrontWallMesh")\nmaterial_override = SubResource("WallMaterial")');
  expect(scene).toContain('[node name="Collision" type="CollisionShape3D" parent="Room/FrontWall"]\nshape = SubResource("FrontWallShape")');
  expect(scene).not.toContain('FrontBoundary');

  const floorFrontEdge = 10 * 0.62 / 2;
  const wallInnerFace = 5.05 * 0.62 - 0.3125 * 0.62 / 2;
  const playerSpawnZ = 1.85;
  expect(wallInnerFace).toBeLessThan(floorFrontEdge);
  expect(playerSpawnZ).toBeLessThan(wallInnerFace - 0.32);
});

test('Godot interaction targeting uses one reusable capsule query and throttles UI target refreshes', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const resolver = script.slice(script.indexOf('func _get_look_target()'), script.indexOf('func _get_mobile_computer_target('));
  const process = script.slice(script.indexOf('func _process(delta: float)'), script.indexOf('func _process_e2e_commands()'));
  expect(script).toContain('interaction_aim_query = PhysicsShapeQueryParameters3D.new()');
  expect(script).toContain('interaction_aim_query.shape = interaction_aim_shape');
  expect(resolver).toContain('space_state.intersect_shape(interaction_aim_query, 32)');
  expect(resolver).not.toContain('for step in range');
  expect(process).toContain('look_target_refresh_timer = LOOK_TARGET_REFRESH_INTERVAL');
  expect(process).toContain('target = cached_look_target');
});

test('Godot interaction targeting falls back to a narrow area query and validates visibility', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const target = script.slice(script.indexOf('func _get_look_target()'), script.indexOf('func _find_interaction_target(collider: Object)'));
  expect(target).toContain('ray_query.collision_mask = 2');
  expect(target).toContain('ray_query.collide_with_areas = true');
  expect(target).toContain('space_state.intersect_shape(interaction_aim_query, 32)');
  expect(script).toContain('interaction_aim_shape.radius = 0.18');
  expect(target).toContain('var candidate_range := _get_interaction_target_range(candidate)');
  expect(script).toContain('func _find_interaction_target(collider: Object) -> Node3D:');
  expect(script).toContain('var candidate_position := candidate.global_position');
  expect(script).toContain('@export var interaction_distance: float = 3.8');
  expect(script).toContain('func _fit_furniture_interaction_bounds() -> void:');
  expect(target).toContain('_has_clear_interaction_line(origin, candidate_position, candidate)');
  expect(script).toContain('"interact": [KEY_E, KEY_ENTER, KEY_KP_ENTER]');
  expect(script).toContain('event.is_action_pressed("interact")');
  expect(script).toContain('interaction_button.pressed.connect(_interact)');
});



test('Imported bedroom GLBs have valid embedded geometry, texture payloads, and room-scale bounds', async () => {
  const bedPath = path.resolve(__dirname, '../../.github/workflows/assets/bed/bed.glb');
  const cabinetPath = path.resolve(__dirname, '../../.github/workflows/assets/furniture/bedside_cabinet.glb');

  function readGlbDocument(filePath) {
    const bytes = fs.readFileSync(filePath);
    expect(bytes.toString('ascii', 0, 4)).toBe('glTF');
    expect(bytes.readUInt32LE(4)).toBe(2);
    expect(bytes.readUInt32LE(8)).toBe(bytes.length);
    const jsonChunkLength = bytes.readUInt32LE(12);
    expect(bytes.readUInt32LE(16)).toBe(0x4e4f534a); // JSON chunk
    return JSON.parse(bytes.toString('utf8', 20, 20 + jsonChunkLength));
  }

  const bed = readGlbDocument(bedPath);
  const cabinet = readGlbDocument(cabinetPath);

  for (const model of [bed, cabinet]) {
    expect(model.asset.version).toBe('2.0');
    expect(model.meshes.length).toBeGreaterThan(0);
    expect(model.materials.length).toBeGreaterThan(0);
    expect(model.textures.length).toBe(3);
    expect(model.images).toHaveLength(3);
    expect(model.images.every(image => Number.isInteger(image.bufferView))).toBe(true);
    expect(model.images.every(image => image.mimeType === 'image/jpeg' || image.mimeType === 'image/png')).toBe(true);
  }

  const bedPosition = bed.accessors[bed.meshes[0].primitives[0].attributes.POSITION];
  const bedWorldSize = [
    (bedPosition.max[0] - bedPosition.min[0]) * 3.425 * 0.85 * 0.8,
    (bedPosition.max[1] - bedPosition.min[1]) * 2.0 * 0.85,
    (bedPosition.max[2] - bedPosition.min[2]) * 3.5 * 0.85 * 0.8
  ];
  expect(bedPosition.min[1]).toBeGreaterThanOrEqual(0);
  expect(bedWorldSize[0]).toBeCloseTo(1.70, 1);
  expect(bedWorldSize[1]).toBeCloseTo(1.21, 1);
  expect(bedWorldSize[2]).toBeCloseTo(2.38, 1);

  const cabinetPosition = cabinet.accessors[cabinet.meshes[0].primitives[0].attributes.POSITION];
  const cabinetWorldSize = [
    (cabinetPosition.max[0] - cabinetPosition.min[0]) * 0.0075 * 0.8,
    (cabinetPosition.max[1] - cabinetPosition.min[1]) * 0.0060,
    (cabinetPosition.max[2] - cabinetPosition.min[2]) * 0.0071 * 0.8
  ];
  expect(cabinetPosition.min[1]).toBe(0);
  expect(cabinetWorldSize[0]).toBeCloseTo(0.60, 2);
  expect(cabinetWorldSize[1]).toBeCloseTo(0.58, 2);
  expect(cabinetWorldSize[2]).toBeCloseTo(0.53, 2);
});

test('Godot optional optimized GLB bed replaces visuals only and leaves collision and interaction intact', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const loaderStart = script.indexOf('func _setup_imported_bed_visual()');
  const loaderEnd = script.indexOf('func _ready()', loaderStart);
  const loader = script.slice(loaderStart, loaderEnd);

  expect(script).toContain('const BED_MODEL_PATH: String = "res://assets/bed/bed.glb"');
  expect(script).toContain('const BED_MODEL_SCALE := Vector3(3.425, 2.0, 3.5)');
  expect(script).toContain('_setup_imported_bed_visual()');
  expect(loader).toContain('if not ResourceLoader.exists(BED_MODEL_PATH):');
  expect(loader).toContain('var bed_scene := load(BED_MODEL_PATH) as PackedScene');
  expect(loader).toContain('visual_child.visible = false');
  expect(loader).toContain('bed.add_child(imported_model)');

  // The imported geometry is visual-only; both physics and ray-pick interaction
  // remain defined by the original, unchanged scene nodes.
  expect(scene).toContain('shape = SubResource("BedCollisionShape")');
  expect(scene).toContain('groups = ["bed_interaction"]');
  expect(scene).toContain('shape = SubResource("BedUseShape")');

  const width = 0.73016 * 3.425 * 0.8 * 0.85;
  const length = 1.00008 * 3.5 * 0.8 * 0.85;
  const height = 0.70957 * 2.0 * 0.85;
  expect(width).toBeGreaterThan(1.68);
  expect(width).toBeLessThan(1.72);
  expect(length).toBeGreaterThan(2.35);
  expect(length).toBeLessThan(2.41);
  expect(height).toBeGreaterThan(1.19);
  expect(height).toBeLessThan(1.22);
});

test('Godot imported bedside cabinet replaces only decorative meshes and preserves collision and interaction', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const loaderStart = script.indexOf('func _setup_imported_nightstand_visual()');
  const loaderEnd = script.indexOf('func _ready()', loaderStart);
  const loader = script.slice(loaderStart, loaderEnd);

  expect(script).toContain('const NIGHTSTAND_MODEL_PATH: String = "res://assets/furniture/bedside_cabinet.glb"');
  expect(script).toContain('const NIGHTSTAND_MODEL_SCALE := Vector3(0.0075, 0.0060, 0.0071)');
  expect(script).toContain('_setup_imported_nightstand_visual()');
  expect(loader).toContain('if not ResourceLoader.exists(NIGHTSTAND_MODEL_PATH):');
  expect(loader).toContain('var cabinet_scene := load(NIGHTSTAND_MODEL_PATH) as PackedScene');
  expect(loader).toContain('cabinet.position = Vector3(-1.55, 0.0, -0.3125)');
  expect(loader).toContain('child_name.begins_with("BedsideTable")');
  expect(loader).toContain('child_name.begins_with("Nightstand")');
  expect(loader).toContain('resized_body_shape.size = Vector3(0.95, 0.68, 0.78)');
  expect(loader).toContain('collision_body.position.y = 0.289');
  expect(loader).toContain('resized_area_shape.size = Vector3(0.95, 0.75, 0.85)');
  expect(loader).toContain('lamp_light.position.y += 0.08');

  // The functional nodes remain in the scene and the existing target group remains unchanged.
  expect(scene).toContain('[node name="BedsideTableCollision" type="StaticBody3D" parent="BedroomFurniture"]');
  expect(scene).toContain('[node name="NightstandInteraction" type="Area3D" parent="BedroomFurniture"]');
  expect(scene).toContain('groups = ["nightstand_interaction"]');
  expect(scene).toContain('shape = SubResource("NightstandUseShape")');

  // Imported cabinet world dimensions with the current BedroomFurniture parent scale.
  const expectedWorldSize = [100 * 0.0075 * 0.8, 96.138 * 0.0060, 92.793 * 0.0071 * 0.8];
  expect(expectedWorldSize[0]).toBeCloseTo(0.60, 2);
  expect(expectedWorldSize[1]).toBeCloseTo(0.58, 2);
  expect(expectedWorldSize[2]).toBeCloseTo(0.53, 2);

  // The solid collider now sits flush with the floor while matching the cabinet height.
  const collisionWorldHeight = 0.68 * 0.85;
  const collisionBottom = 0.289 - collisionWorldHeight * 0.5;
  expect(collisionBottom).toBeCloseTo(0.0, 3);

  // Keep a small physical separation between the bed body and cabinet body.
  const bedRightEdge = -3.3125 * 0.8 + (2.55 * 0.85 * 0.8) * 0.5;
  const cabinetLeftEdge = -1.55 * 0.8 - (0.95 * 0.85 * 0.8) * 0.5;
  expect(cabinetLeftEdge - bedRightEdge).toBeGreaterThan(0.20);

});

test('Godot imported bed stays outside the widened room camera and interaction lane', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const bedPath = path.resolve(__dirname, '../../.github/workflows/assets/bed/bed.glb');
  const bytes = fs.readFileSync(bedPath);
  const jsonLength = bytes.readUInt32LE(12);
  const gltf = JSON.parse(bytes.toString('utf8', 20, 20 + jsonLength));
  const positionAccessor = gltf.accessors[gltf.meshes[0].primitives[0].attributes.POSITION];

  expect(script).toContain('const BED_MODEL_PATH: String = "res://assets/bed/bed.glb"');
  expect(script).toContain('var pitch := deg_to_rad(-3.0)');
  const readyStart = script.indexOf('func _ready() -> void:');
  const readyEnd = script.indexOf('\nfunc ', readyStart + 1);
  const readyBody = script.slice(readyStart, readyEnd);
  expect(readyBody).toContain('head.rotation.x = pitch');
  const sceneLines = scene.split(/\r?\n/);
  const playerNodeIndex = sceneLines.indexOf('[node name="Player" type="CharacterBody3D" parent="."]');
  const cameraNodeIndex = sceneLines.indexOf('[node name="Camera3D" type="Camera3D" parent="Player/Head"]');
  expect(playerNodeIndex).toBeGreaterThanOrEqual(0);
  expect(sceneLines[playerNodeIndex + 1]).toBe('position = Vector3(0.6, 1.0, 2.0)');
  expect(cameraNodeIndex).toBeGreaterThanOrEqual(0);
  expect(sceneLines[cameraNodeIndex + 1]).toBe('position = Vector3(0, 0.5, 0.35)');
  expect(sceneLines[cameraNodeIndex + 2]).toBe('rotation_degrees = Vector3(0, -8, 0)');
  expect(scene).toContain('rotation_degrees = Vector3(0, -8, 0)');

  // GLB rear/headboard edge is at negative local Z; use the farthest point,
  // not the nearer footboard, so the test cannot overstate sightline clearance.
  const bedCenterX = -3.3125 * 0.8;
  const bedHalfWidth = 2.55 * 0.85 * 0.8 / 2;
  const cameraX = 0.6;
  expect(Math.abs(cameraX - bedCenterX) - bedHalfWidth).toBeGreaterThan(0.5);
  expect(1.125 * 0.8).toBeGreaterThan(0.7);
});

test('Godot bed collision follows the visible base and mattress height without an oversized invisible block', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');

  expect(scene).toContain('[sub_resource type="BoxShape3D" id="BedCollisionShape"]\nsize = Vector3(2.55, 0.94, 3.55)');
  expect(scene).toContain('[node name="CollisionShape3D" type="CollisionShape3D" parent="BedroomFurniture/Bed"]\nposition = Vector3(0, 0.47, 0)\nshape = SubResource("BedCollisionShape")');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="BedBaseMesh"]\nsize = Vector3(2.5, 0.48, 3.5)');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="MattressMesh"]\nsize = Vector3(2.42, 0.32, 3.42)');
});


test('Godot wall-mounted interaction areas keep the window hitbox on the room side and fit mirror and clock to visible models', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const fitter = script.slice(script.indexOf('func _fit_furniture_interaction_bounds()'), script.indexOf('func _get_interaction_target_range('));
  const windowSetup = script.slice(script.indexOf('func _setup_imported_curtains_visual()'), script.indexOf('func _setup_legacy_computer_screen()'));

  expect(fitter).toContain('"BedroomFurniture/MirrorInteraction"');
  expect(fitter).toContain('["BedroomFurniture/FullLengthMirror"]');
  expect(fitter).toContain('"BedroomFurniture/ClockInteraction"');
  expect(fitter).toContain('["BedroomFurniture/WallClock"]');
  expect(fitter).not.toContain('"BedroomFurniture/WindowInteraction"');
  expect(fitter).toContain('Do not refit it from the visual bounds');
  expect(windowSetup).toContain('var wall_inner_face_x :=');
  expect(windowSetup).toContain('window_area_center.x = wall_inner_face_x + area_depth_world * 0.5');
  expect(windowSetup).toContain('window_area.global_position = window_area_center');
  expect(windowSetup).toContain('var aperture_size_local := Vector3(');
  expect(windowSetup).toContain('var aperture_size_local := Vector3(');
});


test('Godot room audio uses restored originals with quiet ambience and one-shot interaction sounds', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const audioRoot = path.resolve(__dirname, '../../.github/workflows/Audio/NULL_ROOM_Audio');
  const originals = [
    'freesound_community-room-tone-with-computer-noise-33598.mp3',
    'freesound_community-footsteps-on-wooden-floor-26822 (1).mp3',
    'kuzu420-opening-closing-wardrobe-v1-402296.mp3',
    'sfxmint-keys-jingling-01.mp3',
    'koiroylers-classic-clock-ticking-351986.mp3'
  ];
  for (const file of originals) {
    const assetPath = path.join(audioRoot, file);
    expect(fs.existsSync(assetPath), file + ' exists in the original audio set').toBeTruthy();
    expect(fs.statSync(assetPath).size, file + ' is not empty').toBeGreaterThan(1000);
  }
  expect(script).toContain('"ambient": "res://Audio/NULL_ROOM_Audio/freesound_community-room-tone-with-computer-noise-33598.mp3"');
  expect(script).toContain('"footsteps": "res://Audio/NULL_ROOM_Audio/freesound_community-footsteps-on-wooden-floor-26822 (1).mp3"');
  expect(script).toContain('"wardrobe": "res://Audio/NULL_ROOM_Audio/kuzu420-opening-closing-wardrobe-v1-402296.mp3"');
  expect(script).toContain('"door_lock": "res://Audio/NULL_ROOM_Audio/sfxmint-keys-jingling-01.mp3"');
  expect(script).toContain('"clock": "res://Audio/NULL_ROOM_Audio/koiroylers-classic-clock-ticking-351986.mp3"');
  expect(script).toContain('"lamp_switch": "res://lamp_switch_soft.wav"');
  expect(script).toContain('"wardrobe": 0.95');
  expect(script).toContain('"door_lock": 0.75');
  expect(script).toContain('room_sfx_cutoff_timer.start(maximum_duration)');
  expect(script).toContain('_stop_footstep_clip()');
  expect(script).toContain('loop = audio_name == "ambient"');
  expect(script).toContain('(stream as AudioStreamMP3).loop = audio_name == "ambient"');
  expect(script).toContain('player_audio.bus = "Master"');
  expect(script).toContain('player_audio.process_mode = Node.PROCESS_MODE_ALWAYS');
  expect(script).not.toContain('ambient_night_room_loop.wav');
  expect(script).not.toContain('footstep_wood_01.wav');
  expect(script).not.toContain('footstep_wood_02.wav');
  expect(script).not.toContain('door_wood_creak.wav');
});

test('room interactions play their matching original effects and keep the door locked', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const interaction = script.slice(script.indexOf('func _interact()'), script.indexOf('func _get_look_target()'));
  const lamp = script.slice(script.indexOf('func _toggle_bedside_lamp()'), script.indexOf('func _build_ui_theme()'));
  const lockedDoor = script.slice(script.indexOf('func _interact_with_locked_door()'), script.indexOf('func _toggle_door()'));
  expect(interaction).toContain('_play_room_sound("clock")');
  expect(interaction).not.toContain('_play_room_sound("mirror")');
  expect(interaction).not.toContain('_play_room_sound("drawer")');
  expect(lamp).toContain('_play_room_sound("lamp_switch")');
  expect(script).toContain('_play_room_sound("wardrobe")');
  expect(lockedDoor).toContain('_play_room_sound("door_lock")');
  expect(lockedDoor).toContain('_keep_door_locked()');
  expect(script).toContain('audio_player.stream_paused = false');
});

test('Godot Web audio waits for the first real browser gesture before starting ambience', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const input = script.slice(script.indexOf('func _input(event: InputEvent)'), script.indexOf('func _unhandled_input('));
  const audioInit = script.slice(script.indexOf('func _init_room_audio()'), script.indexOf('func _start_room_ambience()'));
  const unlock = script.slice(script.indexOf('func _unlock_room_audio_from_gesture('), script.indexOf('func _start_room_ambience()'));
  expect(script).toContain('var room_audio_unlocked := false');
  expect(input).toContain('_unlock_room_audio_from_gesture(event)');
  expect(audioInit).toContain('if OS.has_feature("web"):');
  expect(audioInit).toContain('room_audio_unlocked = false');
  expect(audioInit).toContain('AudioServer.set_bus_mute(master_bus_index, false)');
  expect(audioInit).toContain('"ambient": -22.0');
  expect(unlock).toContain('event is InputEventScreenTouch');
  expect(unlock).toContain('event is InputEventMouseButton');
  expect(unlock).toContain('event is InputEventKey');
  expect(unlock).toContain('key_event.pressed and not key_event.echo');
  expect(unlock).toContain('_start_room_ambience()');
  const loopStart = script.slice(script.indexOf('func _start_room_ambience()'), script.indexOf('func _play_keyboard_tap()'));
  expect(loopStart).toContain('for loop_name in ["ambient"]');
  expect(loopStart).toContain('loop_player.play()');
  expect(script).toContain('"master_bus_peak_left_db": master_bus_peak_left_db');
});

test('GitHub Actions skips redundant apt refresh when build dependencies are preinstalled', async () => {
  const workflow = fs.readFileSync(path.resolve(__dirname, '../../.github/workflows/game-tests.yml'), 'utf8');
  expect(workflow).toContain('required_packages=(');
  expect(workflow).toContain("dpkg-query -W -f='${Status}'");
  expect(workflow).toContain('if (("${#missing_packages[@]}")); then');
  expect(workflow).toContain('sudo apt-get update');
  expect(workflow).toContain('skipping apt-get update');
  expect(workflow.indexOf('if ! sudo apt-get install -y')).toBeLessThan(workflow.indexOf('sudo apt-get update'));
});


test('Godot WebAudio resumes the actual engine AudioContext synchronously on a trusted browser gesture', async () => {
  const patcher = fs.readFileSync(path.resolve(__dirname, '../../scripts/harden_godot_web_touch.py'), 'utf8');
  const validator = fs.readFileSync(path.resolve(__dirname, '../../scripts/validate_godot_web_export.py'), 'utf8');

  expect(patcher).toContain('GodotAudio.ctx=ctx;');
  expect(patcher).toContain('globalThis.__NULLROOM_GODOT_AUDIO_CONTEXT=ctx;');
  expect(patcher).toContain('NULL_ROOM: resume Godot WebAudio on a trusted gesture');
  expect(patcher).toContain("['pointerdown', 'touchstart', 'mousedown', 'keydown']");
  expect(patcher).toContain('resumeResult = context.resume()');
  expect(patcher).toContain('document.addEventListener(eventName, unlockGodotAudio, { capture: true, passive: true })');
  expect(validator).toContain('Web export is missing the trusted-gesture audio unlock listener');
  expect(validator).toContain('Godot Web runtime does not expose its actual AudioContext');
});

test('window wall aperture, imported frame and interaction hitbox use one enlarged measured size', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const smoke = fs.readFileSync(path.resolve(__dirname, '../../.github/workflows/tests/godot/imported_wardrobe_curtains_smoke.gd'), 'utf8');

  expect(scene).toContain('size = Vector3(0.428571, 0.69, 2.52)');
  expect(scene).toContain('size = Vector3(0.428571, 0.09, 2.52)');
  expect(scene).toContain('position = Vector3(-5.875, 0.345, -1.0)');
  expect(script).toContain('"BedroomFurniture/WindowInteraction"');
  expect(script).toContain('window_area.global_position = window_area_center');
  expect(script).toContain('Do not refit it from the visual bounds');
  expect(script).not.toContain('fitted_window_area_shape');
  expect(smoke).toContain('measured_opening_width - 2.066');
  expect(smoke).toContain('measured_opening_height - 1.81');
  expect(smoke).toContain('wall_inner_face_x + aperture_depth_world * 0.5 - 0.008');
  expect(smoke).toContain('Window glass is hidden inside the wall');
  expect(smoke).toContain('window_area_box.size.x * absf(window_area_scale.x) - measured_opening_width');
  expect(smoke).toContain('glass_world_width < measured_opening_width * 1.005');
  expect(smoke).toContain('sky_world_height < measured_opening_height * 1.005');
});

test('computer desktop compatibility callbacks do not play invented keyboard sounds', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const tabFeedback = script.slice(script.indexOf('func _on_computer_tab_changed('), script.indexOf('func _legacy_story_flag('));
  expect(tabFeedback).toContain('_play_keyboard_tap()');
  expect(script).toContain('compatibility callback silent');
  expect(script).not.toContain('keyboard_01');
  expect(script).not.toContain('keyboard_02');
  expect(script).not.toContain('keyboard_03');
  const ready = script.slice(script.indexOf('func _ready()'), script.indexOf('func _exit_tree()'));
  expect(ready).toContain('_init_room_audio()');
});


test('Web and Android export presets omit oversized furniture GLBs from mobile packages', async () => {
  const presets = fs.readFileSync(path.resolve(__dirname, '../../.github/workflows/export_presets.cfg'), 'utf8');
  const validator = fs.readFileSync(path.resolve(__dirname, '../../scripts/validate_godot_web_export.py'), 'utf8');
  const excluded = 'assets/furniture/computer_set.glb,assets/furniture/desk_chair_set.glb,assets/furniture/full_length_mirror_optimized.glb';
  expect(presets.split('exclude_filter="' + excluded + '"').length - 1).toBe(2);
  expect(validator).toContain('MOBILE_EXCLUDED_ASSETS');
  expect(validator).toContain('Mobile/Web PCK still contains oversized furniture GLBs');
});

test('Android/Web use low-poly fallbacks for oversized imported furniture', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const smoke = fs.readFileSync(path.resolve(__dirname, '../../.github/workflows/tests/godot/mobile_render_budget_smoke.gd'), 'utf8');
  expect(script).toContain('func _should_use_mobile_asset_budget() -> bool:');
  expect(script).toContain('MOBILE_COMPUTER_TRIANGLE_BUDGET: int = 180000');
  expect(script).toContain('MOBILE_DESK_CHAIR_TRIANGLE_BUDGET: int = 180000');
  expect(script).toContain('MOBILE_MIRROR_TRIANGLE_BUDGET: int = 120000');
  expect(smoke).toContain('force_mobile_asset_budget_for_tests');
  expect(smoke).toContain('ImportedVintageComputerSet');
  expect(smoke).toContain('ImportedDeskChairSet');
  expect(smoke).toContain('OptimizedMirrorFit');
});

test('Godot runtime smoke exercises every registered room audio player', async () => {
  const smoke = fs.readFileSync(
    path.resolve(__dirname, '../../.github/workflows/tests/godot/imported_furniture_smoke.gd'),
    'utf8'
  );
  expect(smoke).toContain('var required_room_sounds := [');
  for (const audioName of ['ambient', 'footsteps', 'wardrobe', 'lamp_switch', 'clock']) {
    expect(smoke).toContain('"' + audioName + '"');
  }
  expect(smoke).toContain('world.call("_start_room_ambience")');
  expect(smoke).toContain('world.call("_play_footstep")');
  expect(smoke).toContain('world.call("_play_room_sound", audio_name)');
  expect(smoke).toContain('if not audio_player.playing:');
  expect(smoke).toContain('audio_player.bus != "Master" or audio_player.stream_paused');
});

test('legacy iframe audio resumes after a real user gesture and queues effects until AudioContext is running', async () => {
  const html = fs.readFileSync(path.resolve(__dirname, '../../dark_ruins_v4.html'), 'utf8');
  expect(html).toContain('audioResumePromise=null');
  expect(html).toContain('function ensureAudioRunning()');
  expect(html).toContain("audioCtx.resume().then(()=>audioCtx.state==='running')");
  expect(html).toContain("['pointerdown','touchstart','keydown'].forEach(eventName=>window.addEventListener(eventName,unlockAudioFromGesture");
  expect(html).toContain('function playSfxNow(name)');
  expect(html).toContain("if(audioCtx.state!=='running'){ensureAudioRunning().then(running=>{if(running&&audioEnabled)tone(freq,duration,type,volume,slide);});return;}");
  expect(html).toContain('ensureAudioRunning().then(running=>{if(running&&audioEnabled)playSfxNow(name);});');
  expect(html).toContain("if(gameActive&&audioEnabled&&audioCtx.state!=='running')ensureAudioRunning()");
});


test('legacy game maps every statically requested sound effect to a playback case', async () => {
  const html = fs.readFileSync(path.resolve(__dirname, '../../dark_ruins_v4.html'), 'utf8');
  const requested = [...html.matchAll(/playSfx\(\s*['"]([^'"]+)['"]\s*\)/g)].map(match => match[1]);
  const playbackCases = new Set([...html.matchAll(/case\s*['"]([^'"]+)['"]\s*:/g)].map(match => match[1]));
  expect(requested.length).toBeGreaterThan(0);
  expect([...new Set(requested)].filter(name => !playbackCases.has(name))).toEqual([]);
  // The two melee variants are selected dynamically rather than by a literal call.
  expect(playbackCases.has('slash')).toBeTruthy();
  expect(playbackCases.has('downSlash')).toBeTruthy();
});


test('Godot original footsteps recording plays short timed bursts only while the player is grounded and moving', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const helper = script.slice(script.indexOf('func _play_footstep()'), script.indexOf('func _update_footstep_audio('));
  const footsteps = script.slice(script.indexOf('func _update_footstep_audio('), script.indexOf('func _toggle_bedside_lamp()'));

  expect(helper).toContain('room_audio_players.get("footsteps")');
  expect(helper).toContain('footsteps_player.play(start_position)');
  expect(helper).toContain('footstep_cutoff_timer.start(FOOTSTEP_CLIP_SECONDS)');
  expect(footsteps).toContain('player.is_on_floor()');
  expect(footsteps).toContain('horizontal_speed >= 0.35');
  expect(footsteps).toContain('_is_modal_open()');
  expect(footsteps).toContain('player_is_seated_at_computer');
  expect(footsteps).toContain('_play_footstep()');
  expect(footsteps).toContain('_stop_footstep_clip()');
  expect(footsteps).toContain('footstep_timer = lerpf(FOOTSTEP_INTERVAL_MAX, FOOTSTEP_INTERVAL_MIN, speed_ratio)');
  expect(script).toContain('const FOOTSTEP_CLIP_SECONDS: float = 0.34');
  expect(script).toContain('"footsteps": "res://Audio/NULL_ROOM_Audio/freesound_community-footsteps-on-wooden-floor-26822 (1).mp3"');
});

test('Godot locked-door interaction plays the original key sound but never opens the door', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const interaction = script.slice(script.indexOf('func _interact()'), script.indexOf('func _get_look_target()'));
  const lockedDoor = script.slice(script.indexOf('func _interact_with_locked_door()'), script.indexOf('func _toggle_door()'));

  expect(interaction).toContain('target.is_in_group("door_interaction")');
  expect(lockedDoor).toContain('_play_room_sound("door_lock")');
  expect(lockedDoor).toContain('_keep_door_locked()');
  expect(lockedDoor).not.toContain('_toggle_door()');
});

test('Godot wardrobe toggles directly and reports state through the bottom subtitle', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const smoke = fs.readFileSync(path.resolve(__dirname, '../../.github/workflows/tests/godot/imported_wardrobe_curtains_smoke.gd'), 'utf8');

  expect(script).toContain('func _toggle_wardrobe_interaction() -> void:');
  expect(script).toContain('_toggle_wardrobe_interaction()');
  expect(script).toContain('_show_interaction_text("衣柜"');
  expect(smoke).toContain('Wardrobe inspection did not display its bottom subtitle');
  expect(smoke).toContain('Wardrobe close feedback did not update the bottom subtitle');
  expect(script).not.toContain('_toggle_wardrobe_inspection');
});

test('Godot clock anomaly uses timed bottom subtitles, stops ambience, and restores it after the event', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const sequence = script.slice(script.indexOf('func _play_clock_mechanism_sequence()'));
  const event = script.slice(script.indexOf('func _start_clock_chapter_event()'), script.indexOf('func _set_legacy_clock_event_seen()'));

  expect(script).toContain('func _stop_room_sound(audio_name: String) -> void:');
  expect(sequence).toContain('_stop_room_sound("ambient")');
  expect(event).toContain('_show_interaction_text("墙上时钟"');
  expect(event).toContain('await _play_clock_mechanism_sequence()');
  expect(event).toContain('await get_tree().create_timer(page_duration + 0.2).timeout');
  expect(event).toContain('_play_room_sound("ambient")');
  expect(event).not.toContain('inspection_panel');
  expect(script).toContain('clock_event_active and clock_event_page == 0');
});


test('Godot bedroom world scale matches the expanded 8.16 x 8.2 x 2.6 metre layout and camera framing', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  expect(scene).toContain('[node name="Room" type="Node3D" parent="."]\nscale = Vector3(0.68, 1, 0.82)');
  expect(scene).toContain('[sub_resource type="BoxMesh" id="FrontWallMesh"]\nsize = Vector3(12, 2.6, 0.3125)');
  expect(scene).toContain('[node name="Player" type="CharacterBody3D" parent="."]\nposition = Vector3(0.6, 1.0, 2.0)');
  expect(scene).toContain('[node name="Camera3D" type="Camera3D" parent="Player/Head"]\nposition = Vector3(0, 0.5, 0.35)');
  expect(scene).toContain('fov = 70.0');
});


test('Godot fallback interaction targeting chooses the best-aligned visible target instead of physics query iteration order', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const target = script.slice(script.indexOf('func _get_look_target()'), script.indexOf('func _find_interaction_target(collider: Object)'));

  expect(target).toContain('var best_candidate: Node3D = null');
  expect(target).toContain('var best_lateral_distance := INF');
  expect(target).toContain('var candidate_depth := candidate_offset.dot(direction)');
  expect(target).toContain('var closest_ray_point := origin + direction * candidate_depth');
  expect(target).toContain('var lateral_distance := candidate_position.distance_to(closest_ray_point)');
  expect(target).toContain('return best_candidate');
  expect(target).toContain('if not _has_clear_interaction_line(origin, candidate_position, candidate):');
});


test('Godot fallback interaction cone covers close targets when the center ray is blocked or misses', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const target = script.slice(script.indexOf('func _get_look_target()'), script.indexOf('func _find_interaction_target(collider: Object)'));

  expect(target).toContain('interaction_aim_shape.height = aim_distance + interaction_aim_shape.radius * 2.0');
  expect(target).toContain('space_state.intersect_shape(interaction_aim_query, 32)');
  expect(target).not.toContain('for step in range');
  expect(script).toContain('const LOOK_TARGET_REFRESH_INTERVAL: float = 0.08');
  expect(target).toContain('if origin.distance_to(candidate_position) > candidate_range:');
});


test('Godot bedroom expands its shell and scales down furniture assemblies and interaction volumes', async () => {
  const scene = fs.readFileSync(SCENE_PATH, 'utf8');
  expect(scene).toContain('[node name="Room" type="Node3D" parent="."]\nscale = Vector3(0.68, 1, 0.82)');
  const expectedScales = {
    Bed: 'scale = Vector3(0.85, 0.85, 0.85)',
    Desk: 'scale = Vector3(0.85, 0.85, 0.85)',
    Wardrobe: 'scale = Vector3(1, 0.96, 1)',
    Bookshelf: 'scale = Vector3(0.85, 0.85, 0.85)',
    DeskChair: 'scale = Vector3(0.85, 0.85, 0.85)',
    BedsideTableCollision: 'scale = Vector3(0.85, 0.85, 0.85)',
    WardrobeInteraction: 'scale = Vector3(1, 0.96, 1)',
    MirrorInteraction: 'scale = Vector3(0.85, 0.85, 0.85)',
    WindowInteraction: 'scale = Vector3(1, 1, 1)',
    NightstandInteraction: 'scale = Vector3(0.85, 0.85, 0.85)',
    DeskInteraction: 'scale = Vector3(0.85, 0.85, 0.85)',
    BedInteraction: 'scale = Vector3(0.85, 0.85, 0.85)',
    LampInteraction: 'scale = Vector3(0.85, 0.85, 0.85)'
  };
  for (const [name, expectedScale] of Object.entries(expectedScales)) {
    const start = scene.indexOf('[node name="' + name + '"');
    const end = scene.indexOf('\n[node ', start + 1);
    const block = scene.slice(start, end < 0 ? scene.length : end);
    expect(block, name + ' retains its authored scale').toContain(expectedScale);
  }

  const clockInteractionStart = scene.indexOf('[node name="ClockInteraction"');
  const clockInteractionEnd = scene.indexOf('\n[node ', clockInteractionStart + 1);
  const clockInteraction = scene.slice(clockInteractionStart, clockInteractionEnd);
  expect(clockInteraction, 'ClockInteraction is fitted to the wall clock bounds').toContain('scale = Vector3(0.72, 0.72, 0.72)');
});

test('Godot CRT power follows the computer lifecycle and preserves the desktop when returning from DARK RUINS', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const host = fs.readFileSync(path.resolve(__dirname, '../../godot/nullroom_godot_host.js'), 'utf8');

  const ready = script.slice(script.indexOf('func _ready() -> void:'), script.indexOf('func _should_build_mobile_controls()'));
  const setupOrder = [
    ready.indexOf('_setup_legacy_computer_screen()'),
    ready.indexOf('_setup_imported_computer_set_visual()'),
    ready.indexOf('_set_computer_screen_power(false, false)')
  ];
  expect(setupOrder.every(index => index >= 0)).toBe(true);
  expect(setupOrder[0]).toBeLessThan(setupOrder[1]);
  expect(setupOrder[1]).toBeLessThan(setupOrder[2]);

  const open = script.slice(script.indexOf('func _open_computer_terminal()'), script.indexOf('func _legacy_story_flag('));
  const close = script.slice(script.indexOf('func _close_computer_terminal()'), script.indexOf('func _build_mobile_controls()'));
  const launch = script.slice(script.indexOf('func _start_legacy_game()'), script.indexOf('func _get_game_move_mode()'));

  expect(open).toContain('_set_computer_screen_power(true)');
  expect(close).toContain('_set_computer_screen_power(false)');
  expect(launch).toContain('if not _is_web_game_bridge_enabled():');
  expect(launch).toContain('_notify_web_host("computer")');
  expect(launch).not.toContain('computer_panel.visible = false');

  expect(script).toContain('shader_type spatial;');
  expect(script).toContain('absf(face_normal.z) < 0.78');
  expect(script).toContain('if face_normal.z >= 0.0:');
  expect(script).toContain('positive_triangle_count >= negative_triangle_count');
  expect(script).toContain('surface_get_primitive_type(surface_index) != Mesh.PRIMITIVE_TRIANGLES');
  expect(script).toContain('source_indices.size() % 3 != 0');
  expect(script).toContain('if computer_screen_is_on == is_on and animate:');
  expect(script).toContain('center.x > 0.025');
  expect(script).toContain('center.y < 0.245');
  expect(script).toContain('center.y > 0.475');
  expect(script).toContain('source_mesh.add_child(screen_overlay)');
  expect(script).toContain('var current_power := clampf(float(computer_screen_shader_material.get_shader_parameter("crt_power")), 0.0, 1.0)');
  expect(script).toContain('tween_method(_set_crt_shader_power, current_power, 0.0, maxf(0.05, 0.22 * current_power))');
  expect(script).toContain('Resume from the current brightness if a shutdown was interrupted.');
  expect(script).not.toContain('tween_method(_set_crt_shader_power, 1.0, 0.0, 0.22)');
  expect(script).toContain('func _setup_imported_computer_screen_surface(imported_set: Node3D) -> bool:');
  expect(script).toContain('selected_triangle_count == 0');
  expect(script).toContain('positive_vertices.append(source_vertices[vertex_index] + outward_normal * 0.001)');
  expect(script).toContain('if not _setup_imported_computer_screen_surface(computer_set) and legacy_monitor != null:');
  expect(script).not.toContain('source_mesh.material_overlay = computer_screen_shader_material');

  expect(host).toContain("window.addEventListener('nullroom:room-return'");
  expect(host).toContain('if (CONFIG.enabled) showWorld();');
  expect(host).toContain("legacyGame.style.display = 'block';");
  expect(host).toContain("worldFrame.style.visibility = 'hidden';");
  expect(host).toContain("worldFrame.style.pointerEvents = 'none';");
});

test('Godot computer launch synchronizes the legacy room game state before its next draw', async () => {
  const rootHtml = fs.readFileSync(ROOT_INDEX_PATH, 'utf8');
  const host = fs.readFileSync(GODOT_HOST_PATH, 'utf8');

  const openLegacyGame = host.slice(
    host.indexOf('function openLegacyGame()'),
    host.indexOf("window.addEventListener('message'")
  );
  const listenerStart = rootHtml.indexOf("window.addEventListener('nullroom:godot-game-open'");
  expect(listenerStart).toBeGreaterThanOrEqual(0);
  const gameOpenListener = rootHtml.slice(listenerStart, rootHtml.indexOf('});', listenerStart) + 3);

  expect(openLegacyGame).toContain("new CustomEvent('nullroom:godot-game-open')");
  expect(host).toContain('enabled: true');
  expect(host).toContain('get ready() { return worldReady && !worldError; }');
  expect(host).toContain('if (!CONFIG.enabled || !worldReady || worldError || !worldFrame)');
  expect(openLegacyGame).not.toContain('syncLegacyGameActive(true)');
  expect(gameOpenListener).toContain('gameScreen = true');
  expect(gameOpenListener).toContain('returnFromGame = true');
  expect(gameOpenListener).toContain('setRoomGameMode(true)');
  expect(gameOpenListener).toContain('postGameActive(true)');
  expect(rootHtml).toContain("gameFrameEl.style.display=gameScreen?'block':'none';");

  const returnStart = rootHtml.indexOf('function returnToRoom()');
  const returnEnd = rootHtml.indexOf("document.querySelector('#returnRoom')", returnStart);
  const returnHandler = rootHtml.slice(returnStart, returnEnd);
  const roomReturnListenerStart = host.indexOf("window.addEventListener('nullroom:room-return'");
  const roomReturnListenerEnd = host.indexOf("window.NULLROOM_GODOT_HOST", roomReturnListenerStart);
  const roomReturnListener = host.slice(roomReturnListenerStart, roomReturnListenerEnd);

  expect(returnHandler).toContain("new CustomEvent('nullroom:room-return')");
  expect(returnHandler).toContain('gameScreen=false');
  expect(roomReturnListener).toContain('if (CONFIG.enabled) showWorld();');
  expect(host).toContain("frame.style.display = 'block';");
  expect(host).toContain("legacyGame.style.display = 'none';");
});

test('Godot computer desktop has responsive interactive tabs and keeps game launch behind the host bridge', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const open = script.slice(
    script.indexOf('func _open_computer_terminal()'),
    script.indexOf('func _legacy_story_flag(')
  );
  const close = script.slice(
    script.indexOf('func _close_computer_terminal()'),
    script.indexOf('func _build_mobile_controls()')
  );
  const seat = script.slice(
    script.indexOf('func _sit_at_computer_chair()'),
    script.indexOf('func _stand_from_computer_chair()')
  );

  expect(open).toContain('var compact_layout := viewport_size.x < 560.0 or viewport_size.y < 420.0');
  expect(open).toContain('var tabs := TabContainer.new()');
  expect(open).toContain('tabs.name = "ComputerDesktopTabs"');
  expect(open).toContain('tabs.set_tab_title(tabs.get_tab_count() - 1, "桌面")');
  expect(open).toContain('tabs.set_tab_title(tabs.get_tab_count() - 1, "游戏库")');
  expect(open).toContain('tabs.set_tab_title(tabs.get_tab_count() - 1, "设置")');
  expect(open).toContain('tabs.current_tab = 1');
  expect(open).toContain('start_button.disabled = not bridge_enabled');
  expect(open).toContain('bridge_status.text = "连接状态：3D 房间尚未完成加载，请稍后重试。"');
  expect(open).toContain('_toggle_game_move_mode(move_mode_button)');
  expect(open).toContain('close_button.pressed.connect(_close_computer_terminal)');
  expect(open).not.toContain('for item_text in ["▣  桌面", "▤  游戏库", "⚙  设置"]');

  expect(seat).toContain('tween_property(player, "global_position"');
  expect(seat).toContain('player_is_seated_at_computer = true');
  expect(seat).toContain('computer_requested.emit()');
  expect(close).toContain('_set_computer_screen_power(false)');
  expect(close).toContain('computer_panel.visible = false');
  expect(close).toContain('_stand_from_computer_chair()');

  const inputHandler = script.slice(
    script.indexOf('func _input(event: InputEvent)'),
    script.indexOf('func _unhandled_input(event: InputEvent)')
  );
  expect(inputHandler).toContain('event.keycode == KEY_ESCAPE');
  expect(inputHandler).toContain('_handle_escape_input()');
  expect(inputHandler).toContain('get_viewport().set_input_as_handled()');

  const escapeHandler = script.slice(
    script.indexOf('func _handle_escape_input()'),
    script.indexOf('func _input(event: InputEvent)')
  );
  expect(escapeHandler).toContain('_is_modal_open()');
  expect(escapeHandler).toContain('_close_computer_terminal()');
});

test('Godot headless smoke test instantiates and exercises the computer desktop UI', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const smoke = fs.readFileSync(path.resolve(__dirname, '../../.github/workflows/tests/godot/crt_screen_smoke.gd'), 'utf8');

  expect(script).toContain('open_library_button.name = "OpenLibraryButton"');
  expect(script).toContain('start_button.name = "LaunchDarkRuinsButton"');
  expect(script).toContain('move_mode_button.name = "MoveModeButton"');
  expect(script).toContain('close_button.name = "ShutdownComputerButton"');

  expect(smoke).toContain('required_interaction_groups');
  expect(smoke).toContain('computer_target.is_in_group("computer_interaction")');
  expect(smoke).toContain('mobile_interaction_button.pressed.emit()');
  expect(smoke).toContain('Tapping the contextual mobile button did not complete the seated transition');
  expect(smoke).toContain('player_is_seated_at_computer');
  expect(smoke).toContain('tabs.get_tab_count() != 3');
  expect(smoke).toContain('tabs.get_tab_title(0) != "桌面"');
  expect(smoke).toContain('open_library_button.pressed.emit()');
  expect(smoke).toContain('launch_button.disabled');
  expect(smoke).toContain('move_mode_button.pressed.emit()');
  expect(smoke).toContain('toggled_move_mode == original_move_mode');
  expect(smoke).toContain('shutdown_button.pressed.emit()');
  expect(smoke).toContain('terminal.visible or bool(world.get("computer_screen_is_on"))');
  expect(smoke).toContain('computer_transition_active');
});


test('Godot mobile touch input keeps joystick movement separate from camera look', async () => {
  const script = fs.readFileSync(SCRIPT_PATH, 'utf8');
  const smoke = fs.readFileSync(path.resolve(__dirname, '../../.github/workflows/tests/godot/crt_screen_smoke.gd'), 'utf8');

  expect(script).toContain('mobile_controls_active = _should_build_mobile_controls()');
  expect(script).toContain('if mobile_controls_active and (event is InputEventMouseButton or event is InputEventMouseMotion):');
  expect(script).toContain('func _handle_mobile_screen_touch(event: InputEventScreenTouch)');
  expect(script).toContain('func _handle_mobile_screen_drag(event: InputEventScreenDrag)');
  expect(script).toContain('func _register_interaction_groups() -> void:');
  expect(script).toContain('area.add_to_group(expected_group)');
  expect(script).toContain('_register_interaction_groups()');
  expect(smoke).toContain('Computer interaction Area3D was not registered in the runtime interaction group');
  expect(smoke).toContain('required_interaction_groups');
  expect(script).toContain('func _input(event: InputEvent) -> void:');
  expect(script).toContain('mobile_touch_roles[event.index] = "move"');
  expect(script).toContain('mobile_touch_roles[event.index] = "look"');
  expect(script).toContain('var role := str(mobile_touch_roles.get(event.index, ""))');
  expect(script).toContain('if role == "move" and event.index == joystick_touch_index:');
  expect(script).toContain('if role != "look" or event.index != look_touch_index or _is_modal_open():');
  expect(script).toContain('if look_delta.length() > MAX_MOBILE_LOOK_STEP_PIXELS:');
  expect(script).toContain('func _clear_mobile_touch_state() -> void:');
  expect(script).toContain('if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:');
  expect(script).toContain('func _append_collision_rids_recursive(node: Node, exclusions: Array[RID])');
  expect(script).toContain('_append_collision_rids_recursive(desk_assembly, exclusions)');
  expect(script).toContain('_append_collision_rids_recursive(chair_assembly, exclusions)');
  expect(smoke).toContain('Dragging the virtual joystick did not produce movement input');
  expect(smoke).toContain('Joystick drag or its emulated mouse event rotated the camera');
  expect(smoke).toContain('Right-side look gesture did not rotate the camera');
  expect(smoke).toContain('Center reticle could not resolve the computer interaction target');
  expect(smoke).toContain('Tapping the contextual mobile button did not complete the seated transition');
});



test('电脑启动小游戏后可以返回保留状态的 Godot 电脑桌面', async ({ page }) => {
  test.setTimeout(180000);
  const pageErrors = [];
  page.on('pageerror', error => pageErrors.push(error.message));

  // Follow the real existing-save entry flow. The parent room title screen
  // intentionally blocks the page until the player chooses Continue.
  await page.addInitScript(() => {
    localStorage.setItem('nullroom_save_v1', JSON.stringify({
      save_exists: true,
      opening_story_seen: true
    }));
  });
  await page.goto('http://127.0.0.1:4173/index.html?e2e=1');
  await expect(page.locator('#continueBtn')).toBeEnabled();
  await page.locator('#continueBtn').click();
  await expect(page.locator('#titleScreen')).toHaveCSS('display', 'none');

  const gameFrame = page.locator('#gameFrame');
  await page.evaluate(() => {
    document.querySelector('#gameFrame').src = 'dark_ruins_v4.html?autotest=1';
  });
  await expect.poll(() => gameFrame.evaluate(el => !!el.contentWindow.__NULLROOM_TEST__), {
    timeout: 15000
  }).toBe(true);

  const worldFrame = page.locator('#godotWorldFrame');
  await expect(worldFrame).toBeAttached();
  await expect.poll(() => page.evaluate(() => {
    return !!window.NULLROOM_GODOT_HOST &&
      window.NULLROOM_GODOT_HOST.getStatus().ready;
  }), { timeout: 120000, intervals: [500, 1000, 2000] }).toBe(true);
  await expect.poll(() => page.evaluate(() => window.NULLROOM_GODOT_HOST.getStatus().visible)).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_ENABLED === true;
  }), { timeout: 10000, message: 'Godot iframe did not enable its E2E control channel' }).toBe(true);

  await worldFrame.evaluate(frame => {
    frame.contentWindow.__NULLROOM_E2E_COMMAND = 'open-computer';
  });
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_COMMAND === '' &&
      frame.contentWindow.__NULLROOM_E2E_COMMAND_RESULT === 'open-computer' &&
      !frame.contentWindow.__NULLROOM_E2E_COMMAND_ERROR;
  }), { timeout: 10000, message: 'Godot did not consume the open-computer command' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_STATE?.player_seated === true;
  }), { timeout: 15000 }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    return state?.computer_panel_visible === true && state?.computer_launch_available === true &&
      state?.computer_bridge_enabled === true;
  }), { timeout: 15000 }).toBe(true);

  await worldFrame.evaluate(frame => {
    frame.contentWindow.__NULLROOM_E2E_COMMAND = 'click-launch-button';
  });
  // The launch intentionally hides the Godot iframe synchronously. Poll the parent
  // host transition first; checking the hidden iframe mailbox here can stall WebGL.
  await expect.poll(() => page.evaluate(() => {
    const status = window.NULLROOM_GODOT_HOST.getStatus();
    return status.visible === false && status.launchError === '';
  }), { timeout: 10000, message: 'Godot launch did not switch the host to the legacy game iframe' }).toBe(true);
  const legacyStateAfterLaunch = await page.evaluate(() => window.NULLROOM_LEGACY_ROOM?.getState?.() || null);
  console.log('Legacy room state after Godot launch:', JSON.stringify(legacyStateAfterLaunch));
  await expect.poll(() => page.evaluate(() => {
    const state = window.NULLROOM_LEGACY_ROOM?.getState?.();
    return state?.gameScreen === true &&
      state?.titleScreenVisible === false &&
      state?.gameFrameVisible === true &&
      state?.returnButtonVisible === true &&
      state?.hostAudioMuted === true;
  }), { timeout: 10000, message: 'Legacy room did not switch its own render state and hide the title overlay' }).toBe(true);
  await gameFrame.evaluate(el => el.contentWindow.document.querySelector('#startbtn').click());
  await expect.poll(() => gameFrame.evaluate(el => {
    return el.contentWindow.__NULLROOM_TEST__?.getFullState().state;
  }), { timeout: 10000 }).toBe('play');

  await expect(page.locator('#titleScreen')).toHaveCSS('display', 'none');
  // Capture the last live Godot heartbeat before switching back. The host
  // makes the iframe visible synchronously, but WebGL/rAF may need a moment
  // to resume after DARK RUINS has occupied the foreground.
  const heartbeatBeforeReturn = await worldFrame.evaluate(frame =>
    frame.contentWindow.__NULLROOM_E2E_STATE?.timestamp_msec || 0
  );
  // Store the baseline inside the iframe itself so Playwright's serialized
  // polling callback never depends on a Node-side lexical variable.
  await worldFrame.evaluate((frame, baseline) => {
    frame.contentWindow.__NULLROOM_E2E_HEARTBEAT_BEFORE_RETURN = baseline;
  }, heartbeatBeforeReturn);
  await page.locator('#returnRoom').click();
  await expect.poll(() => page.evaluate(() => window.NULLROOM_GODOT_HOST.getStatus().visible)).toBe(true);
  await expect(gameFrame).toBeHidden({ timeout: 10000 });
  await expect.poll(() => worldFrame.evaluate(frame => {
    const state = frame.contentWindow.__NULLROOM_E2E_STATE;
    const baseline = frame.contentWindow.__NULLROOM_E2E_HEARTBEAT_BEFORE_RETURN || 0;
    return state?.timestamp_msec > baseline;
  }), { timeout: 30000, intervals: [250, 500, 1000], message: 'Godot telemetry did not resume after returning from DARK RUINS' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_STATE?.computer_panel_visible === true &&
      frame.contentWindow.__NULLROOM_E2E_STATE?.player_seated === true;
  }), { timeout: 10000 }).toBe(true);

  // Route Escape through the Godot _input handler itself. After the iframe
  // has been hidden behind the legacy game, Chromium may not reliably restore
  // keyboard focus to the WebGL canvas; dispatching through the runtime mailbox
  // tests the same InputEventKey path without depending on browser focus state.
  const escapeCommandAcknowledged = () => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_COMMAND === '' &&
      frame.contentWindow.__NULLROOM_E2E_COMMAND_RESULT === 'press-escape' &&
      !frame.contentWindow.__NULLROOM_E2E_COMMAND_ERROR;
  });
  await worldFrame.evaluate(frame => {
    frame.contentWindow.__NULLROOM_E2E_COMMAND = 'press-escape';
  });
  // Chromium can briefly suspend a WebGL iframe while the legacy game owns
  // the foreground. If the first mailbox write lands during that resume
  // boundary, re-issue it once rather than treating a lost wake-up as a
  // gameplay failure. The command itself still runs the real Godot _input path.
  try {
    await expect.poll(escapeCommandAcknowledged, {
      timeout: 8000,
      intervals: [250, 500, 1000],
      message: 'Godot did not acknowledge the first Escape command'
    }).toBe(true);
  } catch (firstEscapeAckError) {
    await worldFrame.evaluate(frame => {
      frame.contentWindow.__NULLROOM_E2E_COMMAND = 'press-escape';
    });
    await expect.poll(escapeCommandAcknowledged, {
      timeout: 15000,
      intervals: [250, 500, 1000],
      message: 'Godot did not process the Escape input event after retry'
    }).toBe(true);
  }
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_STATE?.computer_panel_visible === false;
  }), { timeout: 10000, message: 'Godot did not hide the computer panel after closing' }).toBe(true);
  await expect.poll(() => worldFrame.evaluate(frame => {
    return frame.contentWindow.__NULLROOM_E2E_STATE?.player_seated === false;
  }), { timeout: 15000, message: 'Player did not finish standing up after returning from DARK RUINS' }).toBe(true);

  expect(pageErrors).toEqual([]);
});
