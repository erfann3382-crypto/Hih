@tool
extends EditorPlugin

const ANIM_ROOT := "res://assets/characters/player_animations"
const PLAYER_SCENE := "res://assets/characters/peter/scene.gltf"
const KINEMIQ_MAP := "res://assets/characters/player_animations/retarget/kinemiq_source_bonemap.tres"
const MIXAMO_MAP := "res://assets/characters/player_animations/retarget/mixamo_source_bonemap.tres"
const PETER_MAP := "res://assets/characters/player_animations/retarget/peter_target_bonemap.tres"
const EXPECTED_CLIPS := 83

var _filesystem: EditorFileSystem
var _stage := 0
var _did_finish := false
var _busy := false
var _verify_frames := 0
var _verification_detail := ""

func _enter_tree() -> void:
    _filesystem = get_editor_interface().get_resource_filesystem()
    set_process(true)
    call_deferred("_tick_setup")

func _process(_delta: float) -> void:
    _tick_setup()

func _tick_setup() -> void:
    if _did_finish or _busy or _filesystem == null:
        return
    if _filesystem.is_scanning() or _filesystem.is_importing():
        return
    var clips := _collect_animation_files(ANIM_ROOT)
    if clips.size() != EXPECTED_CLIPS:
        return
    if not FileAccess.file_exists(PLAYER_SCENE + ".import"):
        return
    for clip in clips:
        if not FileAccess.file_exists(clip + ".import"):
            return
    if _stage == 2:
        var settings_ready := _all_finalized(clips)
        var outputs_ready := _imported_libraries_ready(clips) if settings_ready else false
        if settings_ready and outputs_ready:
            _did_finish = true
            set_process(false)
            print("[Player Animation Importer] PASS: Peter skeleton and all 83 retargeted AnimationLibraries verified.")
            return
        if not settings_ready:
            _verification_detail = "One or more .import files still do not contain the expected BoneMap Resource and AnimationLibrary importer settings."
        _verify_frames += 1
        if _verify_frames >= 180:
            push_error("[Player Animation Importer] Reimport verification failed: " + _verification_detail)
            _did_finish = true
            set_process(false)
        return
    if _all_finalized(clips):
        if _imported_libraries_ready(clips):
            _did_finish = true
            set_process(false)
            print("[Player Animation Importer] PASS: existing settings and all 83 imported libraries are valid.")
            return
        # Settings can look correct while Godot still has stale/broken imported
        # outputs from an earlier string-valued BoneMap config. Reimport them.
        _stage = 1
    if _stage == 0:
        _prepare_skeleton_import(clips)
    elif _stage == 1:
        _apply_retarget_and_animation_libraries(clips)

func _collect_animation_files(path: String) -> Array[String]:
    var found: Array[String] = []
    var dir := DirAccess.open(path)
    if dir == null:
        return found
    for filename in dir.get_files():
        if filename.get_extension().to_lower() in ["glb", "gltf"]:
            found.append(path.path_join(filename))
    for subdir in dir.get_directories():
        found.append_array(_collect_animation_files(path.path_join(subdir)))
    found.sort()
    return found

func _resource_path(value: Variant) -> String:
    if value is Resource:
        return (value as Resource).resource_path
    if value is String:
        return String(value)
    return ""

func _load_bone_map(path: String) -> BoneMap:
    var loaded: Resource = ResourceLoader.load(path)
    if loaded == null:
        push_error("[Player Animation Importer] Cannot load BoneMap resource: " + path)
        return null
    if not (loaded is BoneMap):
        push_error("[Player Animation Importer] Resource is not a BoneMap: " + path)
        return null
    return loaded as BoneMap

func _find_skeleton_path(node_settings: Dictionary) -> String:
    var fallback_path := ""
    for key in node_settings.keys():
        var key_text := String(key)
        if not key_text.begins_with("PATH:"):
            continue
        if fallback_path.is_empty():
            fallback_path = key_text
        var settings: Variant = node_settings[key]
        if settings is Dictionary and settings.has("retarget/bone_map"):
            return key_text
    return fallback_path

func _expected_source_map(clip: String) -> String:
    if clip.contains("/mixamo/"):
        return MIXAMO_MAP
    return KINEMIQ_MAP

func _all_finalized(clips: Array[String]) -> bool:
    var player_cfg := ConfigFile.new()
    if player_cfg.load(PLAYER_SCENE + ".import") != OK:
        return false
    var p_subs: Dictionary = player_cfg.get_value("params", "_subresources", {})
    var p_nodes: Dictionary = p_subs.get("nodes", {})
    var target_ok := false
    for value in p_nodes.values():
        if value is Dictionary:
            var target_map_value: Variant = value.get("retarget/bone_map", null)
            if target_map_value is BoneMap and _resource_path(target_map_value) == PETER_MAP:
                target_ok = true
                break
    if not target_ok:
        return false

    for clip in clips:
        var cfg := ConfigFile.new()
        if cfg.load(clip + ".import") != OK:
            return false
        if cfg.get_value("remap", "importer", "") != "animation_library":
            return false
        var subs: Dictionary = cfg.get_value("params", "_subresources", {})
        var nodes: Dictionary = subs.get("nodes", {})
        var expected_map := _expected_source_map(clip)
        var found := false
        for value in nodes.values():
            if value is Dictionary:
                var source_map_value: Variant = value.get("retarget/bone_map", null)
                if source_map_value is BoneMap and _resource_path(source_map_value) == expected_map:
                    found = true
                    break
        if not found:
            return false
    return true

func _imported_libraries_ready(clips: Array[String]) -> bool:
    _verification_detail = ""
    var player_scene := ResourceLoader.load(PLAYER_SCENE, "", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
    if player_scene == null:
        _verification_detail = "Peter target scene did not load as PackedScene."
        return false
    var player_root := player_scene.instantiate()
    var target_skeleton := player_root.find_child("GeneralSkeleton", true, false) as Skeleton3D
    var target_skeleton_ok := target_skeleton != null and target_skeleton.get_bone_count() > 0
    player_root.free()
    if not target_skeleton_ok:
        _verification_detail = "Peter scene has no populated Skeleton3D named GeneralSkeleton after retarget import."
        return false

    for clip in clips:
        var loaded: Resource = ResourceLoader.load(clip, "", ResourceLoader.CACHE_MODE_REPLACE)
        if not (loaded is AnimationLibrary):
            _verification_detail = "Clip did not import as AnimationLibrary: " + clip
            return false
        var library := loaded as AnimationLibrary
        var names := library.get_animation_list()
        if names.is_empty():
            _verification_detail = "AnimationLibrary contains no animation: " + clip
            return false
        var animation := library.get_animation(names[0])
        if animation == null or animation.get_track_count() == 0:
            _verification_detail = "Animation has no transform tracks: " + clip
            return false
        var has_target_bone_track := false
        for track_index in range(animation.get_track_count()):
            if String(animation.track_get_path(track_index)).contains("GeneralSkeleton:"):
                has_target_bone_track = true
                break
        if not has_target_bone_track:
            _verification_detail = "No track targets GeneralSkeleton; retargeting is missing: " + clip
            return false
    return true

func _prepare_skeleton_import(clips: Array[String]) -> void:
    var changed: Array[String] = []
    var converted_to_bones := 0
    for clip in clips:
        var cfg := ConfigFile.new()
        if cfg.load(clip + ".import") != OK:
            continue
        # The 35 KinemIQ files have no glTF Skin. The other 48 already have a
        # Skeleton3D and must not be converted a second time.
        var current := bool(cfg.get_value("params", "nodes/import_as_skeleton_bones", false))
        var needs_skeleton_bones := current
        var packed := ResourceLoader.load(clip) as PackedScene
        # If a previous broken import already converted this file to an
        # AnimationLibrary, retain its stored skeleton decision. Do not reset it.
        if packed != null:
            var scene_root := packed.instantiate()
            needs_skeleton_bones = _find_skeleton(scene_root) == null
            scene_root.free()
        if current != needs_skeleton_bones:
            cfg.set_value("params", "nodes/import_as_skeleton_bones", needs_skeleton_bones)
            if cfg.save(clip + ".import") == OK:
                changed.append(clip)
        if needs_skeleton_bones:
            converted_to_bones += 1
    _stage = 1
    if not changed.is_empty():
        _busy = true
        _filesystem.reimport_files(PackedStringArray(changed))
        _busy = false
    print("[Player Animation Importer] Skeleton prep complete; %d animation-only rigs use Skeleton3D bones." % converted_to_bones)

func _apply_retarget_and_animation_libraries(clips: Array[String]) -> void:
    var changed: Array[String] = []
    var peter_map := _load_bone_map(PETER_MAP)
    var kinemiq_map := _load_bone_map(KINEMIQ_MAP)
    var mixamo_map := _load_bone_map(MIXAMO_MAP)
    if peter_map == null or kinemiq_map == null or mixamo_map == null:
        return

    # Retarget the player model itself to the exact same humanoid profile.
    var target_cfg_path := PLAYER_SCENE + ".import"
    var target_cfg := ConfigFile.new()
    if target_cfg.load(target_cfg_path) == OK:
        var target_params: Dictionary = target_cfg.get_value("params", "_subresources", {})
        var target_nodes: Dictionary = target_params.get("nodes", {})
        var target_path_key := _find_skeleton_path(target_nodes)
        var target_root: Node = null
        if target_path_key.is_empty():
            var target_scene := ResourceLoader.load(PLAYER_SCENE) as PackedScene
            target_root = target_scene.instantiate() if target_scene != null else null
            if target_root != null:
                var target_skeleton := _find_skeleton(target_root)
                if target_skeleton != null:
                    target_path_key = "PATH:" + str(target_root.get_path_to(target_skeleton))
        if not target_path_key.is_empty():
            target_nodes[target_path_key] = _retarget_settings(peter_map)
            target_params["nodes"] = target_nodes
            target_cfg.set_value("params", "_subresources", target_params)
            target_cfg.set_value("params", "nodes/import_as_skeleton_bones", false)
            if target_cfg.save(target_cfg_path) == OK:
                changed.append(PLAYER_SCENE)
        else:
            push_error("[Player Animation Importer] Cannot identify the Skeleton3D node path in the Peter target scene import config.")
        if target_root != null:
            target_root.free()

    for clip in clips:
        var cfg := ConfigFile.new()
        if cfg.load(clip + ".import") != OK:
            continue
        var params: Dictionary = cfg.get_value("params", "_subresources", {})
        var node_settings: Dictionary = params.get("nodes", {})
        var path_key := _find_skeleton_path(node_settings)
        var root: Node = null

        # Reuse the existing skeleton PATH key even when the clip was already
        # imported as AnimationLibrary by the earlier faulty plugin version.
        # This lets us repair its string-valued BoneMap setting in place.
        if path_key == "":
            var packed := ResourceLoader.load(clip) as PackedScene
            if packed == null:
                push_warning("[Player Animation Importer] Missing source Skeleton3D path in import settings: " + clip)
                continue
            root = packed.instantiate()
            var skeleton := _find_skeleton(root)
            if skeleton == null:
                root.free()
                push_warning("[Player Animation Importer] No Skeleton3D was generated for: " + clip)
                continue
            path_key = "PATH:" + str(root.get_path_to(skeleton))

        var source_map: BoneMap = mixamo_map if clip.contains("/mixamo/") else kinemiq_map
        node_settings[path_key] = _retarget_settings(source_map)
        params["nodes"] = node_settings
        cfg.set_value("params", "_subresources", params)
        # Preserve nodes/import_as_skeleton_bones from the skeleton-prep pass.
        cfg.set_value("params", "animation/import", true)
        cfg.set_value("params", "animation/remove_immutable_tracks", true)
        cfg.set_value("params", "animation/fps", 30)
        cfg.set_value("remap", "importer", "animation_library")
        cfg.set_value("remap", "type", "AnimationLibrary")
        if cfg.save(clip + ".import") == OK:
            changed.append(clip)
        if root != null:
            root.free()

    if changed.size() != EXPECTED_CLIPS + 1:
        push_warning("[Player Animation Importer] Updated %d import configs; expected 84 including the player rig. Review the warnings above." % changed.size())
    _stage = 2
    if not changed.is_empty():
        _busy = true
        _filesystem.reimport_files(PackedStringArray(changed))
        _busy = false
    _verify_frames = 0
    set_process(true)
    print("[Player Animation Importer] Reimport queued for %d resources. Waiting for all 83 libraries and GeneralSkeleton tracks to verify." % changed.size())

func _retarget_settings(map_resource: BoneMap) -> Dictionary:
    return {
        # IMPORTANT: Godot expects a Resource reference here, not a path string.
        "retarget/bone_map": map_resource,
        "retarget/bone_renamer/rename_bones": true,
        "retarget/bone_renamer/unique_node/make_unique": true,
        "retarget/bone_renamer/unique_node/skeleton_name": "GeneralSkeleton",
        "retarget/remove_tracks/unimportant_positions": true,
        "retarget/remove_tracks/unmapped_bones": true,
        "retarget/rest_fixer/retarget_method": 1,
        "retarget/rest_fixer/normalize_position_tracks": true,
        "retarget/rest_fixer/fix_silhouette/enable": false,
    }

func _find_skeleton(node: Node) -> Skeleton3D:
    if node is Skeleton3D:
        return node as Skeleton3D
    for child in node.get_children():
        var result := _find_skeleton(child)
        if result != null:
            return result
    return null
