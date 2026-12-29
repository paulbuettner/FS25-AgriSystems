#!/usr/bin/env python3
"""Builds the gloss maps and Farm_Biosecurity/Assets/dirtPatches.i3d from the patch textures.

A blended surface still reflects the sun where it is transparent. So the mesh follows the
outline of the dirt and the gloss map takes the shine away towards the edge.
Needs ImageMagick. Run it after render.js: python3 tools/artwork/patch_mesh.py
The shipped mesh is saved as "i3D binary" in GIANTS Editor. To rebuild it, delete
dirtPatches.i3d.shapes, run this script and save the i3d that way again.
"""
import math
import subprocess
from pathlib import Path

ASSETS = Path(__file__).resolve().parents[2] / "Farm_Biosecurity" / "Assets"
SMOOTHNESS = {"manure": 0.35, "mud": 0.45, "straw": 0.1, "puddle": 0.9}  # order of the shapes
VARIANTS, SPOKES, GRID, MIN_ALPHA = 3, 32, 128, 0.06


def outline(name):
    """Radius of the dirt in every direction, 1 is the middle of a texture side."""
    alpha = subprocess.run(["convert", str(ASSETS / f"{name}.dds[0]"), "-alpha", "extract", "-resize", f"{GRID}x{GRID}!",
                            "-depth", "8", "gray:-"], check=True, capture_output=True).stdout
    assert len(alpha) == GRID * GRID
    radii = [0.05] * SPOKES
    for index, value in enumerate(alpha):
        if value < MIN_ALPHA * 255:
            continue
        x, y = (index % GRID + 0.5) / GRID * 2 - 1, (index // GRID + 0.5) / GRID * 2 - 1
        position = math.atan2(y, x) / (2 * math.pi) * SPOKES
        for spoke in (math.floor(position), math.floor(position) + 1):
            # Mirrored as well, so the outline fits whichever way up the engine reads the texture.
            for i in (spoke % SPOKES, -spoke % SPOKES):
                radii[i] = max(radii[i], math.hypot(x, y) / math.cos(math.pi / SPOKES) + 1.5 / GRID)
    # The mesh must not leave the texture.
    return [min(r, 1 / max(abs(math.cos(a)), abs(math.sin(a))))
            for r, a in ((r, 2 * math.pi * i / SPOKES) for i, r in enumerate(radii))]


def shape(name, number):
    points = [(0.0, 0.0)] + [(r * math.cos(2 * math.pi * i / SPOKES), r * math.sin(2 * math.pi * i / SPOKES))
                             for i, r in enumerate(outline(name))]
    lines = [f'    <IndexedTriangleSet name="{name}" shapeId="{number}" isOptimized="false">',
             f'      <Vertices count="{len(points)}" normal="true" uv0="true">']
    lines += [f'        <v p="{x:.4f} 0 {-y:.4f}" n="0 1 0" t0="{(x + 1) / 2:.4f} {(y + 1) / 2:.4f}"/>' for x, y in points]
    lines += ["      </Vertices>", f'      <Triangles count="{SPOKES}">']
    lines += [f'        <t vi="0 {i + 1} {(i + 1) % SPOKES + 1}"/>' for i in range(SPOKES)]
    lines += ["      </Triangles>", '      <Subsets count="1">',
              f'        <Subset firstVertex="0" numVertices="{len(points)}" firstIndex="0" numIndices="{SPOKES * 3}"/>',
              "      </Subsets>", "    </IndexedTriangleSet>"]
    return lines


def main():
    names = [f"{kind}{variant}" for kind in SMOOTHNESS for variant in range(1, VARIANTS + 1)]
    files, materials, shapes, scene = [], [], [], []
    for number, name in enumerate(names, 1):
        # Red is smoothness, green ambient occlusion, blue metal.
        subprocess.run(["convert", str(ASSETS / f"{name}.dds[0]"), "-alpha", "extract", "-resize", "256x256",
                        "-channel", "B", "-evaluate", "set", "0", "+channel", "-define", "dds:compression=dxt1",
                        "-define", "dds:mipmaps=8", str(ASSETS / f"{name}_specular.dds")], check=True)
        files += [f'    <File fileId="{number}" filename="{name}.dds"/>',
                  f'    <File fileId="{number + len(names)}" filename="{name}_specular.dds"/>']
        materials += [f'    <Material name="{name}" materialId="{number}" diffuseColor="1 1 1 1" '
                      f'specularColor="{SMOOTHNESS[name[:-1]]} 1 0" alphaBlending="true">',
                      f'      <Texture fileId="{number}"/>', f'      <Glossmap fileId="{number + len(names)}"/>', "    </Material>"]
        shapes += shape(name, number)
        scene.append(f'    <Shape shapeId="{number}" name="{name}" nodeId="{number}" materialIds="{number}" clipDistance="120" '
                     'castsShadows="false" receiveShadows="true" decalLayer="1"/>')
    lines = ['<?xml version="1.0" encoding="iso-8859-1"?>',
             '<i3D name="dirtPatches" version="1.6" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance" '
             'xsi:noNamespaceSchemaLocation="http://i3d.giants.ch/schema/i3d-1.6.xsd">',
             "  <Asset>", '    <Export program="AgriSystems" version="1.0"/>', "  </Asset>",
             "  <Files>", *files, "  </Files>", "  <Materials>", *materials, "  </Materials>",
             "  <Shapes>", *shapes, "  </Shapes>", "  <Scene>", *scene, "  </Scene>", "</i3D>"]
    if (ASSETS / "dirtPatches.i3d.shapes").exists():
        print("dirtPatches.i3d is the binary Editor export and stays; only the gloss maps were written.")
        return
    (ASSETS / "dirtPatches.i3d").write_text("\n".join(lines) + "\n", encoding="iso-8859-1")


if __name__ == "__main__":
    main()
