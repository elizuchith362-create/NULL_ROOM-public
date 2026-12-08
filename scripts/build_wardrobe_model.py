#!/usr/bin/env python3
"""Build NULL_ROOM's operable double-door wardrobe GLB from the two uploaded source assets."""
from __future__ import annotations
import argparse
import io
import json
import struct
from pathlib import Path
import numpy as np
import trimesh
from PIL import Image

BODY_DEFAULT = Path('20261206155806_678e54e3.glb')
DOOR_DEFAULT = Path('20261206160453_f8aaa67e.glb')
OUTPUT_DEFAULT = Path('.github/workflows/assets/furniture/Operable_Double_Door_Wardrobe.glb')
DOOR_HEIGHT_RATIO = 1.70 / 1.96
LOWER_REVEAL = 0.06
FRONT_CLEARANCE = -0.018
DOOR_THICKNESS_SCALE = 1.5


def flatten_scene(path: Path) -> trimesh.Trimesh:
    scene = trimesh.load(path, force='scene')
    parts = []
    for node_name in scene.graph.nodes_geometry:
        transform, geometry_name = scene.graph.get(node_name)
        mesh = scene.geometry[geometry_name].copy()
        mesh.apply_transform(transform)
        parts.append(mesh)
    if not parts:
        raise RuntimeError(f'{path} contains no mesh geometry')
    return trimesh.util.concatenate(parts)


def optimize_glb_images(path: Path) -> None:
    """Re-encode embedded texture maps as compact JPEGs and rebuild GLB chunks."""
    data = path.read_bytes()
    if data[:4] != b'glTF':
        raise RuntimeError('Generated model is not a GLB file')
    version, total_length = struct.unpack_from('<II', data, 4)
    if version != 2 or total_length != len(data):
        raise RuntimeError('Generated GLB header is invalid')
    offset = 12
    chunks = []
    while offset < len(data):
        chunk_length, chunk_type = struct.unpack_from('<II', data, offset)
        offset += 8
        chunks.append((chunk_type, data[offset:offset + chunk_length]))
        offset += chunk_length
    json_chunk = next(payload for kind, payload in chunks if kind == 0x4E4F534A)
    bin_chunk = next(payload for kind, payload in chunks if kind == 0x004E4942)
    document = json.loads(json_chunk.decode('utf-8').rstrip(' \t\r\n\0'))

    roles = {}
    for material in document.get('materials', []):
        pbr = material.get('pbrMetallicRoughness', {})
        for role, texture_info in (
            ('base', pbr.get('baseColorTexture')),
            ('normal', material.get('normalTexture')),
            ('metalrough', pbr.get('metallicRoughnessTexture')),
        ):
            if texture_info:
                texture_index = texture_info.get('index')
                if texture_index is not None and texture_index < len(document.get('textures', [])):
                    image_index = document['textures'][texture_index].get('source')
                    if image_index is not None:
                        roles.setdefault(image_index, set()).add(role)

    image_views = {
        image['bufferView']: index
        for index, image in enumerate(document.get('images', []))
        if 'bufferView' in image
    }
    new_bin = bytearray()
    for view_index, view in enumerate(document.get('bufferViews', [])):
        old_offset = view.get('byteOffset', 0)
        old_length = view['byteLength']
        raw = bin_chunk[old_offset:old_offset + old_length]
        if view_index in image_views:
            image_index = image_views[view_index]
            image = Image.open(io.BytesIO(raw)).convert('RGB')
            image_buffer = io.BytesIO()
            quality = 95 if 'normal' in roles.get(image_index, set()) else 90
            image.save(
                image_buffer, format='JPEG', quality=quality,
                optimize=True, progressive=False, subsampling=0
            )
            raw = image_buffer.getvalue()
            document['images'][image_index]['mimeType'] = 'image/jpeg'
        while len(new_bin) % 4:
            new_bin.append(0)
        view['byteOffset'] = len(new_bin)
        view['byteLength'] = len(raw)
        new_bin.extend(raw)

    # Timber is dielectric, not metallic. Keep the source PBR maps but correct
    # the authored all-metallic default so the cabinet does not render chrome-like.
    for material in document.get('materials', []):
        pbr = material.get('pbrMetallicRoughness', {})
        pbr['metallicFactor'] = 0.0
        pbr['roughnessFactor'] = max(float(pbr.get('roughnessFactor', 1.0)), 0.78)

    document['buffers'][0]['byteLength'] = len(new_bin)
    json_bytes = json.dumps(document, separators=(',', ':'), ensure_ascii=False).encode('utf-8')
    while len(json_bytes) % 4:
        json_bytes += b' '
    while len(new_bin) % 4:
        new_bin.append(0)
    output = bytearray(b'glTF')
    output.extend(struct.pack('<II', 2, 0))
    output.extend(struct.pack('<II', len(json_bytes), 0x4E4F534A))
    output.extend(json_bytes)
    output.extend(struct.pack('<II', len(new_bin), 0x004E4942))
    output.extend(new_bin)
    struct.pack_into('<I', output, 8, len(output))
    path.write_bytes(output)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument('--body', type=Path, default=BODY_DEFAULT)
    parser.add_argument('--door', type=Path, default=DOOR_DEFAULT)
    parser.add_argument('--output', type=Path, default=OUTPUT_DEFAULT)
    args = parser.parse_args()
    for source in (args.body, args.door):
        if not source.is_file():
            raise FileNotFoundError(f'Required uploaded wardrobe source is missing: {source}')

    body = flatten_scene(args.body)
    door = flatten_scene(args.door)
    body_bounds = body.bounds.copy()
    body_size = body.extents.copy()
    if min(body_size) <= 0.01:
        raise RuntimeError(f'Invalid wardrobe carcass bounds: {body_bounds.tolist()}')

    # The uploaded door is authored as a horizontal panel. Bake a quarter-turn
    # around Z so its long axis becomes vertical and local X matches the hinge fitter.
    door.apply_transform(trimesh.transformations.rotation_matrix(np.pi / 2.0, [0, 0, 1]))
    door_bounds = door.bounds.copy()
    door_size = door.extents.copy()
    target_leaf_width = float(body_size[0] * 0.5)
    target_leaf_height = float(body_size[1] * DOOR_HEIGHT_RATIO)
    width_ratio = target_leaf_width / float(door_size[0])
    height_ratio = target_leaf_height / float(door_size[1])
    if not 0.85 <= width_ratio <= 1.20:
        raise RuntimeError(f'Door width correction exceeds runtime fitter range: {width_ratio:.4f}')
    if not 0.55 <= height_ratio <= 1.20:
        raise RuntimeError(f'Door height correction exceeds runtime fitter range: {height_ratio:.4f}')

    # Keep UVs and PBR maps. Fit one complete source leaf to exactly half
    # the measured carcass, then mirror that same leaf for the opposite side.
    door.vertices[:, 0] = (door.vertices[:, 0] - door_bounds[0, 0]) * width_ratio
    door.vertices[:, 1] = (door.vertices[:, 1] - door_bounds[0, 1]) * height_ratio
    door.vertices[:, 2] = (door.vertices[:, 2] - door_bounds[0, 2]) * DOOR_THICKNESS_SCALE

    center_x = float((body_bounds[0, 0] + body_bounds[1, 0]) * 0.5)
    door.vertices[:, 0] += body_bounds[0, 0]
    door.vertices[:, 1] += float(body_bounds[0, 1]) + LOWER_REVEAL
    door.vertices[:, 2] += float(body_bounds[1, 2]) - float(door.extents[2]) + FRONT_CLEARANCE

    left = door
    right = left.copy()
    right.vertices[:, 0] = 2.0 * center_x - right.vertices[:, 0]
    right.invert()

    # Exact node contract consumed by main_world.gd:
    # one Wardrobe_Body mesh and two pivot nodes with named mesh descendants.
    result = trimesh.Scene()
    result.add_geometry(body, node_name='Wardrobe_Body', geom_name='Wardrobe_Body', parent_node_name='world')
    identity = np.eye(4)
    result.graph.update(frame_to='Door_Left_Pivot', frame_from='world', matrix=identity)
    result.add_geometry(left, node_name='Door_Left_Mesh', geom_name='Door_Left_Mesh', parent_node_name='Door_Left_Pivot')
    result.graph.update(frame_to='Door_Right_Pivot', frame_from='world', matrix=identity)
    result.add_geometry(right, node_name='Door_Right_Mesh', geom_name='Door_Right_Mesh', parent_node_name='Door_Right_Pivot')

    args.output.parent.mkdir(parents=True, exist_ok=True)
    result.export(args.output, file_type='glb')
    optimize_glb_images(args.output)

    # Reopen the actual exported GLB and validate node hierarchy, UV/materials,
    # equal door heights, exact centre seam, outer coverage and front clearance.
    check = trimesh.load(args.output, force='scene')
    node_map = {}
    for node_name in check.graph.nodes_geometry:
        transform, geometry_name = check.graph.get(node_name)
        geom = check.geometry[geometry_name].copy()
        geom.apply_transform(transform)
        node_map[node_name] = geom
    required = {'Wardrobe_Body', 'Door_Left_Mesh', 'Door_Right_Mesh'}
    if not required.issubset(node_map):
        raise RuntimeError(f'Exported GLB is missing required mesh nodes: {required - set(node_map)}')
    for node_name in ('Door_Left_Pivot', 'Door_Right_Pivot'):
        if node_name not in check.graph.nodes:
            raise RuntimeError(f'Exported GLB is missing required pivot node: {node_name}')

    exported_body = node_map['Wardrobe_Body']
    exported_left = node_map['Door_Left_Mesh']
    exported_right = node_map['Door_Right_Mesh']
    bb, lb, rb = exported_body.bounds, exported_left.bounds, exported_right.bounds
    seam_gap = float(rb[0, 0] - lb[1, 0])
    left_outer = float(lb[0, 0] - bb[0, 0])
    right_outer = float(bb[1, 0] - rb[1, 0])
    height_delta = abs(float(exported_left.extents[1] - exported_right.extents[1]))

    for label, mesh in [('body', exported_body), ('left door', exported_left), ('right door', exported_right)]:
        if mesh.visual.kind != 'texture' or getattr(mesh.visual, 'uv', None) is None:
            raise RuntimeError(f'{label} lost its UV/material data during GLB export')
        if getattr(mesh.visual, 'material', None) is None:
            raise RuntimeError(f'{label} lost its PBR material during GLB export')
    if abs(seam_gap) > 1e-5 or abs(left_outer) > 1e-5 or abs(right_outer) > 1e-5:
        raise RuntimeError(f'Door edges do not meet carcass exactly: seam={seam_gap}, outer={left_outer}/{right_outer}')
    if abs(float(exported_left.extents[1]) - target_leaf_height) > 1e-4 or height_delta > 1e-5:
        raise RuntimeError('Door leaf heights are not equal to the restored 1.70/1.96 carcass ratio')
    if exported_left.extents[2] <= 0.035:
        raise RuntimeError('Door panel is too thin for the runtime moving collider')
    if abs(float(lb[1, 2] - bb[1, 2]) - FRONT_CLEARANCE) > 1e-5:
        raise RuntimeError('Door outer faces are not recessed 18 mm behind the carcass front plane')

    triangles = sum(len(mesh.faces) for mesh in node_map.values())
    print(f'Created {args.output} ({args.output.stat().st_size:,} bytes)')
    print(f'Carcass bounds: {np.round(bb, 6).tolist()}')
    print(f'Door dimensions: {np.round(exported_left.extents, 6).tolist()} m each')
    print(f'Door seam: {seam_gap:.6f} m; outer gaps: {left_outer:.6f}/{right_outer:.6f} m')
    print(f'Triangles: {triangles:,}; material/UV checks: passed')


if __name__ == '__main__':
    main()
