"""Builds the cartoon player that everybody on the pitch shares: body, gloves, hairstyles, rig
and animations.

One mesh is used for both teams and for the goalkeepers. The colour of a vertex does not hold a
colour but the number of the part it belongs to (red) and how dark the corner is (green).
assets/materials/player.gdshader turns the numbers into the colours of the kit, skin and hair.

The front of the player is -Y. His left side is +X.
"""

import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from lib import *
from player_poses import CLIPS, FPS, REST, Rig
from PIL import Image, ImageDraw, ImageFont

SIZE = 1024
FONT = "/usr/share/fonts/Fira_Sans/FiraSans-ExtraBold.ttf"
BLANK_UV = (0.995, 0.005)  # A place in the texture where nothing is drawn.

# The numbers of the parts. The shader uses the same list. NUMBER is the shirt without its sleeves.
SKIN, SHIRT, SHORTS, SOCKS, BOOTS, SOLE, ARM, HAIR, TRIM, NUMBER, GLOVE, HEAD, BAND = range(13)
PARTS = 16.0

HEAD_CENTER = Vector((0.0, -0.005, 1.69))
HEAD_SIZE = Vector((0.315, 0.300, 0.310))
FACE_ANGLE = math.pi * 0.62  # The texture of the face reaches this far around the head.

# Height, half width and half depth of the shirt.
TORSO_SEGMENTS = 18
TORSO = [(0.755, 0.228, 0.188), (0.84, 0.226, 0.184), (0.96, 0.232, 0.184), (1.12, 0.238, 0.182),
         (1.23, 0.220, 0.170), (1.31, 0.165, 0.135), (1.35, 0.100, 0.095)]


# ---------------------------------------------------------------- texture

def smooth(edge, distance):
    """1 inside a shape and 0 outside, with a soft border."""
    return np.clip(0.5 - distance / edge, 0.0, 1.0)


def draw_face(size, cheering):
    """Eyes, eyebrows and a mouth, bent around the head."""
    ys, xs = np.mgrid[0:size, 0:size] + 0.5
    u, v = xs / size * 2.0 - 1.0, 1.0 - ys / size * 2.0
    angle = np.minimum(np.hypot(u, v), 1.0) * FACE_ANGLE
    turn = np.arctan2(v, u)
    # The point on the head that this pixel belongs to, seen from the front.
    x = np.sin(angle) * np.cos(turn) * HEAD_SIZE.x
    z = np.sin(angle) * np.sin(turn) * HEAD_SIZE.z
    front = angle < math.pi / 2.0
    color = np.zeros((size, size, 3))
    alpha = np.zeros((size, size))
    edge = 0.006

    def paint(mask, rgb, strength=1.0):
        nonlocal color, alpha
        mask = mask * front * strength
        color = color * (1.0 - mask[..., None]) + np.array(srgb(*rgb)) * mask[..., None]
        alpha = alpha * (1.0 - mask) + mask

    def ellipse(cx, cz, rx, rz, tilt=0.0):
        dx, dz = x - cx, z - cz
        dx, dz = dx * math.cos(tilt) + dz * math.sin(tilt), dz * math.cos(tilt) - dx * math.sin(tilt)
        return (np.hypot(dx / rx, dz / rz) - 1.0) * min(rx, rz)

    def bar(cx, cz, half_x, half_z, tilt=0.0):
        dx, dz = x - cx, z - cz
        dx, dz = dx * math.cos(tilt) + dz * math.sin(tilt), dz * math.cos(tilt) - dx * math.sin(tilt)
        return np.hypot(np.maximum(np.abs(dx) - half_x + half_z, 0.0), dz) - half_z

    for side in (-1, 1):
        blush = np.clip(1.0 - np.hypot((x - side * 0.17) / 0.07, (z + 0.075) / 0.05), 0.0, 1.0)
        paint(blush, (0.95, 0.40, 0.35), 0.30)
        paint(smooth(edge, ellipse(side * 0.105, 0.005, 0.040, 0.062)), (0.09, 0.09, 0.11))
        paint(smooth(edge, ellipse(side * 0.105 + 0.012, 0.030, 0.014, 0.017)), (1.0, 1.0, 1.0))
        lift = 0.118 if cheering else 0.100
        tilt = side * (-0.12 if cheering else 0.12)
        paint(smooth(edge, bar(side * 0.108, lift, 0.056, 0.012, tilt)), (0.13, 0.10, 0.09))
    if cheering:
        mouth = np.maximum(ellipse(0.0, -0.105, 0.072, 0.085), z + 0.105)
        paint(smooth(edge, mouth), (0.42, 0.10, 0.10))
        tongue = np.maximum(mouth, ellipse(0.0, -0.185, 0.045, 0.035))
        paint(smooth(edge, tongue), (0.90, 0.38, 0.36))
    else:
        paint(smooth(edge, bar(0.0, -0.140, 0.045, 0.011)), (0.55, 0.22, 0.19))
    return color, alpha


def draw_texture():
    """Two faces at the top and the digits below. The colours are already multiplied by alpha."""
    pixels = np.zeros((SIZE, SIZE, 4))
    for column, cheering in enumerate((False, True)):
        color, alpha = draw_face(SIZE // 2, cheering)
        area = pixels[0:SIZE // 2, column * SIZE // 2:(column + 1) * SIZE // 2]
        area[..., :3] = np.where(color <= 0.0031308, color * 12.92, 1.055 * color ** (1 / 2.4) - 0.055)
        area[..., 3] = alpha
    scale, cell_w, cell_h = 4, 102, 180
    font = ImageFont.truetype(FONT, 168 * scale)
    for digit in range(10):
        cell = Image.new("L", (cell_w * scale, cell_h * scale), 0)
        draw = ImageDraw.Draw(cell)
        box = draw.textbbox((0, 0), str(digit), font=font)
        place = ((cell_w * scale - box[0] - box[2]) / 2, (cell_h * scale - box[1] - box[3]) / 2)
        draw.text(place, str(digit), font=font, fill=255)
        glyph = np.asarray(cell.resize((cell_w, cell_h), Image.LANCZOS), dtype=np.float32) / 255.0
        area = pixels[SIZE // 2 + 20:SIZE // 2 + 20 + cell_h, digit * cell_w:(digit + 1) * cell_w]
        area[..., :3] = glyph[..., None]
        area[..., 3] = glyph
    return pixels


# ---------------------------------------------------------------- mesh

class Mesher:
    """Builds one mesh out of round parts. Every vertex knows its bones, part and place in the
    texture."""

    def __init__(self):
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")
        self.weights = {}
        self.parts = {}
        self.uvs = {}

    def vert(self, point, part, weights, uv=BLANK_UV):
        vert = self.bm.verts.new(point)
        self.parts[vert], self.weights[vert], self.uvs[vert] = part, weights, uv
        return vert

    def face(self, verts):
        face = self.bm.faces.new(verts)
        for loop in face.loops:
            loop[self.uv].uv = self.uvs[loop.vert]
        return face

    def loft(self, rings, part, segments, cap_start=True, cap_end=True):
        """Connects ellipses. A ring is (centre, side vector, front vector, weights[, part])."""
        loops = []
        for ring in rings:
            center, side, front, weights = ring[:4]
            ring_part = ring[4] if len(ring) > 4 else part
            loops.append([self.vert(center + side * math.cos(a) + front * math.sin(a), ring_part, weights)
                          for a in (math.tau * i / segments for i in range(segments))])
        for a, b in zip(loops, loops[1:]):
            if self.parts[a[0]] != self.parts[b[0]]:
                continue  # Two parts of a different colour do not share a ring.
            for i in range(segments):
                j = (i + 1) % segments
                self.face((a[i], a[j], b[j], b[i]))
        for loop, ring, wanted in ((loops[0], rings[0], cap_start), (loops[-1], rings[-1], cap_end)):
            if wanted:
                middle = self.vert(ring[0], self.parts[loop[0]], ring[3])
                for i in range(segments):
                    self.face((loop[i], loop[(i + 1) % segments], middle))
        return loops

    def ellipsoid(self, center, size, part, weights, segments=10, rings=6, rotation=None, floor=None):
        center, size = Vector(center), Vector(size)
        rotation = rotation or Matrix.Identity(3)

        def place(x, y, z):
            point = center + rotation @ Vector((x * size.x, y * size.y, z * size.z))
            if floor is not None:
                point.z = max(point.z, floor)
            return self.vert(point, part, weights)

        top, bottom = place(0, 0, 1), place(0, 0, -1)
        loops = []
        for r in range(1, rings):
            polar = math.pi * r / rings
            loops.append([place(math.sin(polar) * math.cos(a), math.sin(polar) * math.sin(a), math.cos(polar))
                          for a in (math.tau * i / segments for i in range(segments))])
        for i in range(segments):
            j = (i + 1) % segments
            self.face((top, loops[0][i], loops[0][j]))
            self.face((bottom, loops[-1][j], loops[-1][i]))
            for a, b in zip(loops, loops[1:]):
                self.face((a[i], b[i], b[j], a[j]))

    def finish(self, name, mat, armature):
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        self.bm.verts.index_update()
        parts = [0] * len(self.bm.verts)
        weights = [None] * len(self.bm.verts)
        for vert in self.bm.verts:
            parts[vert.index], weights[vert.index] = self.parts[vert], self.weights[vert]
        mesh = bpy.data.meshes.new(name)
        self.bm.to_mesh(mesh)
        self.bm.free()
        for polygon in mesh.polygons:
            polygon.use_smooth = True
        color = mesh.color_attributes.new("Part", "FLOAT_COLOR", "POINT")
        for index, part in enumerate(parts):
            color.data[index].color = (part / PARTS, 1.0, 0.0, 1.0)
        mesh.color_attributes.active_color = color
        mesh.materials.append(mat)
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(obj)
        for index, groups in enumerate(weights):
            for bone, weight in groups.items():
                if weight > 0.0:
                    group = obj.vertex_groups.get(bone) or obj.vertex_groups.new(name=bone)
                    group.add([index], weight, "REPLACE")
        obj.parent = armature
        obj.modifiers.new("Armature", "ARMATURE").object = armature
        return obj


def on_head(azimuth, elevation, scale=1.0):
    """A point on the head. The azimuth is 0 at the front, and the elevation 90 degrees at the top."""
    direction = Vector((math.sin(azimuth) * math.cos(elevation),
                        -math.cos(azimuth) * math.cos(elevation), math.sin(elevation)))
    point = Vector([direction[i] * HEAD_SIZE[i] * scale for i in range(3)])
    # The chin is a little narrower than the forehead.
    if point.z < 0.0:
        point.x *= 1.0 - 0.35 * (point.z / HEAD_SIZE.z) ** 2 * 0.5
    return HEAD_CENTER + point


def build_body(mat, armature):
    m = Mesher()
    x_axis, y_axis = Vector((1, 0, 0)), Vector((0, 1, 0))
    head = {"head": 1.0}

    # Head. The texture is centred on the nose and spread around the head.
    segments, rings = 18, 10
    grid = []
    for r in range(1, rings):
        elevation = math.pi / 2.0 - math.pi * r / rings
        grid.append([on_head(math.tau * i / segments, elevation) for i in range(segments)])

    def face_uv(point):
        local = point - HEAD_CENTER
        d = Vector([local[i] / HEAD_SIZE[i] for i in range(3)]).normalized()
        distance = min(math.acos(max(-1.0, min(1.0, -d.y))) / FACE_ANGLE, 0.99)
        flat = Vector((d.x, d.z))
        flat = flat.normalized() * distance if flat.length > 1e-6 else Vector((0.99 if d.y > 0 else 0, 0))
        return 0.25 + flat.x * 0.25, 0.75 + flat.y * 0.25

    top = m.vert(on_head(0, math.pi / 2), HEAD, head, face_uv(on_head(0, math.pi / 2)))
    bottom = m.vert(on_head(0, -math.pi / 2), HEAD, head, face_uv(on_head(0, -math.pi / 2)))
    loops = [[m.vert(point, HEAD, head, face_uv(point)) for point in ring] for ring in grid]
    for i in range(segments):
        j = (i + 1) % segments
        faces = [m.face((top, loops[0][j], loops[0][i])), m.face((bottom, loops[-1][i], loops[-1][j]))]
        faces += [m.face((a[i], a[j], b[j], b[i])) for a, b in zip(loops, loops[1:])]
        for face in faces:
            # The back of the head has no face, not even a tiny one where the texture comes together.
            if face.calc_center_median().y > HEAD_CENTER.y + 0.06:
                for loop in face.loops:
                    loop[m.uv].uv = BLANK_UV
    for side in (-1, 1):
        m.ellipsoid(HEAD_CENTER + Vector((side * 0.318, 0.01, -0.02)), (0.035, 0.05, 0.065), SKIN, head, 6, 4)
    m.ellipsoid(HEAD_CENTER + Vector((0, -0.302, -0.055)), (0.030, 0.030, 0.027), SKIN, head, 6, 4)

    # Neck, collar and shirt.
    m.loft([(Vector((0, 0.005, z)), x_axis * r, y_axis * r, w) for z, r, w in
            ((1.31, 0.085, {"spine": 1.0}), (1.43, 0.080, head))], SKIN, 8, False, False)
    m.loft([(Vector((0, 0, z)), x_axis * r, y_axis * r * 0.95, {"spine": 1.0}) for z, r in
            ((1.330, 0.108), (1.368, 0.108), (1.365, 0.080))], TRIM, 12, False, False)
    waist = {0.755: 0.35, 0.84: 0.75}
    torso_rings = []
    for z, rx, ry in TORSO:
        share = waist.get(z, 1.0)
        torso_rings.append((Vector((0, 0, z)), x_axis * rx, y_axis * ry,
                            {"spine": share, "hips": 1.0 - share}))
    faces_before = set(m.bm.faces)
    m.loft(torso_rings, NUMBER, TORSO_SEGMENTS, False, True)
    torso_faces = [face for face in m.bm.faces if face not in faces_before]

    # The number is part of the shirt itself. Its place in the texture is 0 to 1 inside the number and
    # goes on outside of it. Seen from the front the text runs toward +X, and from behind toward -X.
    for face in torso_faces:
        front = face.calc_center_median().y < 0.0
        x, z, height = (0.085, 1.13, 0.14) if front else (0.0, 1.05, 0.32)
        for loop in face.loops:
            across = (loop.vert.co.x - x) / (height * 1.25)
            loop[m.uv].uv = (0.5 + (across if front else -across), 0.5 + (loop.vert.co.z - z) / height)

    # Shorts.
    hips = {"hips": 1.0}
    m.loft([(Vector((0, 0, z)), x_axis * rx, y_axis * ry, hips) for z, rx, ry in
            ((0.80, 0.180, 0.145), (0.72, 0.212, 0.172), (0.62, 0.206, 0.160), (0.555, 0.110, 0.090))],
           SHORTS, 14, False, True)

    for side, name in ((1, "L"), (-1, "R")):
        thigh, shin, foot = "upper_leg." + name, "lower_leg." + name, "foot." + name
        m.loft([(Vector((side * x, 0, z)), x_axis * r, y_axis * r * 1.05, {thigh: w, "hips": 1.0 - w})
                for x, z, r, w in ((0.120, 0.72, 0.095, 0.7), (0.136, 0.62, 0.132, 1.0),
                                   (0.152, 0.475, 0.150, 1.0), (0.152, 0.480, 0.090, 1.0))],
               SHORTS, 11, False, False)

        def knee(z):
            share = min(max((z - 0.34) / 0.16, 0.0), 1.0)
            return {thigh: share, shin: 1.0 - share}

        leg = [(0.152, 0.52, 0.079, SKIN), (0.160, 0.43, 0.076, SKIN), (0.162, 0.375, 0.074, SKIN),
               (0.162, 0.388, 0.070, SOCKS), (0.162, 0.390, 0.088, SOCKS), (0.165, 0.29, 0.086, SOCKS),
               (0.169, 0.10, 0.070, SOCKS)]
        m.loft([(Vector((side * x, 0, z)), x_axis * r, y_axis * r, knee(z), part)
                for x, z, r, part in leg], SKIN, 9, False, False)
        toe = Vector((side * 0.172, -0.055, 0.075))
        m.ellipsoid(toe, (0.088, 0.160, 0.078), BOOTS, {foot: 1.0}, 10, 5, floor=0.022)
        m.loft([(Vector((side * 0.172, -0.055, z)), x_axis * rx, y_axis * ry, {foot: 1.0})
                for z, rx, ry in ((0.0, 0.074, 0.142), (0.030, 0.086, 0.158))], SOLE, 10, True, False)

        # Arms: a round sleeve, the arm and a ball for the hand.
        upper, lower, hand = "upper_arm." + name, "lower_arm." + name, "hand." + name
        shoulder, elbow, wrist = (Vector(REST[bone + "." + name]) for bone in ("upper_arm", "lower_arm", "hand"))
        direction = (elbow - shoulder).normalized()
        across = direction.cross(y_axis).normalized()
        depth = across.cross(direction)
        m.loft([(shoulder + direction * s, across * r, depth * r, {upper: w, "spine": 1.0 - w})
                for s, r, w in ((-0.085, 0.062, 0.7), (-0.03, 0.101, 0.9), (0.05, 0.111, 1.0),
                                (0.185, 0.118, 1.0), (0.178, 0.055, 1.0))], SHIRT, 14, True, False)
        length, forearm = (elbow - shoulder).length, (wrist - elbow).length
        down = (wrist - elbow).normalized()

        def arm_ring(s, r):
            """s is the distance from the shoulder along the arm."""
            point = shoulder + direction * s if s <= length else elbow + down * (s - length)
            share = min(max((s - length + 0.05) / 0.10, 0.0), 1.0)
            return point, across * r, depth * r, {upper: 1.0 - share, lower: share}

        m.loft([arm_ring(s, r) for s, r in ((0.13, 0.060), (length - 0.055, 0.057), (length, 0.057),
                                            (length + 0.055, 0.055), (length + forearm - 0.05, 0.052))],
               ARM, 8, False, False)
        m.ellipsoid(wrist, (0.078, 0.078, 0.082), SKIN, {hand: 1.0}, 10, 6)
    return m.finish("Body", mat, armature)


def build_gloves(mat, armature):
    m = Mesher()
    for side, name in ((1, "L"), (-1, "R")):
        wrist, elbow = Vector(REST["hand." + name]), Vector(REST["lower_arm." + name])
        weights = {"hand." + name: 1.0}
        down = (wrist - elbow).normalized()
        m.ellipsoid(wrist + down * 0.015, (0.085, 0.108, 0.118), GLOVE, weights, 10, 6)
        m.ellipsoid(wrist + Vector((-side * 0.02, -0.095, 0.02)), (0.035, 0.045, 0.055), GLOVE, weights, 6, 4)
        across = down.cross(Vector((0, 1, 0))).normalized()
        depth = across.cross(down)
        m.loft([(wrist - down * s, across * r, depth * r, weights) for s, r in ((0.135, 0.074), (0.07, 0.078))],
               TRIM, 10, True, False)
    return m.finish("Gloves", mat, armature)


def hair_cap(m, limits, scale, segments=20, rings=5, thickness=0.05):
    """A shell on the head. limits are its lowest elevations at the front, side and back."""
    head = {"head": 1.0}

    def limit(azimuth):
        front, side, back = (math.radians(value) for value in limits)
        t = (1.0 - math.cos(azimuth)) / 2.0  # 0 at the front, 0.5 at the ear and 1 at the back.
        ear = 4.0 * t * (1.0 - t)
        return front * (1.0 - t) ** 1.0 * (1.0 - ear) + back * t * (1.0 - ear) + side * ear

    loops = []
    for r in range(rings + 1):
        loop = []
        for i in range(segments):
            azimuth = math.tau * i / segments
            low = limit(azimuth)
            elevation = low + (math.pi / 2.0 - low) * max(r - 1, 0) / rings
            loop.append(m.vert(on_head(azimuth, elevation, scale - (thickness if r == 0 else 0.0)), HAIR, head))
        loops.append(loop)
    top = m.vert(on_head(0, math.pi / 2, scale), HAIR, head)
    for a, b in zip(loops, loops[1:]):
        for i in range(segments):
            j = (i + 1) % segments
            m.face((a[i], a[j], b[j], b[i]))
    for i in range(segments):
        m.face((loops[-1][i], loops[-1][(i + 1) % segments], top))


def build_hair(mat, armature):
    """Each hairstyle is an object of its own. The game shows one of them."""
    head = {"head": 1.0}
    styles = []

    m = Mesher()
    hair_cap(m, (38, 8, -22), 1.075)
    styles.append(m.finish("HairShort", mat, armature))

    m = Mesher()
    hair_cap(m, (40, 14, -20), 1.085, 16, 3)
    for azimuth, elevation, size in [(0, 48, .105), (42, 44, .1), (-42, 44, .1), (82, 30, .095), (-82, 30, .095),
                                     (125, 18, .1), (-125, 18, .1), (165, 8, .1), (-165, 8, .1), (180, 42, .12),
                                     (130, 52, .115), (-130, 52, .115), (70, 64, .115), (-70, 64, .115),
                                     (0, 82, .13)]:
        m.ellipsoid(on_head(math.radians(azimuth), math.radians(elevation), 1.06), (size,) * 3, HAIR, head, 8, 4)
    styles.append(m.finish("HairCurly", mat, armature))

    m = Mesher()
    hair_cap(m, (42, 6, -26), 1.06)
    m.ellipsoid(on_head(math.pi, math.radians(66), 1.25), (0.115, 0.115, 0.105), HAIR, head, 10, 6)
    m.ellipsoid(on_head(math.pi, math.radians(66), 1.10), (0.075, 0.075, 0.05), BAND, head, 10, 4)
    styles.append(m.finish("HairBun", mat, armature))

    m = Mesher()
    for angle, size in ((40, .075), (58, .095), (78, .105), (98, .108), (118, .10), (138, .09), (158, .07)):
        elevation = math.radians(min(angle, 180 - angle))
        azimuth = 0.0 if angle <= 90 else math.pi
        m.ellipsoid(on_head(azimuth, elevation, 1.06), (0.058, size, size), HAIR, head, 8, 5)
    styles.append(m.finish("HairMohawk", mat, armature))

    m = Mesher()
    hair_cap(m, (34, -14, -52), 1.085, 20, 6)
    for x, size in ((-0.13, 0.085), (0.02, 0.095), (0.15, 0.08)):
        azimuth = math.atan2(x, 0.27)
        m.ellipsoid(on_head(azimuth, math.radians(44), 1.05), (size, 0.06, 0.055), HAIR, head, 8, 5)
    styles.append(m.finish("HairLong", mat, armature))

    m = Mesher()
    loops = []
    for scale, elevation in ((1.02, 17), (1.105, 18), (1.10, 28), (1.0, 29)):
        loops.append([m.vert(on_head(math.tau * i / 20, math.radians(elevation), scale), BAND, head)
                      for i in range(20)])
    for a, b in zip(loops, loops[1:]):
        for i in range(20):
            m.face((a[i], a[(i + 1) % 20], b[(i + 1) % 20], b[i]))
    styles.append(m.finish("Headband", mat, armature))
    return styles


def build_ring():
    """The dashed ring in the colour of the team that lies on the grass around a player."""
    bm = bmesh.new()
    dashes, inner, outer = 10, 0.60, 0.75
    for dash in range(dashes):
        steps = 3
        previous = None
        for i in range(steps + 1):
            angle = math.tau * (dash + 0.62 * i / steps) / dashes
            direction = Vector((math.cos(angle), math.sin(angle), 0))
            pair = [bm.verts.new(direction * inner), bm.verts.new(direction * outer)]
            if previous:
                bm.faces.new((previous[0], previous[1], pair[1], pair[0]))
            previous = pair
    return mesh_object("TeamRing", bm, [material("TeamRing", (0.9, 0.2, 0.2), 1.0)])


def bake_shade(objects):
    """Writes how closed in every corner is into the green value of the vertices."""
    scene = bpy.context.scene
    use_gpu(scene, 48)
    scene.render.bake.target = "VERTEX_COLORS"
    if scene.world is None:
        scene.world = bpy.data.worlds.new("Bake")
    scene.world.light_settings.distance = 0.35
    for obj in objects:
        mesh = obj.data
        shade = mesh.color_attributes.new("Shade", "FLOAT_COLOR", "POINT")
        mesh.color_attributes.active_color = shade
        hidden = [other for other in objects if other is not obj and other.name != "Body"]
        for other in hidden:
            other.hide_render = True
        bpy.ops.object.select_all(action="DESELECT")
        obj.select_set(True)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.bake(type="AO")
        for other in hidden:
            other.hide_render = False
        values = [data.color[0] for data in mesh.color_attributes["Shade"].data]
        part = mesh.color_attributes["Part"]
        for index, value in enumerate(values):
            part.data[index].color[1] = value
        mesh.color_attributes.remove(mesh.color_attributes["Shade"])
        mesh.color_attributes.active_color = mesh.color_attributes["Part"]


# ---------------------------------------------------------------- preview

def preview_material(image):
    """Shows the colours of the attribute "Look" with the face and the number on top."""
    mat = bpy.data.materials.new("PlayerPreview")
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    look = nodes.new("ShaderNodeVertexColor")
    look.layer_name = "Look"
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    invert = nodes.new("ShaderNodeMath")
    invert.operation = "SUBTRACT"
    invert.inputs[0].default_value = 1.0
    links.new(texture.outputs["Alpha"], invert.inputs[1])
    dim = nodes.new("ShaderNodeVectorMath")
    dim.operation = "SCALE"
    links.new(look.outputs["Color"], dim.inputs[0])
    links.new(invert.outputs[0], dim.inputs["Scale"])
    add = nodes.new("ShaderNodeVectorMath")
    add.operation = "ADD"
    links.new(dim.outputs[0], add.inputs[0])
    links.new(texture.outputs["Color"], add.inputs[1])
    links.new(add.outputs[0], nodes["Principled BSDF"].inputs["Base Color"])
    nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.65
    return mat


def number_material(image, digit):
    """Shows one digit on the number patches, like the shader of the game does."""
    name = "Number %d" % digit
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    pixels = np.empty(SIZE * SIZE * 4, dtype=np.float32)
    image.pixels.foreach_get(pixels)
    top = SIZE - (SIZE // 2 + 20)
    cell = pixels.reshape(SIZE, SIZE, 4)[top - 180:top, digit * 102:(digit + 1) * 102]
    picture = bpy.data.images.new(name, 102, 180, alpha=True)
    picture.pixels.foreach_set(cell.astype(np.float32).ravel())
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = picture
    texture.extension = "CLIP"
    attribute = nodes.new("ShaderNodeAttribute")
    attribute.attribute_name = "Look"
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    links.new(texture.outputs["Alpha"], mix.inputs["Factor"])
    links.new(attribute.outputs["Color"], mix.inputs[6])
    mix.inputs[7].default_value = (0.92, 0.92, 0.94, 1.0)
    links.new(mix.outputs[2], nodes["Principled BSDF"].inputs["Base Color"])
    nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.65
    return mat


def dressed_copy(obj, mat, colors, digit, location, keep_rig):
    copy = obj.copy()
    copy.data = obj.data.copy()
    bpy.context.scene.collection.objects.link(copy)
    mesh = copy.data
    mesh.materials[0] = mat
    look = mesh.color_attributes.new("Look", "FLOAT_COLOR", "POINT")
    parts = [round(data.color[0] * PARTS) for data in mesh.color_attributes["Part"].data]
    for index, part in enumerate(parts):
        look.data[index].color = (*srgb(*colors[part]), 1.0)
    uv = mesh.uv_layers[0]
    for loop in mesh.loops:
        if parts[loop.vertex_index] == NUMBER:
            u, v = uv.data[loop.index].uv
            uv.data[loop.index].uv = ((u - 0.5) * 1.25 / 0.567 + 0.5, v)
    mesh.materials.append(number_material(bpy.data.images["player"], digit))
    for face in mesh.polygons:
        if parts[face.vertices[0]] == NUMBER:
            face.material_index = 1
    if not keep_rig:
        copy.modifiers.clear()
        copy.parent = None
    copy.location = location
    copy.hide_render = False
    return copy


def kit(skin, shirt, shorts, socks, hair, keeper=False):
    white, black = (0.96, 0.96, 0.97), (0.10, 0.10, 0.12)
    trim = black if keeper else white
    return {SKIN: skin, SHIRT: shirt, SHORTS: shorts, SOCKS: socks, BOOTS: black, SOLE: white,
            ARM: shirt if keeper else skin, HAIR: hair, TRIM: trim, NUMBER: shirt, GLOVE: white,
            HEAD: skin, BAND: white}


def show_players(objects, armature, image):
    """A line of five players like in the reference, from the front and from behind."""
    mat = preview_material(image)
    by_name = {obj.name: obj for obj in objects}
    red, blue = (0.90, 0.20, 0.19), (0.17, 0.42, 0.93)
    dark, brown, ginger = (0.13, 0.10, 0.09), (0.33, 0.19, 0.11), (0.72, 0.33, 0.12)
    light, tan, deep = (0.96, 0.78, 0.63), (0.78, 0.52, 0.35), (0.42, 0.25, 0.17)
    white = (0.96, 0.96, 0.97)
    line = [
        (kit(light, red, white, (0.75, 0.12, 0.12), brown), ["HairShort"], 9),
        (kit(deep, red, white, (0.75, 0.12, 0.12), dark), ["HairCurly"], 7),
        (kit(tan, blue, white, (0.10, 0.22, 0.62), ginger), ["HairLong", "Headband"], 6),
        (kit(tan, (0.98, 0.76, 0.16), (0.2, 0.21, 0.24), (0.98, 0.76, 0.16), dark, True), ["HairBun", "Gloves"], 1),
        (kit(light, (0.18, 0.66, 0.40), (0.2, 0.21, 0.24), (0.18, 0.66, 0.40), dark, True), ["HairMohawk", "Gloves"], 1),
    ]
    copies = []
    for obj in objects:
        obj.hide_render = True
    for index, (colors, extras, digit) in enumerate(line):
        for name in ["Body"] + extras:
            copies.append(dressed_copy(by_name[name], mat, colors, digit, ((index - 2) * 1.35, 0, 0), False))
    preview("player_blender", [
        ((0, -9.5, 1.5), (0, 0, 0.95), 50), ((0, 9.5, 1.5), (0, 0, 0.95), 50),
        ((-6.0, -4.0, 5.0), (-0.6, 0, 0.8), 50), ((-1.6, -3.4, 1.9), (-1.35, 0, 1.25), 50)],
        size=(1000, 520), samples=24)
    for copy in copies:
        bpy.data.objects.remove(copy)

    # One picture for every animation, at its most typical moment.
    copies = [dressed_copy(by_name[name], mat, line[1][0] | {SKIN: light, HEAD: light, ARM: light}, 9, (0, 0, 0), True)
              for name in ("Body", "HairCurly")]
    keepers = [dressed_copy(by_name[name], mat, line[3][0], 1, (0, 0, 0), True)
               for name in ("Body", "HairShort", "Gloves")]
    with bpy.data.libraries.load(os.path.join(SOURCE, "ball.blend")) as (source, target):
        target.objects = ["Ball"]
    ball = target.objects[0]
    bpy.context.scene.collection.objects.link(ball)
    scene = bpy.context.scene

    def pose(clip, time, keeper, ball_place):
        def prepare():
            armature.animation_data.action = bpy.data.actions[clip]
            armature.animation_data.action_slot = bpy.data.actions[clip].slots[0]
            scene.frame_set(round(time * FPS))
            for obj in copies:
                obj.hide_render = keeper
            for obj in keepers:
                obj.hide_render = not keeper
            if ball_place == "bone":
                ball.location = armature.pose.bones["ball"].matrix.translation
            else:
                ball.location = ball_place or (0, 0, -5)
        return prepare

    side, corner = ((-3.6, -2.6, 2.3), (0, -0.15, 0.95), 55), ((-2.4, -4.0, 2.4), (0, -0.15, 0.95), 55)
    shots = [
        (*corner, pose("idle-loop", 0.0, False, None)), (*side, pose("run-loop", 0.0, False, None)),
        (*side, pose("run-loop", 0.13, False, None)), (*side, pose("kick", 0.0, False, (0, -0.8, 0.25))),
        (*side, pose("kick", 0.10, False, (0, -0.8, 0.25))), (*side, pose("kick", 0.2, False, (0, -1.6, 0.4))),
        (*side, pose("tackle", 0.2, False, (0, -0.95, 0.25))),
        ((-2.6, -4.6, 2.6), (0, -0.15, 1.3), 50, pose("celebrate-loop", 0.4, False, None)),
        (*corner, pose("ready-loop", 0.1, True, None)), (*side, pose("catch", 0.0833, True, (0, -0.9, 1.1))),
        (*corner, pose("hold-loop", 0.0, True, "bone")), (*side, pose("windup", 0.3, True, "bone")),
        (*side, pose("throw", 0.06, True, "bone")), (*side, pose("throw", 0.12, True, "bone")),
        (*side, pose("throw", 0.25, True, (0, -2.0, 1.4))), (*corner, pose("celebrate-loop", 0.0, False, None))]
    preview("animations_blender", shots, size=(480, 420), columns=4, samples=16)


scene = reset()
scene.render.fps = FPS
texture = save_image("player", draw_texture())
mat = material("Player", (0.9, 0.3, 0.3), 0.65)
rig = Rig()
armature = rig.build()
objects = [build_body(mat, armature), build_gloves(mat, armature), *build_hair(mat, armature)]
counts = {obj.name: triangles([obj]) for obj in objects}
print("TRIANGLES player", counts)
largest = counts["Body"] + max(counts[name] for name in counts if name.startswith("Hair"))
others = max(counts[name] for name in ("HairShort", "HairBun", "HairMohawk", "HairLong"))
print("INFO_most triangles: outfield", largest, "with a headband", counts["Body"] + others + counts["Headband"],
      "keeper", counts["Body"] + others + counts["Gloves"])
bake_shade(objects)
scene.world = None
for name, clip in CLIPS.items():
    rig.bake(name, clip)
armature.animation_data.action = None
rig.rest()
export_glb("player", [armature, *objects], animations=True)
ring = build_ring()
export_glb("team_ring", [ring])
save_blend("player")
if "--no-preview" not in sys.argv:
    bpy.data.objects.remove(ring)
    show_players(objects, armature, texture)
