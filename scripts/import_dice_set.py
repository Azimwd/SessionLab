"""Copy the supplied GLB unchanged and record its inspected mesh/face catalogue."""
import hashlib
import json
from pathlib import Path
import struct
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCE_SHA256 = '31919d4ff516dd1b17a15d311983b525aa83697e4db2e8d405bf66d5a993de6c'
MESHES = [[8, 4, 9, 6, 7, 0], [1, 10, 11, 5, 3, 2],
          [12, 16, 17, 15, 14, 13], [22, 19, 23, 20, 21, 18],
          [24, 28, 29, 27, 26, 25], [30, 34, 35, 33, 32, 31],
          [36, 40, 41, 39, 38, 37]]
# Values inspected against the embedded atlas, in NORMAL attribute group order.
# D4: the omitted number on the bottom face identifies the upper vertex.
# D20: the crescent symbol is 20. D10: the printed zero represents ten.
VALUES = {4: [2, 4, 3, 1], 6: [4, 1, 3, 6, 5, 2],
          8: [7, 1, 4, 6, 5, 3, 2, 8],
          10: [9, 5, 3, 7, 1, 8, 2, 6, 4, 10],
          12: [8, 2, 7, 4, 10, 12, 3, 9, 1, 6, 11, 5],
          20: [14, 11, 16, 19, 2, 5, 10, 7, 4, 18, 3, 17, 6, 9, 12, 15, 20, 8, 13, 1]}


def main(source):
    raw = source.read_bytes()
    if hashlib.sha256(raw).hexdigest() != SOURCE_SHA256:
        raise ValueError('Другая модель: сначала проверьте mesh, UV и нумерацию граней')
    assert raw[:4] == b'glTF' and struct.unpack_from('<I', raw, 4)[0] == 2
    size = struct.unpack_from('<I', raw, 12)[0]
    gltf = json.loads(raw[20:20 + size])
    assert len(gltf['meshes']) == 42 and len(gltf['materials']) == 7
    assert not gltf.get('extensionsRequired')
    catalogue = {'sha256': hashlib.sha256(raw).hexdigest(),
                 'credit': gltf['asset']['extras'], 'values': VALUES,
                 'sets': [{'id': i, 'name': f'Набор {i + 1}',
                           'meshes': dict(zip(VALUES, meshes))}
                          for i, meshes in enumerate(MESHES)]}
    destination = ROOT / 'frontend/public/assets/dice'
    destination.mkdir(parents=True, exist_ok=True)
    destination.joinpath('rpg_dice_set.glb').write_bytes(raw)
    ROOT.joinpath('frontend/src/features/room/dice/catalogue.json').write_text(
        json.dumps(catalogue, ensure_ascii=False, indent=2) + '\n', encoding='utf-8')
    destination.joinpath('LICENSE.md').write_text(
        '# RPG Dice Set\n\nAuthor: ghosted (dianaavlis2002)\n\n'
        'https://sketchfab.com/dianaavlis2002\n\n'
        'Source: https://sketchfab.com/3d-models/rpg-dice-set-2498c370c56842f89fa3d7096c72ed56\n\n'
        'License: Creative Commons Attribution 4.0 International\n'
        'https://creativecommons.org/licenses/by/4.0/\n\n'
        'The GLB supplied by the project owner is included byte-for-byte unchanged.\n'
        'Runtime: independent mesh centering/scaling and rigid rotations for replay.\n'
        'No new dice meshes or replacement textures.\n', encoding='utf-8')
    print(catalogue['sha256'])


if __name__ == '__main__':
    main(Path(sys.argv[1]))
