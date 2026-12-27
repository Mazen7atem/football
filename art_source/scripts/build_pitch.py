"""Builds the pitch: striped grass, the darker grass around it and clean white lines.

The size is the same as in scenes/pitch.tscn. If you change it there, change it here too and run
this script again. The small marks (goal areas, spots, arcs) are only something to look at.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from lib import *

LENGTH, WIDTH = 84.0, 50.0
PENALTY_DEPTH, PENALTY_WIDTH = 12.0, 28.0
CIRCLE_RADIUS = 6.0
LINE_WIDTH = 0.12
LINE_HEIGHT = 0.02
GOAL_AREA_DEPTH, GOAL_AREA_WIDTH = 4.0, 13.0
SPOT_DISTANCE = 8.0
SPOT_RADIUS = 0.2
CORNER_RADIUS = 0.9

MARGIN = 2.0  # Striped texture also covers this much grass outside the lines.
STRIPES = 12
OUTSIDE = 200.0  # The grass around the pitch goes this far from the middle.
SIZE = 2048
DETAIL_SIZE = 1024
DETAIL_METRES = 8.0

LIGHT = (0.380, 0.745, 0.357)
DARK = (0.298, 0.627, 0.302)
AROUND = (0.290, 0.590, 0.290)


def noise(size, smallest, largest, seed):
    """Soft random blobs that repeat without a seam. The sizes are fractions of the image."""
    rng = np.random.default_rng(seed)
    fy = np.fft.fftfreq(size[0])[:, None] * size[0]
    fx = np.fft.rfftfreq(size[1])[None, :] * size[1]
    frequency = np.hypot(fy, fx)
    band = (frequency >= 1.0 / largest) & (frequency <= 1.0 / smallest)
    spectrum = np.fft.rfft2(rng.standard_normal(size)) * band / np.maximum(frequency, 1.0)
    field = np.fft.irfft2(spectrum, size)
    return field / (np.abs(field).max() + 1e-9)


def draw_grass():
    total_x, total_y = LENGTH + MARGIN * 2.0, WIDTH + MARGIN * 2.0
    x = (np.arange(SIZE) + 0.5) / SIZE * total_x - total_x / 2.0
    y = (np.arange(SIZE) + 0.5) / SIZE * total_y - total_y / 2.0
    stripe_width = LENGTH / STRIPES
    # 0 in the middle of a dark stripe and 1 in the middle of a light one, with short soft edges.
    wave = np.sin(np.clip(x, -LENGTH / 2 + 0.2, LENGTH / 2 - 0.2) / stripe_width * math.pi)
    light = np.clip(wave / math.sin(math.pi * 0.06 / stripe_width) * 0.5 + 0.5, 0.0, 1.0)
    grass = np.array(DARK) + light[None, :, None] * (np.array(LIGHT) - np.array(DARK))
    # Outside the lines the grass is one even, darker colour.
    outside = np.maximum(np.abs(x)[None, :] - LENGTH / 2.0, np.abs(y)[:, None] - WIDTH / 2.0)
    blend = np.clip((outside - 0.3) / 0.25, 0.0, 1.0)[..., None]
    grass = np.broadcast_to(grass, (SIZE, SIZE, 3)) * (1.0 - blend) + np.array(AROUND) * blend
    patches = noise((SIZE, SIZE), 0.02, 0.25, 1)[..., None]
    return grass * (1.0 + 0.045 * patches * (1.0 - blend * 0.6))


def draw_detail():
    """Small clumps and blades. The game multiplies this with the grass colour."""
    size = (DETAIL_SIZE, DETAIL_SIZE)
    clumps = noise(size, 0.02, 0.12, 2)
    small = noise(size, 0.008, 0.03, 3)
    blades = noise(size, 0.002, 0.006, 4)
    value = 0.90 + 0.085 * clumps + 0.06 * small + 0.05 * blades
    warm = 0.02 * clumps
    return np.clip(np.stack([value + warm, value, value - warm * 1.5], axis=2), 0.0, 1.0)


def add_rect(bm, x0, y0, x1, y1, z, uv_layers=None):
    face = bm.faces.new([bm.verts.new(p) for p in
                         [(x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z)]])
    if uv_layers:
        first, second = uv_layers
        for loop in face.loops:
            px, py = loop.vert.co.x, loop.vert.co.y
            loop[first].uv = (px / (LENGTH + MARGIN * 2) + 0.5, py / (WIDTH + MARGIN * 2) + 0.5)
            loop[second].uv = (px / DETAIL_METRES, py / DETAIL_METRES)
    return face


def build_grass(grass, detail):
    bm = bmesh.new()
    layers = (bm.loops.layers.uv.new("UVMap"), bm.loops.layers.uv.new("Detail"))
    hx, hy = LENGTH / 2.0 + MARGIN, WIDTH / 2.0 + MARGIN
    add_rect(bm, -hx, -hy, hx, hy, 0.0, layers)
    pitch = mesh_object("Grass", bm, [grass_material("Grass", grass, detail)])

    bm = bmesh.new()
    layers = (bm.loops.layers.uv.new("UVMap"), bm.loops.layers.uv.new("Detail"))
    add_rect(bm, -OUTSIDE, hy, OUTSIDE, OUTSIDE, 0.0, layers)
    add_rect(bm, -OUTSIDE, -OUTSIDE, OUTSIDE, -hy, 0.0, layers)
    add_rect(bm, -OUTSIDE, -hy, -hx, hy, 0.0, layers)
    add_rect(bm, hx, -hy, OUTSIDE, hy, 0.0, layers)
    around = mesh_object("GrassAround", bm, [grass_material("GrassAround", None, detail)])
    return pitch, around


def grass_material(name, image, detail):
    """The preview multiplies the detail like Godot does. Godot has its own copy of this."""
    mat = material(name, AROUND, 1.0)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    mix = nodes.new("ShaderNodeMix")
    mix.data_type, mix.blend_type = "RGBA", "MULTIPLY"
    mix.inputs[0].default_value = 1.0
    mix.inputs[6].default_value = (*srgb(*AROUND), 1.0)
    if image:
        node = nodes.new("ShaderNodeTexImage")
        node.image = image
        links.new(node.outputs["Color"], mix.inputs[6])
    second = nodes.new("ShaderNodeUVMap")
    second.uv_map = "Detail"
    node = nodes.new("ShaderNodeTexImage")
    node.image = detail
    links.new(second.outputs["UV"], node.inputs["Vector"])
    links.new(node.outputs["Color"], mix.inputs[7])
    links.new(mix.outputs[2], nodes["Principled BSDF"].inputs["Base Color"])
    return mat


def build_lines():
    bm = bmesh.new()
    z, half = LINE_HEIGHT, LINE_WIDTH / 2.0

    def line(x0, y0, x1, y1):
        add_rect(bm, min(x0, x1) - half, min(y0, y1) - half, max(x0, x1) + half,
                 max(y0, y1) + half, z)

    def arc(cx, cy, radius, start, end, steps):
        previous = None
        for i in range(steps + 1):
            angle = start + (end - start) * i / steps
            direction = Vector((math.cos(angle), math.sin(angle), 0.0))
            middle = Vector((cx, cy, z))
            pair = [bm.verts.new(middle + direction * (radius - half)),
                    bm.verts.new(middle + direction * (radius + half))]
            if previous:
                bm.faces.new([previous[0], previous[1], pair[1], pair[0]])
            previous = pair

    def spot(cx, cy):
        bm.faces.new([bm.verts.new((cx + math.cos(math.tau * i / 20) * SPOT_RADIUS,
                                    cy + math.sin(math.tau * i / 20) * SPOT_RADIUS, z))
                      for i in range(20)])

    hx, hy = LENGTH / 2.0, WIDTH / 2.0
    line(-hx, -hy, hx, -hy)
    line(-hx, hy, hx, hy)
    line(0, -hy, 0, hy)
    arc(0, 0, CIRCLE_RADIUS, 0.0, math.tau, 96)
    spot(0, 0)
    for side in (-1, 1):
        line(side * hx, -hy, side * hx, hy)
        for depth, width in ((PENALTY_DEPTH, PENALTY_WIDTH), (GOAL_AREA_DEPTH, GOAL_AREA_WIDTH)):
            front = side * (hx - depth)
            line(front, -width / 2, front, width / 2)
            line(front, -width / 2, side * hx, -width / 2)
            line(front, width / 2, side * hx, width / 2)
        spot_x = side * (hx - SPOT_DISTANCE)
        spot(spot_x, 0)
        # The part of the circle around the penalty spot that is outside the penalty area.
        reach = math.acos((PENALTY_DEPTH - SPOT_DISTANCE) / CIRCLE_RADIUS)
        middle = math.pi if side == 1 else 0.0
        arc(spot_x, 0, CIRCLE_RADIUS, middle - reach, middle + reach, 32)
        for end in (-1, 1):
            start = {(-1, -1): 0.0, (1, -1): 0.5, (1, 1): 1.0, (-1, 1): 1.5}[side, end] * math.pi
            arc(side * hx, end * hy, CORNER_RADIUS, start, start + math.pi / 2.0, 10)
    obj = mesh_object("Lines", bm, [material("PitchLine", (0.97, 0.97, 0.97), 1.0)])
    # Every line must face up, also the ones that were drawn the other way round.
    for polygon in obj.data.polygons:
        if polygon.normal.z < 0.0:
            polygon.flip()
    return obj


scene = reset()
objects = [*build_grass(save_image("grass", draw_grass()), save_image("grass_detail", draw_detail())),
           build_lines()]
print("TRIANGLES pitch", triangles(objects))
export_glb("pitch", objects)
save_blend("pitch")
preview("pitch_blender", [
    ((0, -23.5, 28), (0, 0, 0), 38), ((25, -23.5, 28), (25, 0, 0), 38),
    ((0, -1, 130), (0, 0, 0), 48), ((37, -30, 3), (40, -22, 0), 30)],
    size=(800, 450), samples=8, floor=False)
