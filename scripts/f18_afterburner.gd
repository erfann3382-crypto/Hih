extends RefCounted

## Godot-native port of the Aeronautic afterburner look for the F/A-18 model.
## The original Aeronautic package is a Three.js/TSL renderer and cannot be
## loaded by this Godot project directly. This script recreates the visible
## plume, hot core and shock-diamond bands with Godot spatial shaders.

const OUTER_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 outer_color : source_color = vec3(0.10, 0.28, 1.0);
uniform vec3 tip_color : source_color = vec3(0.50, 0.76, 1.0);
uniform float power = 0.0;
uniform float phase = 0.0;

void fragment() {
    float axial = clamp(UV.y, 0.0, 1.0);
    float envelope = smoothstep(0.0, 0.07, axial)
        * (1.0 - smoothstep(0.80, 1.0, axial));
    float wave = sin(axial * 25.0 - TIME * 7.0
        + sin(UV.x * 31.0 + phase) * 0.42);
    float diamonds = pow(max(wave, 0.0), 7.0);
    float flicker = 0.91 + 0.09 * sin(TIME * 19.0 + UV.x * 43.0
        + axial * 17.0 + phase);
    vec3 plume_color = mix(outer_color, tip_color,
        smoothstep(0.12, 0.96, axial));
    float alpha = envelope * power * flicker
        * (0.20 + diamonds * 0.23);

    ALBEDO = plume_color;
    EMISSION = plume_color * power * (1.25 + diamonds * 2.4);
    ALPHA = clamp(alpha, 0.0, 0.72);
}
"""

const CORE_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec3 hot_color : source_color = vec3(1.0, 0.72, 0.34);
uniform vec3 tip_color : source_color = vec3(0.72, 0.91, 1.0);
uniform float power = 0.0;
uniform float phase = 0.0;

void fragment() {
    float axial = clamp(UV.y, 0.0, 1.0);
    float envelope = smoothstep(0.0, 0.045, axial)
        * (1.0 - smoothstep(0.72, 1.0, axial));
    float wave = sin(axial * 28.0 - TIME * 8.5 + phase);
    float diamonds = pow(max(wave, 0.0), 6.0);
    float flicker = 0.94 + 0.06 * sin(TIME * 27.0 + UV.x * 37.0 + phase);
    vec3 core_color = mix(hot_color, tip_color,
        smoothstep(0.18, 0.92, axial));
    float alpha = envelope * power * flicker
        * (0.34 + diamonds * 0.20);

    ALBEDO = core_color;
    EMISSION = core_color * power * (2.8 + diamonds * 2.0);
    ALPHA = clamp(alpha, 0.0, 0.82);
}
"""


static func build(model: Node3D) -> Array:
    var effects: Array = []
    if model == null:
        return effects

    # Object_4 is the F/A-18 airframe mesh in the supplied GLB. Parenting the
    # effects to this mesh means they inherit the GLB axis conversion, aircraft
    # scale, yaw, pitch and roll without touching or replacing the model.
    var airframe_mesh := model.find_child("Object_4", true, false) as MeshInstance3D
    if airframe_mesh == null:
        push_warning("F/A-18 afterburner: could not find the Object_4 airframe mesh; the original aircraft remains unchanged.")
        return effects

    # These are the two circular exhaust outlets measured in the GLB airframe's
    # own mesh coordinates (raw model units). Exhaust flows toward local -X.
    # Both nozzles sit on the existing mesh; no part of the aircraft is removed.
    var nozzle_sides: Array[float] = [-1.0, 1.0]
    var nozzle_radius: float = 3.7
    var plume_length: float = 34.0

    for engine_index in range(2):
        var side: float = nozzle_sides[engine_index]
        var nozzle := Node3D.new()
        nozzle.name = "F18_Afterburner_Left" if engine_index == 0 else "F18_Afterburner_Right"
        nozzle.position = Vector3(-56.35, side * 4.73, -1.24)
        airframe_mesh.add_child(nozzle)

        var outer_material := ShaderMaterial.new()
        var outer_shader := Shader.new()
        outer_shader.code = OUTER_SHADER
        outer_material.shader = outer_shader
        outer_material.set_shader_parameter("power", 0.0)
        outer_material.set_shader_parameter("phase", float(engine_index) * 2.1)

        var outer_mesh := CylinderMesh.new()
        outer_mesh.top_radius = nozzle_radius * 0.025
        outer_mesh.bottom_radius = nozzle_radius * 0.88
        outer_mesh.height = plume_length
        outer_mesh.radial_segments = 32
        outer_mesh.rings = 8
        var outer := MeshInstance3D.new()
        outer.name = "F18_Afterburner_OuterPlume"
        outer.mesh = outer_mesh
        outer.material_override = outer_material
        outer.rotation.z = PI * 0.5
        outer.position.x = -plume_length * 0.5
        outer.visible = false
        nozzle.add_child(outer)

        var core_material := ShaderMaterial.new()
        var core_shader := Shader.new()
        core_shader.code = CORE_SHADER
        core_material.shader = core_shader
        core_material.set_shader_parameter("power", 0.0)
        core_material.set_shader_parameter("phase", float(engine_index) * 1.7 + 0.8)

        var core_length: float = plume_length * 0.76
        var core_mesh := CylinderMesh.new()
        core_mesh.top_radius = nozzle_radius * 0.018
        core_mesh.bottom_radius = nozzle_radius * 0.32
        core_mesh.height = core_length
        core_mesh.radial_segments = 28
        core_mesh.rings = 7
        var core := MeshInstance3D.new()
        core.name = "F18_Afterburner_HotCore"
        core.mesh = core_mesh
        core.material_override = core_material
        core.rotation.z = PI * 0.5
        core.position.x = -core_length * 0.5
        core.visible = false
        nozzle.add_child(core)

        var glow := OmniLight3D.new()
        glow.name = "F18_Afterburner_Glow"
        glow.light_color = Color(0.33, 0.58, 1.0)
        glow.omni_range = 6.0
        glow.light_energy = 0.0
        glow.shadow_enabled = false
        nozzle.add_child(glow)

        effects.append({
            "outer": outer,
            "core": core,
            "outer_material": outer_material,
            "core_material": core_material,
            "glow": glow,
            "current_power": 0.0,
        })

    return effects


static func update(
        effects: Array,
        throttle: float,
        speed_fraction: float,
        burning: bool,
        delta: float,
        afterburner_active: bool = true
) -> void:
    if effects.is_empty():
        return

    # The plume follows the aircraft's ACTUAL speed, not just the throttle
    # lever. Throttle remains a secondary gate so the afterburner dies away
    # when the pilot pulls power back, even while the aircraft is coasting.
    var speed := clampf(speed_fraction, 0.0, 1.0)
    var power_lever := clampf(throttle, 0.0, 1.0)

    # Fade in progressively from 12% to 92% of maximum aircraft speed.
    var speed_curve := clampf((speed - 0.12) / 0.80, 0.0, 1.0)
    speed_curve = speed_curve * speed_curve * (3.0 - 2.0 * speed_curve)

    # Require meaningful engine power as well; full lever gives full effect.
    var throttle_curve := clampf((power_lever - 0.28) / 0.67, 0.0, 1.0)
    throttle_curve = throttle_curve * throttle_curve * (3.0 - 2.0 * throttle_curve)

    # Restore the original speed/throttle-driven exhaust plume. The afterburner
    # toggle increases its size and glow, but does not make the normal jet flame
    # disappear whenever the extra thrust is switched off.
    var target_power := maxf(speed_curve, 0.22) * throttle_curve
    if burning:
        target_power = 0.0
    var plume_boost := 1.48 if afterburner_active else 1.0

    # Smooth both acceleration and deceleration so the flames do not pop or
    # flicker when speed changes in small steps. Decay is slightly quicker.
    var frame_delta := maxf(delta, 0.0)
    for fx in effects:
        var current_power: float = float(fx.get("current_power", 0.0))
        var response_rate := 3.8 if target_power > current_power else 5.2
        var blend := 1.0 - exp(-response_rate * frame_delta)
        current_power = lerpf(current_power, target_power, blend)
        fx["current_power"] = current_power

        var outer: MeshInstance3D = fx["outer"]
        var core: MeshInstance3D = fx["core"]
        var outer_material: ShaderMaterial = fx["outer_material"]
        var core_material: ShaderMaterial = fx["core_material"]
        var glow: OmniLight3D = fx["glow"]

        outer.visible = current_power > 0.015
        core.visible = current_power > 0.12
        # The plume gets longer, wider and brighter as the jet accelerates.
        outer.scale = Vector3(
            (0.42 + current_power * 0.58) * plume_boost,
            (0.28 + current_power * 0.72) * plume_boost,
            (0.28 + current_power * 0.72) * plume_boost
        )
        core.scale = Vector3(
            (0.48 + current_power * 0.52) * plume_boost,
            (0.34 + current_power * 0.66) * plume_boost,
            (0.34 + current_power * 0.66) * plume_boost
        )
        outer_material.set_shader_parameter("power", current_power)
        core_material.set_shader_parameter("power", current_power * 0.92)
        glow.light_energy = current_power * (1.05 if not afterburner_active else 1.72)
        glow.visible = current_power > 0.025
