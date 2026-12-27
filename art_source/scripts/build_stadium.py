"""Builds the stands, one seat, a floodlight and a scoreboard.

The seats and the crowd are drawn by Godot with a MultiMesh. This script writes the place of every
seat to resources/stadium_seats.tres, so the stands and the seats always fit together.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from lib import *

ROWS = 8
ROW_DEPTH = 0.85
ROW_RISE = 0.45
FIRST_FLOOR = 0.75
SEAT_SPACING = 0.9
AISLE = 1.2
END_MARGIN = 0.4
PARAPET_HEIGHT = 1.1
PARAPET = 0.15
BACK_HEIGHT = 2.2
WALL = 0.3
SEAT_INSET = 0.40  # From the front edge of a step to the middle of the seat.

# Every stand: name, middle of its front in Blender coordinates, direction away from the pitch,
# length, sections, and the section that is left open for a scoreboard.
STANDS = [
    ("Far", (0.0, 26.7), (0, 1), 88.0, 6, None),
    ("Near", (0.0, -26.7), (0, -1), 88.0, 6, None),
    ("Right", (45.2, 0.0), (1, 0), 50.0, 4, "far"),
    ("Left", (-45.2, 0.0), (-1, 0), 50.0, 4, "far"),
]


def draw_concrete():
    """Warm, light concrete that repeats without a seam."""
    size = 1024
    rng = np.random.default_rng(5)
    fy = np.fft.fftfreq(size)[:, None] * size
    fx = np.fft.rfftfreq(size)[None, :] * size
    frequency = np.maximum(np.hypot(fy, fx), 1.0)
    result = np.full((size, size), 0.93)
    for low, high, strength in ((2, 12, 0.05), (30, 120, 0.03), (200, 500, 0.03)):
        band = (frequency >= low) & (frequency <= high)
        field = np.fft.irfft2(np.fft.rfft2(rng.standard_normal((size, size))) * band / frequency, (size, size))
        result += field / np.abs(field).max() * strength
    return np.clip(result[..., None] * np.array((0.83, 0.755, 0.635)), 0.0, 1.0)


class Builder:
    """Collects flat faces with a UV map that has the same scale everywhere."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def quad(self, points, material_index, outward):
        points = [Vector(p) for p in points]
        normal = (points[1] - points[0]).cross(points[2] - points[0])
        if normal.dot(Vector(outward)) < 0.0:
            points.reverse()
        face = self.bm.faces.new([self.bm.verts.new(p) for p in points])
        face.material_index = material_index
        axis = max(range(3), key=lambda i: abs(Vector(outward)[i]))
        for loop in face.loops:
            co = loop.vert.co
            pair = [co[i] for i in range(3) if i != axis]
            loop[self.uv].uv = (pair[0] / 6.0, pair[1] / 6.0)

    def box(self, low, high, material_index, skip=()):
        (x0, y0, z0), (x1, y1, z1) = low, high
        x0, x1, y0, y1 = min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1)
        sides = {
            "-x": ([(x0, y0, z0), (x0, y1, z0), (x0, y1, z1), (x0, y0, z1)], (-1, 0, 0)),
            "+x": ([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], (1, 0, 0)),
            "-y": ([(x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1)], (0, -1, 0)),
            "+y": ([(x0, y1, z0), (x1, y1, z0), (x1, y1, z1), (x0, y1, z1)], (0, 1, 0)),
            "+z": ([(x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1)], (0, 0, 1)),
        }
        for name, (points, outward) in sides.items():
            if name not in skip:
                self.quad(points, material_index, outward)


def build_stand(builder, seats, middle, away, length, sections, open_section):
    """s is the distance from the front of the stand, and t goes along it."""
    away = Vector((*away, 0.0))
    along = Vector((1, 0, 0)) if away.x == 0 else Vector((0, 1, 0))
    origin = Vector((*middle, 0.0))
    half = length / 2.0
    depth = ROWS * ROW_DEPTH
    top = FIRST_FLOOR + (ROWS - 1) * ROW_RISE

    def at(s, t, z):
        return origin + away * s + along * t + Vector((0, 0, z))

    def box(s0, s1, t0, t1, z0, z1, material_index, skip=()):
        a, b = at(s0, t0, z0), at(s1, t1, z1)
        builder.box((a.x, a.y, z0), (b.x, b.y, z1), material_index, skip)

    width = (length - END_MARGIN * 2.0 - AISLE * (sections - 1)) / sections
    starts = [-half + END_MARGIN + i * (width + AISLE) for i in range(sections)]
    # The open section of the end stands is the one furthest from the match camera.
    gap = None
    if open_section:
        gap = (starts[-1] - AISLE, half)
    terrace_end = gap[0] if gap else half

    # Steps, from the front to the back.
    for row in range(ROWS):
        s0, s1 = row * ROW_DEPTH, (row + 1) * ROW_DEPTH
        z = FIRST_FLOOR + row * ROW_RISE
        builder.quad([at(s0, -half, z), at(s1, -half, z), at(s1, terrace_end, z),
                      at(s0, terrace_end, z)], 0, (0, 0, 1))
        if row > 0:
            builder.quad([at(s0, -half, z - ROW_RISE), at(s0, terrace_end, z - ROW_RISE),
                          at(s0, terrace_end, z), at(s0, -half, z)], 0, -away)
        for t, outward in ((-half, -along), (terrace_end, along)):
            builder.quad([at(s0, t, 0), at(s1, t, 0), at(s1, t, z), at(s0, t, z)], 0, outward)

    # Smaller steps in the aisles between the sections.
    for i in range(sections - 1):
        t0 = starts[i] + width
        if gap and t0 >= gap[0] - 0.01:
            continue
        for row in range(1, ROWS):
            s, z = row * ROW_DEPTH, FIRST_FLOOR + row * ROW_RISE
            box(s - ROW_DEPTH * 0.45, s, t0 + 0.1, t0 + AISLE - 0.1, z - ROW_RISE, z - ROW_RISE / 2, 0)

    # The low wall in front, and the high wall at the back.
    box(-PARAPET, 0.0, -half, half, 0.0, PARAPET_HEIGHT, 0)
    box(depth, depth + WALL, -half, half, 0.0, top + BACK_HEIGHT, 1)

    turn = {(0, 1): 0.0, (0, -1): math.pi, (1, 0): -math.pi / 2, (-1, 0): math.pi / 2}[
        int(away.x), int(away.y)]
    count = int(width / SEAT_SPACING + 1e-6)
    for i, start in enumerate(starts):
        if gap and start >= gap[0]:
            continue
        first = start + (width - (count - 1) * SEAT_SPACING) / 2.0
        for row in range(ROWS):
            for n in range(count):
                p = at(row * ROW_DEPTH + SEAT_INSET, first + n * SEAT_SPACING,
                       FIRST_FLOOR + row * ROW_RISE)
                seats.append((p.x, p.z, -p.y, turn, 1 if p.x < 0 else 0))


def build_seat():
    """The front points to -Y. Hidden sides are left out."""
    bm = bmesh.new()
    add_box(bm, (0, -0.02, 0.36), (0.56, 0.46, 0.07), skip=("+y", "-z"))
    add_box(bm, (0, 0.21, 0.62), (0.56, 0.07, 0.56), skip=("-z",))
    front = add_box(bm, (0, 0.02, 0.17), (0.16, 0.16, 0.33), skip=("+z", "-z", "+y", "-x", "+x"))
    return mesh_object("Seat", bm, [material("Seat", (0.85, 0.2, 0.2), 0.6)])


def build_floodlight(metal):
    """A pole with eight lamps. The lamps point to -Y and a little down."""
    height = 15.0
    bm = bmesh.new()
    add_tube(bm, (0, 0, 0), (0, 0, height), 0.26, 10, 0, end_radius=0.16)
    add_box(bm, (0, 0, 0.2), (1.0, 1.0, 0.4), 0, skip=("-z",))
    tilt = Matrix.Rotation(math.radians(28.0), 3, "X")
    center = Vector((0, -0.25, height + 0.4))
    add_box(bm, center, (4.4, 0.25, 2.3), 1, rotation=tilt)
    for row in (-0.5, 0.5):
        for column in range(4):
            offset = Vector(((column - 1.5) * 1.02, -0.14, row * 1.0))
            normal = tilt @ Vector((0, -1, 0))
            spot = center + tilt @ offset
            side, up = Vector((1, 0, 0)), tilt @ Vector((0, 0, 1))
            ring = [bm.verts.new(spot + (side * math.cos(a) + up * math.sin(a)) * 0.42)
                    for a in (math.tau * i / 14 for i in range(14))]
            face = bm.faces.new(ring)
            face.material_index = 2
    materials = [metal, material("LampFrame", (0.22, 0.24, 0.27), 0.7),
                 material("Lamp", (1.0, 0.99, 0.93), 0.4, emission=1.5)]
    return mesh_object("Floodlight", bm, materials)


def build_scoreboard(metal):
    """The front points to -Y. The names, the score and the clock are written by the game."""
    width, height, depth, bottom = 8.0, 3.7, 0.4, 1.5
    middle = bottom + height / 2.0
    bm = bmesh.new()
    add_box(bm, (0, 0, middle), (width, depth, height), 0)
    bevel = [e for e in bm.edges]
    bmesh.ops.bevel(bm, geom=bevel, offset=0.09, segments=2, affect="EDGES", profile=0.5)
    top = bottom + height - 0.24
    for side, index in ((-1, 1), (1, 2)):
        x0, x1 = side * 0.09, side * (width / 2.0 - 0.2)
        add_box(bm, ((x0 + x1) / 2, -depth / 2.0 - 0.02, top - 0.47), (abs(x1 - x0), 0.06, 0.94), index)
    for x in (-2.4, 2.4):
        add_tube(bm, (x, 0.05, 0), (x, 0.05, bottom + 0.1), 0.16, 10, 3)
    materials = [material("ScoreboardCase", (0.17, 0.19, 0.22), 0.6),
                 material("ScoreboardRed", (0.92, 0.24, 0.22), 0.6),
                 material("ScoreboardBlue", (0.20, 0.45, 0.95), 0.6), metal]
    return mesh_object("Scoreboard", bm, materials)


def write_seats(seats):
    """A SeatMap resource for Godot, see scripts/art/seat_map.gd."""
    places = ", ".join("%.3f, %.3f, %.3f" % seat[:3] for seat in seats)
    turns = ", ".join("%.4f" % seat[3] for seat in seats)
    red = ", ".join(str(seat[4]) for seat in seats)
    with open(os.path.join(ROOT, "resources", "stadium_seats.tres"), "w") as file:
        file.write('[gd_resource type="Resource" script_class="SeatMap" format=3]\n\n'
                   '[ext_resource type="Script" path="res://scripts/art/seat_map.gd" id="1"]\n\n'
                   '[resource]\nscript = ExtResource("1")\n')
        file.write("places = PackedVector3Array(%s)\nturns = PackedFloat32Array(%s)\n"
                   "is_red = PackedInt32Array(%s)\n" % (places, turns, red))


scene = reset()
builder, seats = Builder(), []
for name, middle, away, length, sections, open_section in STANDS:
    build_stand(builder, seats, middle, away, length, sections, open_section)
mesh = bpy.data.meshes.new("Stands")
builder.bm.to_mesh(mesh)
concrete = save_image("concrete", draw_concrete())
mesh.materials.append(material("Concrete", (0.80, 0.72, 0.60), 0.95, concrete))
mesh.materials.append(material("StandWall", (0.29, 0.32, 0.37), 0.95))
stands = bpy.data.objects.new("Stands", mesh)
scene.collection.objects.link(stands)
metal = material("Metal", (0.62, 0.65, 0.69), 0.5)
seat, lamp, board = build_seat(), build_floodlight(metal), build_scoreboard(metal)
write_seats(seats)
total = triangles([stands]) + triangles([seat]) * len(seats) + triangles([lamp]) * 4 + triangles([board]) * 2
print("TRIANGLES stands", triangles([stands]), "seat", triangles([seat]), "x", len(seats),
      "floodlight", triangles([lamp]), "scoreboard", triangles([board]), "whole stadium", total)
export_glb("stands", [stands])
export_glb("seat", [seat])
export_glb("floodlight", [lamp])
export_glb("scoreboard", [board])
save_blend("stadium")

# Only for the preview: put every seat, light and scoreboard in its place.
blue = material("SeatBlue", (0.16, 0.38, 0.88), 0.6)
blue_mesh = seat.data.copy()
blue_mesh.materials[0] = blue
for red_seats, source in ((1, seat.data), (0, blue_mesh)):
    bm = bmesh.new()
    for x, y, z, turn, red in seats:
        if red == red_seats:
            start = len(bm.verts)
            bm.from_mesh(source)
            bm.verts.ensure_lookup_table()
            place = Matrix.Translation((x, -z, y)) @ Matrix.Rotation(turn, 4, "Z")
            bmesh.ops.transform(bm, matrix=place, verts=bm.verts[start:])
    joined = source.copy()
    bm.to_mesh(joined)
    bm.free()
    scene.collection.objects.link(bpy.data.objects.new("SeatCopies", joined))
seat.location = (0, 0, -50)
for x, y in ((50.5, 31.5), (-50.5, 31.5), (50.5, -31.5)):
    copy = bpy.data.objects.new("LampCopy", lamp.data)
    copy.location = (x, y, 0)
    copy.rotation_euler = (0, 0, math.atan2(-x, y) + math.pi * 0)
    scene.collection.objects.link(copy)
lamp.location = (-50.5, -31.5, 0)
lamp.rotation_euler = (0, 0, math.atan2(50.5, -31.5))
board.location, board.rotation_euler = (48.4, 18.9, 0), (0, 0, math.radians(-40))
preview("stadium_blender", [
    ((-60, -70, 48), (0, 4, 0), 30), ((14, 8, 9), (46, 24, 2), 30),
    ((2, 14, 5), (8, 30, 2.4), 30), ((30, 4, 14), (47, 19, 3), 40)],
    size=(800, 450), samples=8, floor_color=(0.42, 0.68, 0.42))
