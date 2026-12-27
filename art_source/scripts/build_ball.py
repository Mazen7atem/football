"""Builds the football: a white ball with black pentagons and thin grey seams."""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from lib import *

RADIUS = 0.25  # The same as the collision shape of the ball in Godot.
STEPS = 7  # Squares along each side of a cube face.
SIZE = 1024
COLUMNS, ROWS = 3, 2

# Each cube face: its middle, its direction to the right and its direction up.
FACES = [
    ((1, 0, 0), (0, 1, 0), (0, 0, 1)), ((-1, 0, 0), (0, -1, 0), (0, 0, 1)),
    ((0, 1, 0), (-1, 0, 0), (0, 0, 1)), ((0, -1, 0), (1, 0, 0), (0, 0, 1)),
    ((0, 0, 1), (1, 0, 0), (0, 1, 0)), ((0, 0, -1), (1, 0, 0), (0, -1, 0)),
]


def panel_centres():
    """The middles of the 12 pentagons and 20 hexagons of a classic football."""
    golden = (1.0 + math.sqrt(5.0)) / 2.0
    pentagons = []
    for a in (-1, 1):
        for b in (-golden, golden):
            pentagons += [(0, a, b), (a, b, 0), (b, 0, a)]
    pentagons = np.array(pentagons, dtype=float)
    pentagons /= np.linalg.norm(pentagons, axis=1)[:, None]
    hexagons = []
    for i in range(12):
        for j in range(i + 1, 12):
            for k in range(j + 1, 12):
                a, b, c = pentagons[i], pentagons[j], pentagons[k]
                if min(a @ b, b @ c, a @ c) > 0.4:
                    hexagons.append((a + b + c) / np.linalg.norm(a + b + c))
    return pentagons, np.array(hexagons)


def draw_texture():
    pentagons, hexagons = panel_centres()
    assert len(hexagons) == 20
    # A little rotation, so that no pentagon sits exactly on the top of the ball.
    turn = np.array(Matrix.Rotation(0.4, 3, "X") @ Matrix.Rotation(0.3, 3, "Y"))
    pentagons, hexagons = pentagons @ turn.T, hexagons @ turn.T
    pixels = np.ones((SIZE, SIZE, 3))
    cell_w, cell_h = SIZE / COLUMNS, SIZE / ROWS
    ys, xs = np.mgrid[0:SIZE, 0:SIZE] + 0.5
    column = np.minimum(xs // cell_w, COLUMNS - 1).astype(int)
    row = np.minimum(ys // cell_h, ROWS - 1).astype(int)
    face = row * COLUMNS + column
    # Every face uses the middle 96% of its cell, and the rest repeats the border.
    u = ((xs - column * cell_w) / cell_w - 0.5) / 0.48
    v = -((ys - row * cell_h) / cell_h - 0.5) / 0.48
    table = np.array(FACES, dtype=float)
    warp = np.tan(np.array([u, v]) * math.pi / 4.0)
    points = table[face, 0] + warp[0][..., None] * table[face, 1] + warp[1][..., None] * table[face, 2]
    points /= np.linalg.norm(points, axis=2)[..., None]
    # A face plane of the solid lies closer to the middle for a hexagon than for a pentagon.
    height_ratio = 0.9393 / 0.9149
    pent = (points @ pentagons.T).max(axis=2)
    both = np.sort(np.concatenate(
        [points @ pentagons.T / height_ratio, points @ hexagons.T], axis=2), axis=2)
    is_pentagon = pent / height_ratio >= both[..., -1] - 1e-9
    gap = both[..., -1] - both[..., -2]
    seam = np.clip((gap - 0.010) / 0.012, 0.0, 1.0)[..., None]
    color = np.where(is_pentagon[..., None], (0.13, 0.14, 0.16), (0.97, 0.97, 0.98))
    # The panels get a little darker toward their seams, so the ball looks soft and padded.
    soft = np.clip(gap / 0.10, 0.0, 1.0)[..., None]
    color = color * (0.90 + 0.10 * soft)
    return color * seam + np.array((0.52, 0.54, 0.58)) * (1.0 - seam)


def build(image):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    for index, (middle, right, up) in enumerate(FACES):
        middle, right, up = Vector(middle), Vector(right), Vector(up)
        column, row = index % COLUMNS, index // COLUMNS
        grid, uvs = {}, {}
        for i in range(STEPS + 1):
            for j in range(STEPS + 1):
                a, b = i / STEPS * 2.0 - 1.0, j / STEPS * 2.0 - 1.0
                point = middle + right * math.tan(a * math.pi / 4) + up * math.tan(b * math.pi / 4)
                grid[i, j] = bm.verts.new(point.normalized() * RADIUS)
                uvs[i, j] = ((column + 0.5 + a * 0.48) / COLUMNS, 1.0 - (row + 0.5 - b * 0.48) / ROWS)
        for i in range(STEPS):
            for j in range(STEPS):
                keys = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                quad = bm.faces.new([grid[key] for key in keys])
                for loop, key in zip(quad.loops, keys):
                    loop[uv_layer].uv = uvs[key]
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    return mesh_object("Ball", bm, [material("Ball", (1, 1, 1), 0.45, image)], smooth=True)


scene = reset()
ball = build(save_image("ball", draw_texture()))
print("TRIANGLES ball", triangles([ball]))
export_glb("ball", [ball])
save_blend("ball")
preview("ball_blender", [
    ((0, -1.6, 0.35), (0, 0, 0), 60), ((1.2, 1.0, 0.6), (0, 0, 0), 60),
    ((0, -0.2, 1.65), (0, 0, 0), 60), ((-1.4, -0.6, -0.1), (0, 0, 0), 60)], floor_z=-RADIUS)
