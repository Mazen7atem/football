"""Builds the advertising boards around the pitch and a corner flag.

The boards stand exactly at the invisible walls of the game, so the ball visibly bounces off them.
All brands are invented.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from PIL import Image, ImageDraw, ImageFont

HALF_LENGTH, HALF_WIDTH = 42.0, 25.0
SIDE_MARGIN = 0.5  # From the touchline to the side wall. The end walls are at the goal line.
END_GAP = 0.1  # Keeps the end boards behind the painted goal line.
GOAL_HALF = 3.3  # The end boards leave this much room for the goal.
HEIGHT = 0.95
THICKNESS = 0.14
BASE = 0.03
SIZE = 1024
STRIP = SIZE // 6
FONT = "/usr/share/fonts/Fira_Sans/FiraSans-ExtraBold.ttf"

# Name, colour of the board, colour of the text, drawing next to the name.
BRANDS = [
    ("NILE FIZZ", (238, 180, 34), (38, 40, 46), "bubbles"),
    ("TURBO TEA", (32, 146, 92), (244, 248, 244), "cup"),
    ("PIXEL CAT", (98, 58, 178), (246, 244, 252), "cat"),
    ("MEGA BOOT", (232, 104, 34), (255, 248, 240), "boot"),
    ("FALAFEL JET", (244, 244, 240), (206, 44, 44), "jet"),
    ("MOON SOCKS", (28, 48, 74), (118, 208, 244), "moon"),
]


def draw_icon(draw, kind, x, y, s, color, back):
    """Draws a small picture in a square with its top left corner at x, y and with sides of s."""
    def p(*values):
        return [(x + values[i] * s, y + values[i + 1] * s) for i in range(0, len(values), 2)]

    if kind == "bubbles":
        for cx, cy, r in ((0.35, 0.65, 0.27), (0.75, 0.38, 0.18), (0.42, 0.18, 0.11), (0.82, 0.8, 0.1)):
            draw.ellipse(p(cx - r, cy - r, cx + r, cy + r), fill=color)
            draw.ellipse(p(cx - r * 0.5, cy - r * 0.6, cx - r * 0.1, cy - r * 0.2), fill=back)
    elif kind == "cup":
        draw.ellipse(p(0.6, 0.42, 0.98, 0.76), outline=color, width=int(s * 0.09))
        draw.polygon(p(0.05, 0.38, 0.78, 0.38, 0.66, 0.92, 0.17, 0.92), fill=color)
        for cx in (0.25, 0.5):
            draw.line(p(cx, 0.28, cx + 0.07, 0.18, cx, 0.06), fill=color, width=int(s * 0.08))
    elif kind == "cat":
        grid = ["1000001", "1100011", "1111111", "1011101", "1111111", "1110111", "0111110"]
        for row, line in enumerate(grid):
            for column, value in enumerate(line):
                if value == "1":
                    draw.rectangle(p(column / 7, row / 7, (column + 1) / 7, (row + 1) / 7), fill=color)
    elif kind == "boot":
        draw.polygon(p(0.1, 0.1, 0.45, 0.1, 0.5, 0.42, 0.9, 0.55, 0.96, 0.76, 0.1, 0.76), fill=color)
        for cx in (0.16, 0.4, 0.64, 0.84):
            draw.rectangle(p(cx, 0.8, cx + 0.1, 0.94), fill=color)
    elif kind == "jet":
        draw.ellipse(p(0.38, 0.26, 0.92, 0.78), fill=color)
        for cy, start in ((0.32, 0.12), (0.5, 0.0), (0.68, 0.12)):
            draw.line(p(start, cy, 0.36, cy), fill=color, width=int(s * 0.08))
        for cx, cy in ((0.55, 0.45), (0.72, 0.4), (0.65, 0.62)):
            draw.ellipse(p(cx - 0.05, cy - 0.05, cx + 0.05, cy + 0.05), fill=back)
    elif kind == "moon":
        draw.ellipse(p(0.08, 0.08, 0.92, 0.92), fill=color)
        draw.ellipse(p(0.32, 0.0, 1.06, 0.74), fill=back)


def draw_boards():
    """Six strips under each other. They are drawn four times larger and then made smaller."""
    scale = 4
    width, height = SIZE * scale, STRIP * scale
    sheet = Image.new("RGB", (width, SIZE * scale), (60, 64, 70))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.truetype(FONT, int(height * 0.70))
    for index, (name, back, front, icon) in enumerate(BRANDS):
        top = index * height
        draw.rectangle((0, top, width, top + height), fill=back)
        # A thin lighter edge makes every board look like one separate panel.
        edge = tuple(int(c + (255 - c) * 0.35) for c in back) if sum(back) < 700 else (205, 205, 200)
        draw.rectangle((0, top, width, top + height), outline=edge, width=int(height * 0.035))
        box = draw.textbbox((0, 0), name, font=font)
        icon_size, space = height * 0.56, height * 0.22
        total = box[2] - box[0] + space + icon_size
        left = (width - total) / 2
        draw_icon(draw, icon, left, top + (height - icon_size) / 2, icon_size, front, back)
        draw.text((left + icon_size + space - box[0], top + (height - box[3] - box[1]) / 2), name,
                  font=font, fill=front)
    return np.asarray(sheet.resize((SIZE, SIZE), Image.LANCZOS), dtype=np.float32) / 255.0


def build_boards(image):
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    count = 0

    def row(start, end, normal, boards, first):
        """Boards from start to end, as somebody on the pitch reads them from left to right."""
        nonlocal count
        start, end, normal = Vector(start), Vector(end), Vector(normal)
        up, step = Vector((0, 0, 1)), (end - start) / boards
        for i in range(boards):
            gap = step.normalized() * 0.015
            a, b = start + step * i + gap, start + step * (i + 1) - gap
            back = -normal * THICKNESS
            low, high = up * BASE, up * HEIGHT
            brand = (first + i) % len(BRANDS)
            v0, v1 = 1.0 - (brand * STRIP + STRIP) / SIZE, 1.0 - brand * STRIP / SIZE

            def quad(points, material_index, uvs=None):
                face = bm.faces.new([bm.verts.new(point) for point in points])
                face.material_index = material_index
                for loop, uv in zip(face.loops, uvs or [(0, 0)] * 4):
                    loop[uv_layer].uv = uv

            quad([a + low, b + low, b + high, a + high], 0, [(0, v0), (1, v0), (1, v1), (0, v1)])
            quad([a + high, b + high, b + high + back, a + high + back], 1)
            quad([b + low + back, a + low + back, a + high + back, b + high + back], 1)
            quad([a + low + back, a + low, a + high, a + high + back], 1)
            quad([b + low, b + low + back, b + high + back, b + high], 1)
            count += 1

    side, end_x, corner = HALF_WIDTH + SIDE_MARGIN, HALF_LENGTH + END_GAP, HALF_WIDTH + SIDE_MARGIN
    row((-end_x, side, 0), (end_x, side, 0), (0, -1, 0), 15, 2)
    row((end_x, -side, 0), (-end_x, -side, 0), (0, 1, 0), 15, 0)
    row((end_x, corner, 0), (end_x, GOAL_HALF, 0), (-1, 0, 0), 4, 1)
    row((end_x, -GOAL_HALF, 0), (end_x, -corner, 0), (-1, 0, 0), 4, 5)
    row((-end_x, -corner, 0), (-end_x, -GOAL_HALF, 0), (1, 0, 0), 4, 3)
    row((-end_x, GOAL_HALF, 0), (-end_x, corner, 0), (1, 0, 0), 4, 0)
    print("INFO_boards", count)
    # The faces are drawn in the right direction already, so their normals must stay as they are.
    mesh = bpy.data.meshes.new("Boards")
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material("Boards", (1, 1, 1), 0.6, image))
    mesh.materials.append(material("BoardBack", (0.30, 0.33, 0.38), 0.8))
    obj = bpy.data.objects.new("Boards", mesh)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def build_flag():
    """The pole stands on the origin and the cloth points to +X. UV x says how far it can wave."""
    bm = bmesh.new()
    add_tube(bm, (0, 0, 0), (0, 0, 1.5), 0.035, 10)
    knob = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.05)
    bmesh.ops.translate(bm, verts=knob["verts"], vec=(0, 0, 1.52))
    pole = mesh_object("Pole", bm, [material("FlagPole", (0.95, 0.72, 0.15), 0.5)], smooth=True)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")
    steps, width, height, top = 8, 0.62, 0.40, 1.47
    columns = []
    for i in range(steps + 1):
        u = i / steps
        x = 0.03 + u * width
        columns.append([bm.verts.new((x, 0, top - height)), bm.verts.new((x, 0, top))])
    for i in range(steps):
        face = bm.faces.new([columns[i][0], columns[i + 1][0], columns[i + 1][1], columns[i][1]])
        for loop, uv in zip(face.loops, [(i, 0), (i + 1, 0), (i + 1, 1), (i, 1)]):
            loop[uv_layer].uv = (uv[0] / steps, uv[1])
    cloth = mesh_object("Cloth", bm, [material("FlagCloth", (0.93, 0.27, 0.25), 0.8)], smooth=True)
    return pole, cloth


scene = reset()
boards = build_boards(save_image("boards", draw_boards()))
flag = build_flag()
print("TRIANGLES boards", triangles([boards]), "flag", triangles(flag))
export_glb("boards", [boards])
export_glb("corner_flag", flag)
save_blend("boards")
for part in flag:
    part.location = (HALF_LENGTH + 0.05, HALF_WIDTH + 0.05, 0)
preview("boards_blender", [
    ((20, 14, 5), (20, 25.5, 0.6), 34), ((33, 14, 6), (42, 23, 0.4), 40),
    ((30, -36, 9), (34, -25, 0.5), 40), ((41.0, 22.4, 1.6), (42.2, 25.2, 1.0), 30)],
    size=(800, 450), samples=8, floor_color=(0.45, 0.72, 0.45))
