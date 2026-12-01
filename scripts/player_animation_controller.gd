extends RefCounted
## Loads the animation clips retargeted by the editor importer into one player library.
## The library is attached to the main Peter avatar only; NPC rigs retain their light procedural locomotion.

const CLIP_PATHS: Dictionary = {
    "kiq_action_dance": "res://assets/characters/player_animations/kinemiq/Action_dance.glb",
    "kiq_action_interact": "res://assets/characters/player_animations/kinemiq/Action_interact.glb",
    "kiq_action_pick_up_from_a_table": "res://assets/characters/player_animations/kinemiq/Action_pick_up_from_a_table.glb",
    "kiq_action_sit_down": "res://assets/characters/player_animations/kinemiq/Action_sit_down.glb",
    "kiq_action_stand_up_from_sitting": "res://assets/characters/player_animations/kinemiq/Action_stand_up_from_sitting.glb",
    "kiq_block_with_the_sword": "res://assets/characters/player_animations/kinemiq/Block_with_the_sword.glb",
    "kiq_death_fall_backwards": "res://assets/characters/player_animations/kinemiq/Death_fall_backwards.glb",
    "kiq_dodge_roll": "res://assets/characters/player_animations/kinemiq/Dodge_roll.glb",
    "kiq_hit_knockback": "res://assets/characters/player_animations/kinemiq/Hit_knockback.glb",
    "kiq_hit_to_the_chest": "res://assets/characters/player_animations/kinemiq/Hit_to_the_chest.glb",
    "kiq_hit_to_the_head": "res://assets/characters/player_animations/kinemiq/Hit_to_the_head.glb",
    "kiq_idle_arms_folded_waiting": "res://assets/characters/player_animations/kinemiq/Idle_arms_folded_waiting.glb",
    "kiq_idle_crouching": "res://assets/characters/player_animations/kinemiq/Idle_crouching.glb",
    "kiq_idle_relaxed": "res://assets/characters/player_animations/kinemiq/Idle_relaxed.glb",
    "kiq_idle_sitting": "res://assets/characters/player_animations/kinemiq/Idle_sitting.glb",
    "kiq_idle_talking": "res://assets/characters/player_animations/kinemiq/Idle_talking.glb",
    "kiq_idle_with_a_sword": "res://assets/characters/player_animations/kinemiq/Idle_with_a_sword.glb",
    "kiq_idle_zombie": "res://assets/characters/player_animations/kinemiq/Idle_zombie.glb",
    "kiq_jump_in_the_air": "res://assets/characters/player_animations/kinemiq/Jump_in_the_air.glb",
    "kiq_jump_landing": "res://assets/characters/player_animations/kinemiq/Jump_landing.glb",
    "kiq_jump_take_off": "res://assets/characters/player_animations/kinemiq/Jump_take_off.glb",
    "kiq_move_climb_up_1_m": "res://assets/characters/player_animations/kinemiq/Move_climb_up_1_m.glb",
    "kiq_move_get_up_from_the_ground": "res://assets/characters/player_animations/kinemiq/Move_get_up_from_the_ground.glb",
    "kiq_punch_cross_right_2": "res://assets/characters/player_animations/kinemiq/Punch_cross_right_2.glb",
    "kiq_punch_hook_right_2": "res://assets/characters/player_animations/kinemiq/Punch_hook_right_2.glb",
    "kiq_punch_jab_left_2": "res://assets/characters/player_animations/kinemiq/Punch_jab_left_2.glb",
    "kiq_run_jog_forwards": "res://assets/characters/player_animations/kinemiq/Run_jog_forwards.glb",
    "kiq_run_sprint": "res://assets/characters/player_animations/kinemiq/Run_sprint.glb",
    "kiq_strike_zombie_scratch": "res://assets/characters/player_animations/kinemiq/Strike_zombie_scratch.glb",
    "kiq_sword_slash": "res://assets/characters/player_animations/kinemiq/Sword_slash.glb",
    "kiq_walk_carrying": "res://assets/characters/player_animations/kinemiq/Walk_carrying.glb",
    "kiq_walk_crouched_forwards": "res://assets/characters/player_animations/kinemiq/Walk_crouched_forwards.glb",
    "kiq_walk_formal": "res://assets/characters/player_animations/kinemiq/Walk_formal.glb",
    "kiq_walk_forwards": "res://assets/characters/player_animations/kinemiq/Walk_forwards.glb",
    "kiq_walk_zombie_forwards": "res://assets/characters/player_animations/kinemiq/Walk_zombie_forwards.glb",
    "kiqroot_punch_cross_right_2": "res://assets/characters/player_animations/kinemiq_root/Punch_-_cross_right_2.glb",
    "mix_action_driving": "res://assets/characters/player_animations/mixamo/Action_-_driving_mixamo.glb",
    "mix_action_fixing_kneeling": "res://assets/characters/player_animations/mixamo/Action_-_fixing_kneeling_mixamo.glb",
    "mix_action_reeling_in": "res://assets/characters/player_animations/mixamo/Action_-_reeling_in_mixamo.glb",
    "mix_action_stand_up_from_sitting": "res://assets/characters/player_animations/mixamo/Action_-_stand_up_from_sitting_mixamo.glb",
    "mix_action_walk_and_bow": "res://assets/characters/player_animations/mixamo/Action_-_walk_and_bow_mixamo.glb",
    "mix_counter_enter": "res://assets/characters/player_animations/mixamo/Counter_Enter_mixamo.glb",
    "mix_crawl_exit": "res://assets/characters/player_animations/mixamo/Crawl_Exit_mixamo.glb",
    "mix_crouch_bwd_r_loop": "res://assets/characters/player_animations/mixamo/Crouch_Bwd_R_Loop_mixamo.glb",
    "mix_death_fall_backwards": "res://assets/characters/player_animations/mixamo/Death_-_fall_backwards_mixamo.glb",
    "mix_dodge_roll": "res://assets/characters/player_animations/mixamo/Dodge_-_roll_mixamo.gltf",
    "mix_hit_knockback": "res://assets/characters/player_animations/mixamo/Hit_-_knockback_mixamo.glb",
    "mix_hit_landing_impact": "res://assets/characters/player_animations/mixamo/Hit_-_landing_impact_mixamo.glb",
    "mix_hit_shoulder_l": "res://assets/characters/player_animations/mixamo/Hit_Shoulder_L_mixamo.glb",
    "mix_idle_crouching": "res://assets/characters/player_animations/mixamo/Idle_-_crouching_mixamo.glb",
    "mix_jog_bwd_l_loop": "res://assets/characters/player_animations/mixamo/Jog_Bwd_L_Loop_mixamo.glb",
    "mix_jog_fwd_leanl_loop": "res://assets/characters/player_animations/mixamo/Jog_Fwd_LeanL_Loop_mixamo.glb",
    "mix_jump_ninja_landing": "res://assets/characters/player_animations/mixamo/Jump_-_ninja_landing_mixamo.glb",
    "mix_kick_crescent_right": "res://assets/characters/player_animations/mixamo/Kick_-_crescent_right_mixamo.glb",
    "mix_kick_roundhouse_right": "res://assets/characters/player_animations/mixamo/Kick_-_roundhouse_right_mixamo.glb",
    "mix_kick_spinning_back_kick": "res://assets/characters/player_animations/mixamo/Kick_-_spinning_back_kick_mixamo.glb",
    "mix_kick_spinning_crescent_left": "res://assets/characters/player_animations/mixamo/Kick_-_spinning_crescent_left_mixamo.glb",
    "mix_move_climb_up_1_m": "res://assets/characters/player_animations/mixamo/Move_-_climb_up_1_m_mixamo.glb",
    "mix_move_crawl_backwards": "res://assets/characters/player_animations/mixamo/Move_-_crawl_backwards_mixamo.glb",
    "mix_move_crouch_to_lie_down": "res://assets/characters/player_animations/mixamo/Move_-_crouch_to_lie_down_mixamo.glb",
    "mix_move_falling_from_the_air": "res://assets/characters/player_animations/mixamo/Move_-_falling_from_the_air_mixamo.glb",
    "mix_move_get_off_a_wall_2_m": "res://assets/characters/player_animations/mixamo/Move_-_get_off_a_wall_2_m_mixamo.glb",
    "mix_move_get_up_from_lying_female": "res://assets/characters/player_animations/mixamo/Move_-_get_up_from_lying_female_mixamo.glb",
    "mix_move_kip_up_from_the_ground": "res://assets/characters/player_animations/mixamo/Move_-_kip-up_from_the_ground_mixamo.glb",
    "mix_move_step_up": "res://assets/characters/player_animations/mixamo/Move_-_step_up_mixamo.glb",
    "mix_move_vault": "res://assets/characters/player_animations/mixamo/Move_-_vault_mixamo.glb",
    "mix_punch_combo_of_punches_and_kicks": "res://assets/characters/player_animations/mixamo/Punch_-_combo_of_punches_and_kicks_mixamo.glb",
    "mix_punch_cross_right": "res://assets/characters/player_animations/mixamo/Punch_-_cross_right_mixamo.glb",
    "mix_punch_hook_left": "res://assets/characters/player_animations/mixamo/Punch_-_hook_left_mixamo.glb",
    "mix_punch_hook_right": "res://assets/characters/player_animations/mixamo/Punch_-_hook_right_mixamo.glb",
    "mix_punch_jab_right": "res://assets/characters/player_animations/mixamo/Punch_-_jab_right_mixamo.glb",
    "mix_punch_uppercut_right": "res://assets/characters/player_animations/mixamo/Punch_-_uppercut_right_mixamo.glb",
    "mix_recovery_after_light_slash_a": "res://assets/characters/player_animations/mixamo/Recovery_-_after_light_slash_A_mixamo.glb",
    "mix_recovery_after_slash_b": "res://assets/characters/player_animations/mixamo/Recovery_-_after_slash_B_mixamo.glb",
    "mix_recovery_after_the_knee": "res://assets/characters/player_animations/mixamo/Recovery_-_after_the_knee_mixamo.glb",
    "mix_sitting_idle03_loop": "res://assets/characters/player_animations/mixamo/Sitting_Idle03_Loop_mixamo.glb",
    "mix_sword_aerial_combo": "res://assets/characters/player_animations/mixamo/Sword_-_aerial_combo_mixamo.glb",
    "mix_sword_heavy_combo": "res://assets/characters/player_animations/mixamo/Sword_-_heavy_combo_mixamo.glb",
    "mix_sword_heavy_slash_a": "res://assets/characters/player_animations/mixamo/Sword_-_heavy_slash_A_mixamo.glb",
    "mix_sword_heavy_slash_c": "res://assets/characters/player_animations/mixamo/Sword_-_heavy_slash_C_mixamo.glb",
    "mix_sword_light_slash_b": "res://assets/characters/player_animations/mixamo/Sword_-_light_slash_B_mixamo.glb",
    "mix_sword_light_slash_c": "res://assets/characters/player_animations/mixamo/Sword_-_light_slash_C_mixamo.glb",
    "mix_sword_light_slash_d": "res://assets/characters/player_animations/mixamo/Sword_-_light_slash_D_mixamo.glb",
}

const LOOP_CLIPS := {
    "kiq_idle_relaxed": true,
    "kiq_walk_forwards": true,
    "kiq_run_jog_forwards": true,
    "kiq_run_sprint": true,
    "kiq_idle_crouching": true,
    "kiq_walk_crouched_forwards": true,
    "kiq_jump_in_the_air": true,
    "mix_action_driving": true,
    "mix_idle_crouching": true,
    "mix_crouch_bwd_r_loop": true,
    "mix_jog_bwd_l_loop": true,
    "mix_jog_fwd_leanl_loop": true,
    "kiq_idle_sitting": true,
    "mix_sitting_idle03_loop": true,
    "kiq_idle_talking": true,
    "kiq_idle_arms_folded_waiting": true,
    "kiq_idle_with_a_sword": true,
    "kiq_idle_zombie": true,
    "kiq_walk_zombie_forwards": true,
    "kiq_walk_carrying": true,
    "kiq_walk_formal": true,
    "mix_move_falling_from_the_air": true,
    "mix_move_crawl_backwards": true,
}

const FINISH_NEXT := {
    # Natural action chains: transitions finish into a stable pose or recovery.
    "kiq_action_sit_down": "kiq_idle_sitting",
    "mix_sword_light_slash_b": "mix_recovery_after_light_slash_a",
    "mix_sword_light_slash_c": "mix_recovery_after_light_slash_a",
    "mix_sword_light_slash_d": "mix_recovery_after_light_slash_a",
    "kiq_sword_slash": "mix_recovery_after_light_slash_a",
    "mix_sword_heavy_slash_a": "mix_recovery_after_slash_b",
    "mix_sword_heavy_slash_c": "mix_recovery_after_slash_b",
    "mix_sword_heavy_combo": "mix_recovery_after_slash_b",
    "mix_sword_aerial_combo": "mix_recovery_after_slash_b",
    "mix_hit_landing_impact": "kiq_move_get_up_from_the_ground",
}

static func attach(wrapper: Node3D, model_root: Node3D) -> int:
    if wrapper == null or model_root == null:
        push_error("Player animations: attach received a null wrapper or model root.")
        return 0

    # Retargeted Godot clips normally point to a unique node named
    # GeneralSkeleton. Some project/importer versions preserve the model's
    # original Skeleton3D node name, so resolve the real rig and rewrite paths
    # below instead of making the animation system depend on one node name.
    var target_skeleton := _find_skeleton(model_root)
    if target_skeleton == null or target_skeleton.get_bone_count() == 0:
        push_error("Player animations: Peter model has no populated Skeleton3D; procedural gait fallback will remain active.")
        return 0
    var target_skeleton_path := String(model_root.get_path_to(target_skeleton))

    var player := AnimationPlayer.new()
    player.name = "PlayerAnimationPlayer"
    player.root_node = NodePath("..")
    player.playback_default_blend_time = 0.18
    player.process_mode = Node.PROCESS_MODE_ALWAYS

    var library := AnimationLibrary.new()
    var loaded := 0
    var failed: Array[String] = []
    var total_tracks := 0
    for alias_variant in CLIP_PATHS.keys():
        var alias := String(alias_variant)
        var path: String = String(CLIP_PATHS[alias_variant])
        var resource: Resource = ResourceLoader.load(path)
        if resource == null:
            failed.append(alias + ": ResourceLoader returned null")
            continue
        if not (resource is AnimationLibrary):
            failed.append(alias + ": expected AnimationLibrary, got " + resource.get_class())
            continue

        var source_library := resource as AnimationLibrary
        var source_names := source_library.get_animation_list()
        if source_names.is_empty():
            failed.append(alias + ": AnimationLibrary has no clips")
            continue
        var source_animation := source_library.get_animation(source_names[0])
        if source_animation == null or source_animation.get_track_count() == 0:
            failed.append(alias + ": animation has no tracks")
            continue

        var animation := source_animation.duplicate() as Animation
        if animation == null:
            failed.append(alias + ": animation duplicate failed")
            continue

        # Bind the retargeted bone tracks to the actual target Skeleton3D path.
        # The editor importer uses the unique name GeneralSkeleton; at runtime
        # the model scene can retain another node name, depending on Godot version.
        var target_bone_tracks := 0
        for track_index in range(animation.get_track_count()):
            var track_path := String(animation.track_get_path(track_index))
            var separator := track_path.find(":")
            if separator < 0:
                continue
            var track_node_path := track_path.substr(0, separator)
            var track_sub_path := track_path.substr(separator)
            var resolves_to_target := track_node_path.contains("GeneralSkeleton")
            if not resolves_to_target:
                var track_node := model_root.get_node_or_null(NodePath(track_node_path))
                resolves_to_target = track_node == target_skeleton
            if resolves_to_target:
                animation.track_set_path(track_index, NodePath(target_skeleton_path + track_sub_path))
                target_bone_tracks += 1
        if target_bone_tracks == 0:
            failed.append(alias + ": no tracks bound to the Peter target Skeleton3D")
            continue

        if LOOP_CLIPS.has(alias):
            animation.loop_mode = Animation.LOOP_LINEAR
        var add_error := library.add_animation(StringName(alias), animation)
        if add_error != OK:
            failed.append(alias + ": add_animation failed with error " + str(add_error))
            continue
        loaded += 1
        total_tracks += animation.get_track_count()

    # Do not discard the entire locomotion set because one optional action
    # failed to import. The old all-or-nothing gate made a single bad GLB remove
    # walking, running, and idle together. Require only the two base locomotion
    # clips; missing optional clips fall back to the procedural Peter gait.
    var missing_core: Array[String] = []
    for required_alias in ["kiq_idle_relaxed", "kiq_walk_forwards"]:
        if not library.has_animation(StringName(required_alias)):
            missing_core.append(required_alias)
    if not missing_core.is_empty():
        player.free()
        push_warning("Player animations: base clips unavailable (%s); procedural gait fallback is active. Imported %d/%d clips." % [", ".join(missing_core), loaded, CLIP_PATHS.size()])
        return 0

    player.add_animation_library("player", library)
    model_root.add_child(player)
    wrapper.set_meta("player_anim_player", player)
    wrapper.set_meta("player_anim_count", loaded)
    wrapper.set_meta("player_anim_track_count", total_tracks)
    wrapper.set_meta("player_anim_import_error_count", failed.size())
    wrapper.set_meta("player_anim_action_active", false)
    wrapper.set_meta("player_anim_hold_pose", false)
    wrapper.set_meta("player_anim_hold_after_finish", false)
    wrapper.set_meta("player_anim_movement_lock", false)
    player.animation_finished.connect(func(animation_name: StringName) -> void:
        if not is_instance_valid(wrapper):
            return
        var finished_alias := String(animation_name)
        var library_separator := finished_alias.rfind("/")
        if library_separator >= 0:
            finished_alias = finished_alias.substr(library_separator + 1)
        if bool(wrapper.get_meta("player_anim_hold_after_finish", false)):
            wrapper.set_meta("player_anim_hold_after_finish", false)
            wrapper.set_meta("player_anim_hold_pose", true)
            wrapper.set_meta("player_anim_action_active", false)
            return
        if FINISH_NEXT.has(finished_alias):
            var next_alias: String = FINISH_NEXT[finished_alias]
            var next_full := "player/" + next_alias
            if player.has_animation(next_full):
                wrapper.set_meta("player_anim_action_active", finished_alias != "kiq_action_sit_down")
                player.play(next_full, 0.12)
                return
        wrapper.set_meta("player_anim_action_active", false)
        wrapper.set_meta("player_anim_movement_lock", false)
    )

    print("Player animations: %d/%d clips attached; %d tracks; target skeleton=%s; %d clips skipped." % [loaded, CLIP_PATHS.size(), total_tracks, target_skeleton_path, failed.size()])
    return loaded

static func _find_skeleton(node: Node) -> Skeleton3D:
    if node is Skeleton3D:
        return node as Skeleton3D
    for child in node.get_children():
        var found := _find_skeleton(child)
        if found != null:
            return found
    return null


static func is_attached(node: Node3D) -> bool:
    return node != null and node.has_meta("player_anim_player") and is_instance_valid(node.get_meta("player_anim_player"))


static func play(node: Node3D, alias: String, blend := 0.16, speed := 1.0, one_shot := true, hold_pose_after_finish := false) -> bool:
    if not is_attached(node):
        return false
    var player := node.get_meta("player_anim_player") as AnimationPlayer
    var full_name := "player/" + alias
    if not player.has_animation(full_name):
        return false
    node.set_meta("player_anim_action_active", one_shot)
    node.set_meta("player_anim_hold_pose", false)
    node.set_meta("player_anim_hold_after_finish", hold_pose_after_finish)
    player.speed_scale = 1.0
    if player.current_animation != StringName(full_name) or not player.is_playing():
        player.play(full_name, blend, speed)
    else:
        player.speed_scale = speed
    return true


static func release_hold_pose(node: Node3D) -> void:
    if node == null:
        return
    node.set_meta("player_anim_hold_pose", false)
    node.set_meta("player_anim_hold_after_finish", false)
    node.set_meta("player_anim_action_active", false)


static func has_clip(node: Node3D, alias: String) -> bool:
    if not is_attached(node):
        return false
    var player := node.get_meta("player_anim_player") as AnimationPlayer
    return player.has_animation("player/" + alias)
