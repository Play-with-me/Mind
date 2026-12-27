"""
Blender 4.5 Cycles environment, orthographic camera, 3-point industrial lighting,
and clean Holdout-masked emissive pass utilities for MInd Factorio HD assets.
"""
from __future__ import annotations

import math
import bpy


def clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def configure_cycles(samples: int = 64, res_x: int = 192, res_y: int = 192, use_denoise: bool = True) -> str:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = samples
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.01
    scene.cycles.pixel_filter_type = "BLACKMAN_HARRIS"
    scene.cycles.filter_width = 1.0
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 6
    scene.cycles.sample_clamp_direct = 10.0
    scene.cycles.sample_clamp_indirect = 5.0
    scene.cycles.blur_glossy = 0.15

    # Auto-detect GPU (OPTIX -> CUDA -> CPU fallback)
    backend_used = "CPU"
    try:
        prefs = bpy.context.preferences.addons["cycles"].preferences
        for candidate in ("OPTIX", "CUDA"):
            try:
                prefs.compute_device_type = candidate
                prefs.get_devices()
                gpu_found = False
                for dev in prefs.devices:
                    if dev.type == candidate:
                        dev.use = True
                        gpu_found = True
                    else:
                        dev.use = False
                if gpu_found:
                    scene.cycles.device = "GPU"
                    backend_used = candidate
                    break
            except Exception:
                continue
        if backend_used == "CPU":
            scene.cycles.device = "CPU"
    except Exception:
        scene.cycles.device = "CPU"

    # Denoising (OpenImageDenoise works reliably on both CPU and GPU builds)
    scene.cycles.use_denoising = use_denoise
    if use_denoise:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
        scene.cycles.denoising_input_passes = "RGB_ALBEDO_NORMAL"
        try:
            scene.cycles.denoising_prefilter = "ACCURATE"
        except Exception:
            pass

    # Output format: RGBA 16-bit PNG for clean premultiplied downscaling in Pillow
    scene.render.resolution_x = res_x
    scene.render.resolution_y = res_y
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "16"
    scene.render.image_settings.compression = 15

    # Color management: AgX for punchy industrial metallic highlights
    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        try:
            scene.view_settings.look = "None"
        except Exception:
            pass
    scene.view_settings.exposure = 0.15
    scene.view_settings.gamma = 1.0

    # Neutral cool industrial ambient world (subtle bounce for metals)
    world = bpy.data.worlds.new("ForgeWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Color"].default_value = (0.19, 0.23, 0.29, 1.0)
    bg.inputs["Strength"].default_value = 0.65
    out = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    return backend_used


def add_ortho_camera(ortho_scale: float, height: float = 18.0) -> bpy.types.Object:
    cam_data = bpy.data.cameras.new("OrthoCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_scale
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new("OrthoCam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = (0.0, 0.0, height)
    cam_obj.rotation_euler = (0.0, 0.0, 0.0)
    bpy.context.scene.camera = cam_obj
    return cam_obj


def add_tilted_icon_camera(ortho_scale: float = 1.05, distance: float = 14.0, tilt_deg: float = 30.0, yaw_deg: float = -28.0) -> bpy.types.Object:
    """Slightly tilted 3/4 orthographic camera for crisp 64x64 resource icons."""
    cam_data = bpy.data.cameras.new("IconCam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho_scale
    cam_data.clip_start = 0.1
    cam_data.clip_end = 100.0
    cam_obj = bpy.data.objects.new("IconCam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)

    tilt = math.radians(tilt_deg)
    yaw = math.radians(yaw_deg)
    # Position along tilted spherical direction around origin (target)
    cx = distance * math.sin(tilt) * math.sin(yaw)
    cy = -distance * math.sin(tilt) * math.cos(yaw)
    cz = distance * math.cos(tilt)
    cam_obj.location = (cx, cy, cz)
    direction = (-cx, -cy, -cz)
    from mathutils import Vector
    rot_quat = Vector(direction).to_track_quat("-Z", "Y")
    cam_obj.rotation_euler = rot_quat.to_euler()
    bpy.context.scene.camera = cam_obj
    return cam_obj


def _aim_object_at(obj: bpy.types.Object, target=(0.0, 0.0, 0.0)) -> None:
    from mathutils import Vector
    vec = Vector(target) - obj.location
    obj.rotation_euler = vec.to_track_quat("-Z", "Y").to_euler()


def setup_industrial_lights(scale: float = 1.0, crisp_shadows: bool = True) -> list[bpy.types.Object]:
    """
    3-point industrial lighting rig:
    - Key Sun from top-left (315 deg, NW) warm-white #FFF7E6
    - Cool slate-blue fill area light from SE
    - Subtle bright rim area light from NE to pop metal bevel edges
    """
    lights: list[bpy.types.Object] = []

    # Key Sun (315 deg = NW = (-X, +Y), raking low angle for sculpted 2.5D depth!)
    key_data = bpy.data.lights.new("KeySun", type="SUN")
    key_data.energy = 4.8
    key_data.color = (1.0, 0.96, 0.89)
    key_data.angle = math.radians(3.2 if crisp_shadows else 10.0)
    key_obj = bpy.data.objects.new("KeySun", key_data)
    bpy.context.scene.collection.objects.link(key_obj)
    key_obj.location = (-8.0 * scale, 8.0 * scale, 6.5 * scale)
    _aim_object_at(key_obj, (0.0, 0.0, 0.0))
    lights.append(key_obj)

    # Cool fill light from SE (+X, -Y)
    fill_data = bpy.data.lights.new("FillArea", type="AREA")
    fill_data.energy = 115.0 * (scale ** 2)
    fill_data.color = (0.64, 0.78, 0.98)
    fill_data.shape = "RECTANGLE"
    fill_data.size = 7.0 * scale
    fill_data.size_y = 7.0 * scale
    fill_obj = bpy.data.objects.new("FillArea", fill_data)
    bpy.context.scene.collection.objects.link(fill_obj)
    fill_obj.location = (5.5 * scale, -5.0 * scale, 6.0 * scale)
    _aim_object_at(fill_obj, (0.0, 0.0, 0.15))
    lights.append(fill_obj)

    # Subtle edge rim light from NE (+X, +Y) to carve steel chamfers
    rim_data = bpy.data.lights.new("RimArea", type="AREA")
    rim_data.energy = 85.0 * (scale ** 2)
    rim_data.color = (0.86, 0.93, 1.0)
    rim_data.shape = "RECTANGLE"
    rim_data.size = 6.0 * scale
    rim_data.size_y = 3.5 * scale
    rim_obj = bpy.data.objects.new("RimArea", rim_data)
    bpy.context.scene.collection.objects.link(rim_obj)
    rim_obj.location = (4.5 * scale, 6.5 * scale, 4.2 * scale)
    _aim_object_at(rim_obj, (0.0, 0.0, 0.2))
    lights.append(rim_obj)

    # Soft bottom-left bounce light so side vents/rivets stay readable
    bounce_data = bpy.data.lights.new("BounceArea", type="AREA")
    bounce_data.energy = 38.0 * (scale ** 2)
    bounce_data.color = (1.0, 0.88, 0.72)
    bounce_data.size = 5.0 * scale
    bounce_obj = bpy.data.objects.new("BounceArea", bounce_data)
    bpy.context.scene.collection.objects.link(bounce_obj)
    bounce_obj.location = (-5.5 * scale, -4.5 * scale, 3.0 * scale)
    _aim_object_at(bounce_obj, (0.0, 0.0, 0.15))
    lights.append(bounce_obj)

    return lights


def add_shadow_catcher(size: float, z: float = -0.002) -> bpy.types.Object:
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0.0, 0.0, z))
    plane = bpy.context.active_object
    plane.name = "ShadowCatcher"
    plane.is_shadow_catcher = True
    return plane


def add_local_glow_light(name: str, loc: tuple[float, float, float], color: tuple[float, float, float], energy: float, radius: float = 0.25) -> bpy.types.Object:
    """Adds a warm/cyan bounce light inside a core bay or furnace mouth (hidden during emissive pass)."""
    ld = bpy.data.lights.new(name, type="POINT")
    ld.color = color
    ld.energy = energy
    ld.shadow_soft_size = radius
    obj = bpy.data.objects.new(name, ld)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    return obj


def render_to_file(filepath: str) -> None:
    scene = bpy.context.scene
    scene.render.filepath = filepath
    bpy.ops.render.render(write_still=True)


def render_emissive_pass(filepath: str, holdout_mat: bpy.types.Material, samples: int = 24) -> None:
    """
    Renders ONLY emissive features on pure transparent background (0 ambient bleed).
    All non-emissive objects are temporarily assigned a Holdout material so occlusion
    is physically exact while keeping RGBA alpha = 0 outside glowing emitters.
    """
    scene = bpy.context.scene
    orig_samples = scene.cycles.samples
    orig_exposure = scene.view_settings.exposure
    orig_transform = scene.view_settings.view_transform
    orig_look = scene.view_settings.look

    # Turn off world & lights
    world_bg = None
    orig_world_strength = 0.0
    if scene.world and scene.world.use_nodes:
        for node in scene.world.node_tree.nodes:
            if node.type == "BACKGROUND":
                world_bg = node
                orig_world_strength = node.inputs["Strength"].default_value
                node.inputs["Strength"].default_value = 0.0

    hidden_lights = []
    for obj in scene.objects:
        if obj.type == "LIGHT" and not obj.hide_render:
            obj.hide_render = True
            hidden_lights.append(obj)

    hidden_catchers = []
    saved_mats: list[tuple[bpy.types.Object, list[bpy.types.Material | None]]] = []

    for obj in scene.objects:
        if obj.type != "MESH" or obj.hide_render:
            continue
        if obj.is_shadow_catcher:
            obj.hide_render = True
            hidden_catchers.append(obj)
            continue

        orig_slots = [slot.material for slot in obj.material_slots]
        saved_mats.append((obj, orig_slots))
        if not orig_slots:
            obj.data.materials.append(holdout_mat)
            continue
        for i, mat in enumerate(orig_slots):
            is_em = bool(mat and mat.get("is_emissive", False))
            if not is_em:
                obj.material_slots[i].material = holdout_mat

    scene.cycles.samples = samples
    scene.cycles.use_denoising = False  # Keep thin glowing LEDs/vents super crisp!
    # Standard view transform preserves rich saturated cyan/orange/red emissives (no AgX white blowout!)
    scene.view_settings.view_transform = "Standard"
    try:
        scene.view_settings.look = "None"
    except Exception:
        pass
    scene.view_settings.exposure = 0.0

    try:
        render_to_file(filepath)
    finally:
        # Restore everything cleanly
        for obj, orig_slots in saved_mats:
            for i, mat in enumerate(orig_slots):
                if i < len(obj.material_slots):
                    obj.material_slots[i].material = mat
        for obj in hidden_catchers:
            obj.hide_render = False
        for obj in hidden_lights:
            obj.hide_render = False
        if world_bg is not None:
            world_bg.inputs["Strength"].default_value = orig_world_strength
        scene.cycles.samples = orig_samples
        scene.cycles.use_denoising = True
        scene.view_settings.view_transform = orig_transform
        try:
            scene.view_settings.look = orig_look
        except Exception:
            pass
        scene.view_settings.exposure = orig_exposure
