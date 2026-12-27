"""Builds a goal: white posts and crossbar, a grey frame behind them and a net.

The goal mouth faces -X and the net is on the +X side, like in scenes/goal.tscn. The posts, the
crossbar and the net are exactly where the game has its collision shapes. The back of the net leans
only a little, because the ball stops at an upright wall 2 metres behind the line.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from lib import *

HALF_WIDTH = 3.0  # Inside of the posts.
HEIGHT = 2.5  # Under the crossbar.
DEPTH = 2.0
ROOF_DEPTH = 1.8
POST_RADIUS = 0.08
BAR_RADIUS = 0.035
POST_Y = HALF_WIDTH + POST_RADIUS
BAR_Z = HEIGHT + POST_RADIUS
NET_CELLS = 5  # Net squares along each side of the texture, which covers one metre.
SIZE = 1024


def draw_net():
    ys, xs = np.mgrid[0:SIZE, 0:SIZE] + 0.5
    cell = SIZE / NET_CELLS
    # Distance to the closest cord in both directions, in cells.
    dx = np.abs((xs / cell + 0.5) % 1.0 - 0.5)
    dy = np.abs((ys / cell + 0.5) % 1.0 - 0.5)
    cord = np.minimum(dx, dy)
    alpha = 1.0 - np.clip((cord - 0.055) / 0.02, 0.0, 1.0)
    # Small knots where the cords cross.
    knot = 1.0 - np.clip((np.hypot(dx, dy) - 0.10) / 0.02, 0.0, 1.0)
    pixels = np.ones((SIZE, SIZE, 4))
    pixels[..., 3] = np.maximum(alpha, knot)
    return pixels


def build_frame():
    bm = bmesh.new()
    for side in (-1, 1):
        y = side * POST_Y
        add_tube(bm, (0, y, 0), (0, y, BAR_Z), POST_RADIUS, 16)
        joint = bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=8, radius=POST_RADIUS)
        bmesh.ops.translate(bm, verts=joint["verts"], vec=(0, y, BAR_Z))
        # The thin frame that holds the net: roof, back and ground on each side.
        add_tube(bm, (0, y, BAR_Z), (ROOF_DEPTH, y, BAR_Z), BAR_RADIUS, 8, 1)
        add_tube(bm, (ROOF_DEPTH, y, BAR_Z), (DEPTH, y, BAR_RADIUS), BAR_RADIUS, 8, 1)
        add_tube(bm, (0, y, BAR_RADIUS), (DEPTH, y, BAR_RADIUS), BAR_RADIUS, 8, 1)
        for x, z in ((ROOF_DEPTH, BAR_Z), (DEPTH, BAR_RADIUS)):
            joint = bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=6, radius=BAR_RADIUS)
            bmesh.ops.translate(bm, verts=joint["verts"], vec=(x, y, z))
            for vert in joint["verts"]:
                for face in vert.link_faces:
                    face.material_index = 1
    add_tube(bm, (0, -POST_Y, BAR_Z), (0, POST_Y, BAR_Z), POST_RADIUS, 16)
    add_tube(bm, (ROOF_DEPTH, -POST_Y, BAR_Z), (ROOF_DEPTH, POST_Y, BAR_Z), BAR_RADIUS, 8, 1)
    add_tube(bm, (DEPTH, -POST_Y, BAR_RADIUS), (DEPTH, POST_Y, BAR_RADIUS), BAR_RADIUS, 8, 1)
    for face in bm.faces:
        face.smooth = True
    materials = [
        material("GoalFrame", (0.97, 0.97, 0.98), 0.35),
        material("GoalBar", (0.80, 0.82, 0.85), 0.5),
    ]
    obj = mesh_object("Frame", bm, materials, smooth=True)
    return obj


def build_net(image):
    """Flat panels. One metre of net is one repeat of the texture."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.new("UVMap")

    def panel(points, uvs):
        face = bm.faces.new([bm.verts.new(point) for point in points])
        for loop, uv in zip(face.loops, uvs):
            loop[uv_layer].uv = uv

    y, z = POST_Y, BAR_Z
    slope = math.hypot(DEPTH - ROOF_DEPTH, z)
    panel([(DEPTH, -y, 0), (DEPTH, y, 0), (ROOF_DEPTH, y, z), (ROOF_DEPTH, -y, z)],
          [(-y, 0), (y, 0), (y, slope), (-y, slope)])
    panel([(0, -y, z), (ROOF_DEPTH, -y, z), (ROOF_DEPTH, y, z), (0, y, z)],
          [(-y, 0), (-y, ROOF_DEPTH), (y, ROOF_DEPTH), (y, 0)])
    for side in (-y, y):
        panel([(0, side, 0), (DEPTH, side, 0), (ROOF_DEPTH, side, z), (0, side, z)],
              [(0, 0), (DEPTH, 0), (ROOF_DEPTH, z), (0, z)])
    mat = material("GoalNet", (1, 1, 1), 1.0, image, alpha=True)
    return mesh_object("Net", bm, [mat])


scene = reset()
frame = build_frame()
net = build_net(save_image("goal_net", draw_net()))
print("TRIANGLES goal", triangles([frame, net]))
export_glb("goal", [frame, net])
save_blend("goal")
preview("goal_blender", [
    ((-9.5, -3.2, 3.2), (0.8, 0, 1.0), 45), ((-6.0, -9.0, 6.0), (0.8, 0, 1.0), 45),
    ((8.0, -6.5, 4.0), (0.8, 0, 1.0), 45), ((-0.6, -4.6, 3.4), (0.4, -2.6, 2.0), 45)],
    floor_color=(0.75, 0.88, 0.76))
