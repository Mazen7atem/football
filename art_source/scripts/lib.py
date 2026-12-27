"""Helpers shared by all the scripts that build the art in Blender.

Run one script like this, from the project folder:
    blender -b --factory-startup -P art_source/scripts/build_ball.py

Every script saves a .blend file in art_source/, exports a .glb file to assets/models/, writes
its textures to assets/textures/ and renders a preview to art_preview/.
Characters and props are modelled with their front toward -Y, which is +Z in Godot.
"""

import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
SOURCE = os.path.join(ROOT, "art_source")
MODELS = os.path.join(ROOT, "assets", "models")
TEXTURES = os.path.join(ROOT, "assets", "textures")
PREVIEW = os.path.join(ROOT, "art_preview")


def reset():
    """Starts with an empty scene. One Blender unit is one metre."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    scene.view_settings.view_transform = "Standard"
    return scene


def srgb(r, g, b):
    """Turns a colour from the 0 to 1 sRGB range into linear values."""
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in (r, g, b))


def material(name, color=(0.8, 0.8, 0.8), roughness=0.7, image=None, alpha=False, emission=0.0):
    """A simple material that glTF can export: one colour or one image."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*srgb(*color), 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    mat.diffuse_color = (*srgb(*color), 1.0)
    if image:
        node = mat.node_tree.nodes.new("ShaderNodeTexImage")
        node.image = image
        mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha:
            mat.node_tree.links.new(node.outputs["Alpha"], bsdf.inputs["Alpha"])
    if emission > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*srgb(*color), 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission
        if image:
            mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Emission Color"])
    return mat


def save_image(name, pixels):
    """Writes an array (height, width, 3 or 4) of sRGB values, top row first, as a PNG texture."""
    height, width, channels = pixels.shape
    data = np.ones((height, width, 4), dtype=np.float32)
    data[..., :channels] = np.clip(pixels, 0.0, 1.0)
    image = bpy.data.images.new(name, width, height, alpha=channels == 4)
    image.pixels.foreach_set(data[::-1].ravel())
    image.filepath_raw = os.path.join(TEXTURES, name + ".png")
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)
    image = bpy.data.images.load(os.path.join(TEXTURES, name + ".png"))
    image.name = name
    return image


def mesh_object(name, bm, materials=(), smooth=False, collection=None):
    """Turns a bmesh into an object with its origin at the world origin."""
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    for mat in materials:
        mesh.materials.append(mat)
    for polygon in mesh.polygons:
        polygon.use_smooth = smooth
    obj = bpy.data.objects.new(name, mesh)
    (collection or bpy.context.scene.collection).objects.link(obj)
    return obj


def add_box(bm, center, size, material_index=0, skip=(), rotation=None):
    """Adds a box. skip can hold the sides to leave out: -x, +x, -y, +y, -z, +z."""
    half = Vector(size) / 2.0
    corners = {}
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                point = Vector((x * half.x, y * half.y, z * half.z))
                if rotation:
                    point = rotation @ point
                corners[x, y, z] = bm.verts.new(point + Vector(center))
    sides = {
        "-x": [(-1, -1, -1), (-1, -1, 1), (-1, 1, 1), (-1, 1, -1)],
        "+x": [(1, -1, -1), (1, 1, -1), (1, 1, 1), (1, -1, 1)],
        "-y": [(-1, -1, -1), (1, -1, -1), (1, -1, 1), (-1, -1, 1)],
        "+y": [(-1, 1, -1), (-1, 1, 1), (1, 1, 1), (1, 1, -1)],
        "-z": [(-1, -1, -1), (-1, 1, -1), (1, 1, -1), (1, -1, -1)],
        "+z": [(-1, -1, 1), (1, -1, 1), (1, 1, 1), (-1, 1, 1)],
    }
    faces = {}
    for side, keys in sides.items():
        if side not in skip:
            faces[side] = bm.faces.new([corners[key] for key in keys])
            faces[side].material_index = material_index
    return faces


def add_tube(bm, start, end, radius, segments=8, material_index=0, caps=True, end_radius=None):
    """Adds a round bar from one point to another."""
    start, end = Vector(start), Vector(end)
    axis = (end - start).normalized()
    side = axis.orthogonal().normalized()
    up = axis.cross(side)
    end_radius = radius if end_radius is None else end_radius
    rings = []
    for point, size in ((start, radius), (end, end_radius)):
        ring = []
        for i in range(segments):
            angle = math.tau * i / segments
            ring.append(bm.verts.new(point + (side * math.cos(angle) + up * math.sin(angle)) * size))
        rings.append(ring)
    faces = []
    for i in range(segments):
        j = (i + 1) % segments
        face = bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
        face.smooth = True
        faces.append(face)
    if caps:
        faces.append(bm.faces.new(rings[0][::-1]))
        faces.append(bm.faces.new(rings[1]))
    for face in faces:
        face.material_index = material_index
    return faces


def triangles(objects):
    return sum(len(p.vertices) - 2 for obj in objects for p in obj.data.polygons)


def save_blend(name):
    path = os.path.join(SOURCE, name + ".blend")
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=path, compress=True, relative_remap=True)


def export_glb(name, objects, animations=False):
    """Exports the objects without their images. Godot loads those from assets/textures/."""
    bpy.ops.object.select_all(action="DESELECT")
    for obj in objects:
        obj.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(MODELS, name + ".glb"),
        export_format="GLB",
        use_selection=True,
        export_apply=not animations,
        export_yup=True,
        export_image_format="NONE",
        export_vertex_color="ACTIVE",
        export_all_vertex_colors=False,
        export_animations=animations,
        export_animation_mode="ACTIONS",
        export_force_sampling=True,
        export_frame_range=False,
        export_anim_slide_to_zero=True,
        export_optimize_animation_size=False,
        export_skins=animations,
        export_def_bones=False,
        export_cameras=False,
        export_lights=False,
    )


def use_gpu(scene, samples):
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for device_type in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = device_type
            prefs.get_devices()
            for device in prefs.devices:
                device.use = device.type == device_type
            if any(device.use for device in prefs.devices):
                scene.cycles.device = "GPU"
                return
        except TypeError:
            pass


def preview(name, views, size=(640, 480), columns=2, samples=24, floor=True, sky=(0.86, 0.93, 0.98),
            floor_color=(0.9, 0.96, 0.98), sun=2.2, floor_z=0.0):
    """Renders the scene from several cameras and puts the pictures next to each other.

    Every view is (camera position, point to look at, focal length in millimetres). A fourth value
    can be a function that prepares the scene for that picture.
    The camera, light and floor are removed again, so they are not in the saved .blend file.
    """
    scene = bpy.context.scene
    use_gpu(scene, samples)
    scene.render.resolution_x, scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    extras = []
    world = bpy.data.worlds.new("PreviewWorld")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (*srgb(*sky), 1.0)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.6
    scene.world = world
    light_data = bpy.data.lights.new("PreviewSun", "SUN")
    light_data.energy = sun
    light_data.angle = math.radians(12.0)
    light = bpy.data.objects.new("PreviewSun", light_data)
    light.rotation_euler = (math.radians(42.0), math.radians(-28.0), 0.0)
    scene.collection.objects.link(light)
    extras.append(light)
    if floor:
        bm = bmesh.new()
        bmesh.ops.create_grid(bm, x_segments=1, y_segments=1, size=60.0)
        bmesh.ops.translate(bm, verts=bm.verts, vec=(0.0, 0.0, floor_z))
        extras.append(mesh_object("PreviewFloor", bm, [material("PreviewFloor", floor_color, 1.0)]))
    camera_data = bpy.data.cameras.new("PreviewCamera")
    camera = bpy.data.objects.new("PreviewCamera", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    extras.append(camera)
    pictures = []
    for index, (position, target, lens, *prepare) in enumerate(views):
        if prepare:
            prepare[0]()
        camera.location = position
        camera.rotation_euler = (Vector(target) - Vector(position)).to_track_quat("-Z", "Y").to_euler()
        camera_data.lens = lens
        camera_data.clip_end = 1000.0
        path = os.path.join(bpy.app.tempdir, "%s_%d.png" % (name, index))
        scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        image = bpy.data.images.load(path)
        data = np.empty(size[0] * size[1] * 4, dtype=np.float32)
        image.pixels.foreach_get(data)
        pictures.append(data.reshape(size[1], size[0], 4)[::-1])
        bpy.data.images.remove(image)
    while len(pictures) % columns:
        pictures.append(np.ones_like(pictures[0]))
    rows = [np.hstack(pictures[i:i + columns]) for i in range(0, len(pictures), columns)]
    sheet = np.vstack(rows)
    image = bpy.data.images.new("Sheet", sheet.shape[1], sheet.shape[0])
    image.pixels.foreach_set(sheet[::-1].ravel())
    image.filepath_raw = os.path.join(PREVIEW, name + ".png")
    image.file_format = "PNG"
    image.save()
    bpy.data.images.remove(image)
    for extra in extras:
        bpy.data.objects.remove(extra)
    scene.world = None
    scene.camera = None
    bpy.ops.outliner.orphans_purge(do_recursive=True)
