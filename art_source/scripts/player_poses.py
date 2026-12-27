"""The skeleton of the player and all his animations.

A pose is written with a few easy numbers: where the hips and feet are, how the body leans and
where the arms go. Rig turns it into the rotation of every bone, one time for every frame.

    hips        how far the hips are from where they are when he stands, in metres
    hips_turn   (lean forward, turn left, tilt), in degrees. Also spine_turn and head_turn.
    foot_L      place of the ankle, and foot_L_turn is (toes down, toes outward) in degrees
    arm_L       (swing forward, away from the body, elbow bend, inward), in degrees and 0 to 1
    hand_L      instead of arm_L: the place of the hand, and elbow_L the way the elbow points
    ball        place of the ball in the goalkeeper's hands
"""

import math

import bpy
from mathutils import Matrix, Vector

FPS = 60

BONES = [
    ("root", (0, 0, 0), (0, 0.2, 0), None),
    ("hips", (0, 0, 0.74), (0, 0, 0.86), "root"),
    ("spine", (0, 0, 0.86), (0, 0, 1.34), "hips"),
    ("head", (0, 0, 1.36), (0, 0, 2.0), "spine"),
    ("ball", (0, -0.68, 1.1), (0, -0.68, 1.3), "root"),
]
for _side, _name in ((1, "L"), (-1, "R")):
    BONES += [
        ("upper_arm." + _name, (_side * 0.25, 0, 1.25), (_side * 0.32, 0.01, 0.98), "spine"),
        ("lower_arm." + _name, (_side * 0.32, 0.01, 0.98), (_side * 0.375, -0.02, 0.71), "upper_arm." + _name),
        ("hand." + _name, (_side * 0.375, -0.02, 0.71), (_side * 0.39, -0.03, 0.62), "lower_arm." + _name),
        ("upper_leg." + _name, (_side * 0.15, 0, 0.72), (_side * 0.162, 0, 0.42), "hips"),
        ("lower_leg." + _name, (_side * 0.162, 0, 0.42), (_side * 0.17, 0, 0.12), "upper_leg." + _name),
        ("foot." + _name, (_side * 0.17, 0, 0.12), (_side * 0.172, -0.16, 0.04), "lower_leg." + _name),
    ]
REST = {name: head for name, head, tail, parent in BONES}
PARENT = {name: parent for name, head, tail, parent in BONES}

STAND = {
    "hips": (0, 0, -0.015), "hips_turn": (0, 0, 0), "spine_turn": (2, 0, 0), "head_turn": (0, 0, 0),
    "foot_L": (0.165, 0.01, 0.12), "foot_R": (-0.165, 0.01, 0.12),
    "foot_L_turn": (0, 12), "foot_R_turn": (0, 12),
    "arm_L": (4, 14, 16, 0.2), "arm_R": (4, 14, 16, 0.2),
}


def turn(degrees):
    lean, yaw, tilt = (math.radians(value) for value in degrees)
    return Matrix.Rotation(yaw, 3, "Z") @ Matrix.Rotation(tilt, 3, "Y") @ Matrix.Rotation(lean, 3, "X")


def frame(direction, front):
    """A rotation matrix with one axis along the bone and one toward the front of the limb."""
    y = direction.normalized()
    z = (front - y * front.dot(y)).normalized()
    return Matrix((y.cross(z), y, z)).transposed()


class Rig:
    def build(self):
        data = bpy.data.armatures.new("PlayerRig")
        self.armature = bpy.data.objects.new("PlayerRig", data)
        bpy.context.scene.collection.objects.link(self.armature)
        bpy.context.view_layer.objects.active = self.armature
        bpy.ops.object.mode_set(mode="EDIT")
        for name, head, tail, parent in BONES:
            bone = data.edit_bones.new(name)
            bone.head, bone.tail = head, tail
            if parent:
                bone.parent = data.edit_bones[parent]
            bone.use_deform = name not in ("root", "ball")
        bpy.ops.object.mode_set(mode="OBJECT")
        self.rest_matrix = {bone.name: bone.matrix_local.copy() for bone in data.bones}
        for bone in self.armature.pose.bones:
            bone.rotation_mode = "QUATERNION"
        self.armature.animation_data_create()
        return self.armature

    def rest(self):
        for bone in self.armature.pose.bones:
            bone.matrix_basis.identity()

    def solve(self, pose):
        """Returns the place and the rotation, compared to the rest pose, of every bone."""
        rest = {name: Vector(place) for name, place in REST.items()}
        place, spin = {"root": Vector()}, {"root": Matrix.Identity(3)}
        place["hips"] = rest["hips"] + Vector(pose["hips"])
        spin["hips"] = turn(pose["hips_turn"])

        def follow(name):
            parent = PARENT[name]
            return place[parent] + spin[parent] @ (rest[name] - rest[parent])

        place["spine"] = follow("spine")
        spin["spine"] = spin["hips"] @ turn(pose["spine_turn"])
        place["head"] = follow("head")
        spin["head"] = spin["spine"] @ turn(pose["head_turn"])
        place["ball"], spin["ball"] = Vector(pose.get("ball", REST["ball"])), Matrix.Identity(3)

        for side, name in ((1, "L"), (-1, "R")):
            upper, lower, hand = "upper_arm." + name, "lower_arm." + name, "hand." + name
            place[upper] = follow(upper)
            shoulder = place[upper]
            a = (rest[lower] - rest[upper]).length
            b = (rest[hand] - rest[lower]).length
            if "hand_" + name in pose:
                elbow, front, target = self.bend(
                    shoulder, Vector(pose["hand_" + name]), a, b, Vector(pose["elbow_" + name]))
                front = -front  # The elbow points away from the front of the arm.
            else:
                swing, out, bend, inward = pose["arm_" + name]
                swing, out, bend = math.radians(swing), math.radians(out), math.radians(bend)
                along = Vector((side * math.sin(out), -math.sin(swing) * math.cos(out),
                                -math.cos(swing) * math.cos(out)))
                front = Vector((-side * inward, -math.cos(swing), math.sin(swing)))
                front = (front - along * front.dot(along)).normalized()
                below = along * math.cos(bend) + front * math.sin(bend)
                along, front, below = (spin["spine"] @ v for v in (along, front, below))
                elbow = shoulder + along * a
                target = elbow + below * b
            self.limb(place, spin, rest, (upper, lower, hand), (shoulder, elbow, target), front,
                      Vector((0, -1, 0)))
            spin[hand] = spin[lower]

            thigh, shin, foot = "upper_leg." + name, "lower_leg." + name, "foot." + name
            place[thigh] = follow(thigh)
            a = (rest[shin] - rest[thigh]).length
            b = (rest[foot] - rest[shin]).length
            pole = Vector(pose.get("knee_" + name, (side * 0.25, -1, 0.1)))
            knee, front, target = self.bend(place[thigh], Vector(pose["foot_" + name]), a, b, pole)
            self.limb(place, spin, rest, (thigh, shin, foot), (place[thigh], knee, target), front,
                      Vector((0, -1, 0)))
            down, outward = (math.radians(value) for value in pose["foot_%s_turn" % name])
            spin[foot] = Matrix.Rotation(side * outward, 3, "Z") @ Matrix.Rotation(down, 3, "X")
        return place, spin

    @staticmethod
    def bend(start, target, a, b, pole):
        """Finds the elbow or knee between two points. The pole says which way it points."""
        way = target - start
        distance = min(max(way.length, abs(a - b) + 0.01), a + b - 0.002)
        way.normalize()
        pole = (pole - way * pole.dot(way)).normalized()
        along = (a * a + distance * distance - b * b) / (2.0 * distance)
        middle = start + way * along + pole * math.sqrt(max(a * a - along * along, 0.0))
        return middle, pole, start + way * distance

    @staticmethod
    def limb(place, spin, rest, names, points, front, rest_front):
        for first, second, start, end in ((names[0], names[1], points[0], points[1]),
                                          (names[1], names[2], points[1], points[2])):
            before = frame(rest[second] - rest[first], rest_front)
            spin[first] = frame(end - start, front) @ before.transposed()
            place[second] = end

    def apply(self, pose):
        place, spin = self.solve(pose)
        world = {}
        for name, *_ in BONES:
            rest = self.rest_matrix[name]
            world[name] = Matrix.Translation(place[name]) @ (spin[name] @ rest.to_3x3()).to_4x4()
            parent = PARENT[name]
            if parent:
                base = world[parent] @ self.rest_matrix[parent].inverted() @ rest
            else:
                base = rest
            basis = base.inverted() @ world[name]
            bone = self.armature.pose.bones[name]
            rotation = basis.to_quaternion()
            if name in self.last:
                rotation.make_compatible(self.last[name])
            self.last[name] = rotation
            bone.rotation_quaternion = rotation
            bone.location = basis.to_translation() if name in ("hips", "ball") else (0, 0, 0)

    def bake(self, name, clip):
        """Writes one animation. A name that ends in -loop repeats in Godot."""
        action = bpy.data.actions.new(name)
        action.use_fake_user = True
        self.armature.animation_data.action = action
        self.last = {}
        frames = round(clip["length"] * FPS)
        step = clip.get("step", 1)
        for number in sorted({*range(0, frames, step), frames}):
            self.apply(clip["pose"](number / FPS))
            for bone in self.armature.pose.bones:
                bone.keyframe_insert("rotation_quaternion", frame=number)
                if bone.name in ("hips", "ball"):
                    bone.keyframe_insert("location", frame=number)


# ---------------------------------------------------------------- animations

def spline(times, values, t, period=None):
    """A smooth curve through the values that never swings past them."""
    if period:
        t = t % period
        times = [times[-1] - period] + list(times) + [times[0] + period]
        values = [values[-1]] + list(values) + [values[0]]
    if t <= times[0]:
        return values[0]
    if t >= times[-1]:
        return values[-1]
    i = max(k for k in range(len(times) - 1) if times[k] <= t)

    def slope(k):
        if k <= 0 or k >= len(times) - 1:
            return 0.0
        before = (values[k] - values[k - 1]) / (times[k] - times[k - 1])
        after = (values[k + 1] - values[k]) / (times[k + 1] - times[k])
        if before * after <= 0.0:
            return 0.0
        return 2.0 * before * after / (before + after)

    span = times[i + 1] - times[i]
    u = (t - times[i]) / span
    return ((2 * u ** 3 - 3 * u ** 2 + 1) * values[i] + (u ** 3 - 2 * u ** 2 + u) * span * slope(i)
            + (3 * u ** 2 - 2 * u ** 3) * values[i + 1] + (u ** 3 - u ** 2) * span * slope(i + 1))


def keyed(keys, base=STAND, period=None):
    """Makes an animation out of a few key poses. Every pose only lists what is different."""
    poses = []
    for time, changes in keys:
        pose = dict(base)
        pose.update(changes)
        poses.append((time, pose))
    times = [time for time, pose in poses]
    names = set().union(*(pose for time, pose in poses))
    if any("hand_L" in pose for time, pose in poses):
        names -= {"arm_L", "arm_R"}

    def pose_at(t):
        return {name: tuple(spline(times, [pose[name][i] for time, pose in poses], t, period)
                            for i in range(len(poses[0][1][name]))) for name in names}

    return pose_at


def idle(t):
    breath = math.sin(math.tau * t / 2.0)
    pose = dict(STAND)
    pose["hips"] = (0.012 * math.sin(math.tau * t / 2.0 + 1.0), 0, -0.02 + 0.006 * breath)
    pose["spine_turn"] = (3 + 1.5 * breath, 0, 0)
    pose["head_turn"] = (-1.5 * breath, 4 * math.sin(math.tau * t / 2.0), 0)
    pose["arm_L"] = (4 + 3 * breath, 15 + 1.5 * breath, 18, 0.2)
    pose["arm_R"] = (4 - 3 * breath, 15 + 1.5 * breath, 18, 0.2)
    return pose


RUN_LENGTH = 0.5
RUN_STEP = ([0.0, 0.19, 0.38, 0.52, 0.68, 0.84, 0.94],  # Part of the cycle.
            [-0.31, 0.01, 0.33, 0.42, 0.14, -0.27, -0.41],  # Forward and back.
            [0.15, 0.12, 0.18, 0.40, 0.47, 0.34, 0.24],  # Up.
            [-10, 0, 35, 78, 62, 10, -14])  # Toes down.


def run(t):
    cycle = t / RUN_LENGTH
    phase = {"R": cycle % 1.0, "L": (cycle + 0.5) % 1.0}
    pose = dict(STAND)
    for side, name in ((1, "L"), (-1, "R")):
        times, y, z, toes = RUN_STEP
        p = phase[name]
        pose["foot_" + name] = (side * 0.11, spline(times, y, p, 1.0), spline(times, z, p, 1.0))
        pose["foot_%s_turn" % name] = (spline(times, toes, p, 1.0), 4)
        pose["knee_" + name] = (side * 0.12, -1, 0.1)
    forward = math.cos(math.tau * (phase["R"] - 0.95))  # 1 when the right leg is in front.
    pose["hips"] = (0, 0, -0.055 - 0.030 * math.cos(2.0 * math.tau * (phase["R"] - 0.19)))
    pose["hips_turn"] = (10, 9 * forward, 0)
    pose["spine_turn"] = (9, -22 * forward, 0)
    pose["head_turn"] = (-13, 12 * forward, 0)
    pose["arm_L"] = (5 + 52 * forward, 12, 88 + 12 * forward, 0.35)
    pose["arm_R"] = (5 - 52 * forward, 12, 88 - 12 * forward, 0.35)
    return pose


# The right foot meets the ball at 0.1 seconds. The game starts the clip there or just before.
KICK = keyed([
    (0.0, {"hips": (0.02, 0.03, -0.045), "hips_turn": (8, -22, 0), "spine_turn": (6, 30, 0),
           "head_turn": (10, -6, 0), "foot_R": (-0.16, 0.44, 0.40), "foot_R_turn": (62, 6),
           "foot_L": (0.14, -0.04, 0.12), "arm_L": (52, 28, 32, 0.2), "arm_R": (-48, 34, 38, 0.2)}),
    (0.1, {"hips": (0.03, -0.11, -0.045), "hips_turn": (-6, 14, 0), "spine_turn": (12, -14, 0),
           "head_turn": (14, 0, 0), "foot_R": (-0.05, -0.46, 0.18), "foot_R_turn": (12, 4),
           "foot_L": (0.14, -0.02, 0.12), "arm_L": (-14, 52, 24, 0.2), "arm_R": (22, 46, 26, 0.2)}),
    (0.2, {"hips": (0.03, -0.12, -0.03), "hips_turn": (-16, 20, 0), "spine_turn": (14, -26, 0),
           "head_turn": (8, 4, 0), "foot_R": (0.02, -0.60, 0.50), "foot_R_turn": (-22, 4),
           "foot_L": (0.14, -0.02, 0.13), "foot_L_turn": (14, 12), "arm_L": (-48, 44, 26, 0.2),
           "arm_R": (56, 38, 30, 0.2)}),
    (0.35, {"hips": (0.01, -0.06, -0.03), "hips_turn": (0, 8, 0), "spine_turn": (6, -8, 0),
            "foot_R": (-0.12, -0.28, 0.22), "arm_L": (-14, 26, 24, 0.2), "arm_R": (22, 24, 24, 0.2)}),
    (0.5, {}),
])



def charge(t):
    """He holds his leg back while a shot charges."""
    pose = dict(KICK(0.0))
    x, y, z = pose["foot_R"]
    pose["foot_R"] = (x, y + 0.02 * math.sin(math.tau * t / 0.6), z + 0.015 * math.cos(math.tau * t / 0.6))
    return pose


SLIDE = {"hips": (0, 0.10, -0.50), "hips_turn": (-40, 8, 0), "spine_turn": (2, -10, 0),
         "head_turn": (30, 4, 0), "foot_R": (-0.12, -0.45, 0.13), "foot_R_turn": (-28, 6),
         "foot_L": (0.17, -0.20, 0.12), "foot_L_turn": (-4, 14), "knee_L": (0.35, -0.6, 1.0),
         "knee_R": (-0.1, -0.6, 1.0), "arm_L": (52, 42, 34, 0.1), "arm_R": (-24, 44, 12, 0.1)}
TACKLE = keyed([
    (0.0, {"hips": (0, 0, -0.10), "hips_turn": (4, 0, 0), "foot_R": (-0.13, -0.24, 0.14),
           "foot_L": (0.15, 0.16, 0.16), "arm_L": (30, 26, 50, 0.2), "arm_R": (-30, 26, 50, 0.2),
           "knee_L": (0.2, -1, 0.2), "knee_R": (-0.2, -1, 0.2)}),
    (0.1, SLIDE),
    (0.25, dict(SLIDE, hips=(0, 0.12, -0.51), head_turn=(34, 4, 0))),
    (0.35, dict(SLIDE, hips=(0, 0.12, -0.50))),
])

CELEBRATE = keyed([
    (0.0, {"hips": (0, 0.02, -0.12), "hips_turn": (10, 0, 0), "spine_turn": (4, 0, 0), "head_turn": (-12, 0, 0),
           "foot_L_turn": (0, 16), "foot_R_turn": (0, 16), "arm_L": (146, 34, 46, 0.0), "arm_R": (146, 34, 46, 0.0)}),
    (0.16, {"hips": (0, 0, 0.09), "hips_turn": (0, 0, 0), "spine_turn": (-4, 0, 0), "head_turn": (-12, 0, 0),
            "foot_L": (0.165, 0.06, 0.25), "foot_R": (-0.165, 0.08, 0.28), "foot_L_turn": (45, 12),
            "foot_R_turn": (45, 12), "arm_L": (170, 34, 12, 0.0), "arm_R": (170, 34, 12, 0.0)}),
    (0.4, {"hips": (0, 0, 0.33), "hips_turn": (2, 0, 0), "spine_turn": (-7, 0, 0), "head_turn": (-10, 0, 0),
           "foot_L": (0.17, 0.02, 0.52), "foot_R": (-0.19, 0.34, 0.74), "foot_L_turn": (34, 12),
           "foot_R_turn": (74, 12), "arm_L": (166, 38, 16, 0.0), "arm_R": (166, 38, 16, 0.0)}),
    (0.66, {"hips": (0, 0, 0.05), "hips_turn": (2, 0, 0), "spine_turn": (-2, 0, 0), "head_turn": (-10, 0, 0),
            "foot_L": (0.165, 0.02, 0.20), "foot_R": (-0.165, 0.04, 0.22), "foot_L_turn": (26, 12),
            "foot_R_turn": (26, 12), "arm_L": (160, 40, 26, 0.0), "arm_R": (160, 40, 26, 0.0)}),
], period=0.8)


# The goalkeeper. The ball follows the HoldPoint in scenes/goalkeeper.tscn: forward is -Y here.
def keeper(ball, hands, **changes):
    """hands are the right and the left hand, compared to the ball."""
    x, y, z = ball
    pose = {
        "hips": (0, 0, -0.07), "hips_turn": (6, 0, 0), "spine_turn": (6, 0, 0), "head_turn": (-6, 0, 0),
        "foot_L": (0.27, 0.0, 0.12), "foot_R": (-0.27, 0.0, 0.12), "foot_L_turn": (0, 22),
        "foot_R_turn": (0, 22), "ball": ball, "elbow_L": (0.9, 0.5, -0.8), "elbow_R": (-0.9, 0.5, -0.8),
        "hand_R": (x + hands[0][0], y + hands[0][1], z + hands[0][2]),
        "hand_L": (x + hands[1][0], y + hands[1][1], z + hands[1][2]),
    }
    pose.update(changes)
    return pose


HOLD_BALL = (0.0, -0.68, 1.1)
AROUND = ((-0.285, 0.03, -0.05), (0.285, 0.03, -0.05))
READY = keeper(HOLD_BALL, AROUND, hand_R=(-0.54, -0.24, 0.98), hand_L=(0.54, -0.24, 0.98))
HOLD = keeper(HOLD_BALL, AROUND, hips=(0, -0.05, -0.05), hips_turn=(5, 0, 0), spine_turn=(9, 0, 0),
              head_turn=(4, 0, 0), foot_L=(0.21, 0.03, 0.12), foot_R=(-0.21, -0.07, 0.12))
COCKED = keeper((-0.53, 0.10, 1.60), ((0.02, 0.17, -0.22), (0.72, -0.58, -0.28)),
                hips=(-0.02, 0.05, -0.06), hips_turn=(-6, -22, 0), spine_turn=(-6, -26, 0),
                head_turn=(4, 40, 0), foot_L=(0.16, -0.24, 0.16), foot_R=(-0.19, 0.20, 0.12),
                foot_L_turn=(-14, 8), elbow_R=(-0.8, 0.8, -0.5), elbow_L=(0.6, 0.2, -1.0))


def ready(t):
    """Small side steps, because he always moves from post to post."""
    beat = math.tau * t / 0.4
    pose = dict(READY)
    wide = 0.05 * math.cos(beat)
    pose["foot_L"] = (0.27 + wide, 0.0, 0.12 + 0.055 * max(math.sin(beat), 0.0))
    pose["foot_R"] = (-0.27 - wide, 0.0, 0.12 + 0.055 * max(-math.sin(beat), 0.0))
    pose["hips"] = (0.012 * math.sin(beat), 0, -0.075 + 0.012 * math.cos(2 * beat))
    pose["hand_L"] = (0.54, -0.24, 0.98 + 0.015 * math.cos(2 * beat))
    pose["hand_R"] = (-0.54, -0.24, 0.98 + 0.015 * math.cos(2 * beat))
    return pose


def hold(t):
    breath = math.sin(math.tau * t)
    pose = dict(HOLD)
    pose["spine_turn"] = (9 + 1.0 * breath, 0, 0)
    pose["head_turn"] = (3 - 2.0 * breath, 6 * math.sin(math.tau * t), 0)
    return pose


CATCH = keyed([
    (0.0, READY),
    (0.0833, keeper((0, -0.90, 1.1), AROUND, hips=(0, -0.13, -0.08), hips_turn=(12, 0, 0),
                    spine_turn=(14, 0, 0), head_turn=(-8, 0, 0), foot_L=(0.22, 0.06, 0.13),
                    foot_R=(-0.22, -0.22, 0.12))),
    (0.2, HOLD),
], base={})

WINDUP = keyed([
    (0.0, HOLD),
    (0.13, keeper((-0.34, -0.50, 1.34), ((-0.08, 0.22, -0.19), (0.29, 0.03, -0.05)), hips=(0, 0.01, -0.05),
                  hips_turn=(0, -10, 0), spine_turn=(2, -14, 0), head_turn=(2, 18, 0),
                  foot_L=(0.18, -0.10, 0.18), foot_R=(-0.20, 0.06, 0.12))),
    (0.3, COCKED),
], base={})

# The ball leaves the hand at 0.12 seconds, like in the animation of the game.
THROW = keyed([
    (0.0, COCKED),
    (0.06, keeper((-0.44, -0.46, 1.60), ((0.05, 0.24, -0.10), (0.78, 0.02, -0.45)), hips=(0, -0.07, -0.06),
                  hips_turn=(4, 0, 0), spine_turn=(8, 4, 0), head_turn=(0, 2, 0), foot_L=(0.16, -0.30, 0.12),
                  foot_R=(-0.18, 0.20, 0.13), elbow_R=(-1, 0.1, 0.1), elbow_L=(0.8, 0.6, -0.6))),
    (0.12, keeper((0, -1.02, 1.12), ((-0.07, 0.24, 0.10), (0.48, 0.80, -0.22)), hips=(0, -0.18, -0.09),
                  hips_turn=(12, 16, 0), spine_turn=(16, 18, 0), head_turn=(-14, -26, 0),
                  foot_L=(0.16, -0.30, 0.12), foot_R=(-0.18, 0.24, 0.17), foot_R_turn=(30, 10),
                  elbow_R=(-1, 0.1, 0.0), elbow_L=(0.6, 1.0, 0.0))),
    (0.2, keeper((0, -1.02, 1.12), ((0.10, 0.36, -0.42), (0.50, 0.90, -0.24)), hips=(0, -0.18, -0.10),
                 hips_turn=(14, 20, 0), spine_turn=(18, 22, 0), head_turn=(-18, -34, 0),
                 foot_L=(0.16, -0.30, 0.12), foot_R=(-0.18, 0.18, 0.22), foot_R_turn=(38, 10),
                 elbow_R=(-1, 0.2, 0.2), elbow_L=(0.6, 1.0, 0.0))),
    (0.4, READY),
], base={})

CLIPS = {
    "idle-loop": {"length": 2.0, "step": 6, "pose": idle},
    "run-loop": {"length": RUN_LENGTH, "pose": run},
    "kick": {"length": 0.5, "pose": KICK},
    "charge-loop": {"length": 0.6, "step": 3, "pose": charge},
    "tackle": {"length": 0.35, "pose": TACKLE},
    "celebrate-loop": {"length": 0.8, "step": 2, "pose": CELEBRATE},
    "ready-loop": {"length": 0.4, "pose": ready},
    "catch": {"length": 0.2, "pose": CATCH},
    "hold-loop": {"length": 1.0, "step": 4, "pose": hold},
    "windup": {"length": 0.3, "pose": WINDUP},
    "throw": {"length": 0.4, "pose": THROW},
}
