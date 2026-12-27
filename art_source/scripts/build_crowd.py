"""Builds one spectator. Godot draws the whole crowd with it and moves the people in a shader.

The texture coordinates hold no picture. U is the number of the part (see PARTS) and V is 1 on the
arms, so the shader can colour the parts and lift the arms.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from lib import *

SHIRT, HEAD, HAND = range(3)
PARTS = 4.0
SEAT_TOP = 0.36       # The person sits on the seat. The origin is on the floor below it.
SHOULDER = Vector((0.185, 0.0, 0.80))  # The shader turns the arms around this point.
HEAD_CENTER = Vector((0.0, -0.01, 1.08))


def build_spectator():
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    data = {}

    def vert(point, part, arm=0.0):
        v = bm.verts.new(point)
        # The exporter turns V around, so 1 - V arrives in Godot as V.
        data[v] = ((part + 0.5) / PARTS, 1.0 - arm)
        return v

    def round_shape(rings, segments, part, bottom, top):
        """rings are (centre, half width, half depth) from the bottom to the top."""
        loops = [[vert(center + Vector((rx * math.sin(math.tau * i / segments),
                                        -ry * math.cos(math.tau * i / segments), 0)), part)
                  for i in range(segments)] for center, rx, ry in rings]
        for i in range(segments):
            j = (i + 1) % segments
            for a, b in zip(loops, loops[1:]):
                bm.faces.new((a[i], a[j], b[j], b[i]))
        for loop, tip in ((loops[0], bottom), (loops[-1], top)):
            if tip is not None:
                middle = vert(tip, part)
                for i in range(segments):
                    bm.faces.new((loop[i], loop[(i + 1) % segments], middle))

    # The seat hides the underside, so the body is open there.
    round_shape([(Vector((0, -0.02, SEAT_TOP)), 0.17, 0.17), (Vector((0, 0, 0.58)), 0.205, 0.155),
                 (Vector((0, 0.01, 0.80)), 0.17, 0.12)], 7, SHIRT, None, Vector((0, 0.01, 0.92)))
    size = Vector((0.165, 0.16, 0.18))
    rings = []
    for elevation in (-42, 5, 48):
        angle = math.radians(elevation)
        rings.append((HEAD_CENTER + Vector((0, 0, math.sin(angle) * size.z)),
                      math.cos(angle) * size.x, math.cos(angle) * size.y))
    round_shape(rings, 8, HEAD, HEAD_CENTER - Vector((0, 0, size.z)), HEAD_CENTER + Vector((0, 0, size.z)))

    # The arms lie on the lap. They hang down from the shoulder and point forward a little.
    for side in (-1, 1):
        start = Vector((SHOULDER.x * side, SHOULDER.y, SHOULDER.z))
        end = start + Vector((-0.02 * side, -0.20, -0.30))
        wrist = start.lerp(end, 0.78)
        axis = (end - start).normalized()
        across = Vector((1, 0, 0))
        up = across.cross(axis).normalized()
        loops = []
        for point, radius in ((start, 0.062), (wrist, 0.05)):
            loops.append([point + across * radius * math.cos(math.tau * i / 4) + up * radius * math.sin(math.tau * i / 4)
                          for i in range(4)])
        sleeve = [[vert(p, SHIRT, 1.0) for p in loop] for loop in loops]
        hand = [vert(p, HAND, 1.0) for p in loops[1]]
        tip = vert(end, HAND, 1.0)
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((sleeve[0][i], sleeve[0][j], sleeve[1][j], sleeve[1][i]))
            bm.faces.new((hand[i], hand[j], tip))
    for face in bm.faces:
        for loop in face.loops:
            loop[uv].uv = data[loop.vert]
    return mesh_object("Spectator", bm, [material("Crowd", (0.9, 0.2, 0.2), 0.8)], smooth=True)


def show_crowd(spectator):
    """A few people on their seats, coloured like the shader does it."""
    mat = bpy.data.materials.new("Look")
    mat.use_nodes = True
    attribute = mat.node_tree.nodes.new("ShaderNodeAttribute")
    attribute.attribute_name = "Look"
    mat.node_tree.links.new(attribute.outputs["Color"], mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
    with bpy.data.libraries.load(os.path.join(SOURCE, "stadium.blend")) as (source, target):
        target.objects = ["Seat"]
    seat = target.objects[0]
    seat_mat = material("SeatLook", (0.86, 0.19, 0.18), 0.6)
    shirts = [(0.86, 0.19, 0.18), (0.86, 0.19, 0.18), (0.98, 0.55, 0.13), (0.86, 0.19, 0.18), (0.45, 0.25, 0.75)]
    skins = [(0.96, 0.78, 0.63), (0.42, 0.25, 0.17), (0.78, 0.52, 0.35), (0.96, 0.78, 0.63), (0.6, 0.38, 0.25)]
    copies = []
    for index in range(10):
        row, column = divmod(index, 5)
        offset = Vector(((column - 2) * 0.9, row * 0.85, row * 0.45))
        chair = seat.copy()
        chair.data = seat.data.copy()
        chair.data.materials.clear()
        chair.data.materials.append(seat_mat)
        person = spectator.copy()
        person.data = spectator.data.copy()
        person.data.materials[0] = mat
        for obj in (chair, person):
            bpy.context.scene.collection.objects.link(obj)
            obj.location = offset
            copies.append(obj)
        mesh = person.data
        look = mesh.color_attributes.new("Look", "FLOAT_COLOR", "CORNER")
        lifted, corners = set(), {}
        for face in mesh.polygons:
            for index_in_mesh in face.loop_indices:
                corners[index_in_mesh] = face.center - HEAD_CENTER
        for loop in mesh.loops:
            u, v = mesh.uv_layers[0].data[loop.index].uv
            part = int(u * PARTS)
            point = corners[loop.index]
            hair = part == HEAD and point.z + point.y * 0.9 > 0.045
            color = (0.15, 0.1, 0.08) if hair else shirts[(index * 3) % 5] if part == SHIRT else skins[(index * 2) % 5]
            look.data[loop.index].color = (*srgb(*color), 1.0)
            if v < 0.5 and index in (1, 4, 7):
                lifted.add(loop.vertex_index)
        for i in lifted:
            co = mesh.vertices[i].co
            pivot = Vector((math.copysign(SHOULDER.x, co.x), SHOULDER.y, SHOULDER.z))
            arm = Matrix.Rotation(math.radians(-135), 3, "X") @ (co - pivot)
            arm.x += math.copysign(max(arm.z, 0.0) * 0.55, co.x)
            mesh.vertices[i].co = pivot + arm
    spectator.hide_render = True
    preview("crowd_blender", [((0.6, -4.2, 2.2), (0, 0.3, 0.95), 42), ((-3.0, -2.6, 1.4), (-0.4, 0.3, 0.9), 42)],
            size=(1000, 640))
    for obj in copies:
        bpy.data.objects.remove(obj)


reset()
spectator = build_spectator()
print("TRIANGLES spectator", triangles([spectator]))
export_glb("spectator", [spectator])
save_blend("crowd")
if "--no-preview" not in sys.argv:
    show_crowd(spectator)
