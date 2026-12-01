class_name Human
## Spawns the realistic humans used for the player, NPCs, cops, VIPs and guards.
##
## Backed by a small MODELS catalog (see below) so different Sketchfab/Quaternius
## rigs can be dropped in without touching the spawn call sites. The default
## "ubc" model is Quaternius's "Universal Base Characters" (CC0) — a rigged,
## textured adult body (male / female) on a UE-style skeleton. No mocap clips
## ship with the free pack, so the walk is driven PROCEDURALLY by swinging the
## real skeleton's leg/arm bones (a richer version of the old box-figure swing).
## "vip_suit" and "guard_suit" are CC-BY-4.0 Sketchfab humans (see README credits).
##
## Public API is unchanged so every spawn site keeps working:
##   * build(...) -> Node3D, same as build_model("ubc", ...).
##   * build_model(kind, ...) -> Node3D, origin at the feet, carrying a "skel"
##     meta (the Skeleton3D), a "bonemap" meta (logical -> this rig's real bone
##     name) and a "limbs" marker set (weapon holders attach to armR).
##   * animate(...) swings the bones for walk / idle. Nodes WITHOUT "skel" but
##     WITH box "limbs" (the Iron Man suit) fall back to per-limb rotation.
##     "nathan" is a further special case: it ships a baked mocap walk clip,
##     so animate() hands its calls fully to that AnimationPlayer instead of
##     posing bones itself (see the "anim_player" meta below).

const MALE: PackedScene = preload("res://assets/characters/ubc/male.gltf")
const FEMALE: PackedScene = preload("res://assets/characters/ubc/female.gltf")
const HAIR_MALE: PackedScene = preload("res://assets/characters/ubc/hair_male.gltf")
const HAIR_FEMALE: PackedScene = preload("res://assets/characters/ubc/hair_female.gltf")

const VIP_SUIT_SCENE: PackedScene = preload("res://assets/characters/vip_suit/scene.gltf")
const GUARD_SUIT_SCENE: PackedScene = preload("res://assets/characters/guard_suit/scene.gltf")
const NATHAN_SCENE: PackedScene = preload("res://assets/characters/nathan/scene.gltf")
const PETER_SCENE: PackedScene = preload("res://assets/characters/peter/scene.gltf")
const PLAYER_ANIMATIONS := preload("res://scripts/player_animation_controller.gd")

const HEIGHT_SCALE := 1.05        # raw model ~1.82u tall → ~1.91u
const FACE_OFFSET := 0.0          # model already faces +Z (the game's forward)

# Bring the rest-pose arms down to the sides, skeleton-space rotation about
# _Z (radians). Every rig in MODELS has a different bind pose — "ubc" is a
# full T-pose (arms horizontal), the Sketchfab imports are partial A-poses,
# and "nathan"'s rest pose is already almost hanging — so a single fixed
# angle looks right on one rig and splays the others out to the side. Each
# rig's real angle is instead MEASURED at build time from its own rest pose
# (see _measure_arm_down) and cached per model kind in _ARM_DOWN_CACHE; this
# constant now only serves as the safety fallback when a rig's hand_r/
# upperarm_r bones fail to resolve (see build_model / MODELS.bones).
const ARM_DOWN := 1.45

const _X := Vector3(1, 0, 0)      # skeleton-space left/right axis (limb swing)
const _Y := Vector3(0, 1, 0)      # skeleton-space vertical axis (pelvis/head yaw)
const _Z := Vector3(0, 0, 1)      # skeleton-space forward axis (arms down)

const DEFAULT_KIND := "ubc"

## The character catalog. Each entry:
##   scene         PackedScene to instantiate (null for "ubc", which picks
##                 MALE/FEMALE at build time instead).
##   height_scale  uniform scale so the model reads ~1.9u tall in-game (probed
##                 via each model's AABB — these two imports come in at
##                 non-human raw scales, see the report for the numbers).
##   face_offset   extra rotation.y (radians) so the rig walks toward +Z, this
##                 game's forward. Both Sketchfab imports already face +Z after
##                 their baked-in axis-conversion nodes (verified by comparing
##                 each rig's Left/RightHand rest-pose span against the known-
##                 good "ubc" rig), so both are 0.0 — kept as explicit fields
##                 (not folded into a shared constant) so a future model that
##                 DOES need correcting is a one-line catalog edit, not a code
##                 change.
##   clothed       true = model ships its own suit/skin textures — skip the UBC
##                 skin/shirt tint and hair-mesh swap so the real materials show.
##   bones         logical bone name -> a case-insensitive SUBSTRING to find it
##                 by, since Mixamo / Blender / RPM importers all name bones
##                 differently (and Godot may append de-dupe suffixes on top).
const MODELS := {
	"ubc": {
		"scene": null, "height_scale": HEIGHT_SCALE, "face_offset": FACE_OFFSET, "clothed": false,
		"bones": {
			"thigh_l": "thigh_l", "thigh_r": "thigh_r",
			"upperarm_l": "upperarm_l", "upperarm_r": "upperarm_r", "hand_r": "hand_r",
		},
	},
	# "Indian Man in suit" (Mixamo/RPM rig) — VIPs. Raw AABB probed at 3.316u
	# tall; 1.91 / 3.316 ≈ 0.576. Bone names come through as e.g. "RightArm_039"
	# (importer-appended index suffix) — substrings still land on the base
	# bone because it precedes its own finger children in bone index order.
	"vip_suit": {
		"scene": VIP_SUIT_SCENE, "height_scale": 0.576, "face_offset": 0.0, "clothed": true,
		"bones": {
			"thigh_l": "leftupleg", "thigh_r": "rightupleg",
			"upperarm_l": "leftarm", "upperarm_r": "rightarm", "hand_r": "righthand",
		},
	},
	# "Man Dressed In Suit" (Blender/Rigify rig) — bodyguards. Raw AABB probed
	# at 17.451u tall; 1.91 / 17.451 ≈ 0.1095.
	"guard_suit": {
		"scene": GUARD_SUIT_SCENE, "height_scale": 0.1095, "face_offset": 0.0, "clothed": true,
		"bones": {
			"thigh_l": "thigh.l", "thigh_r": "thigh.r",
			"upperarm_l": "upper_arm.l", "upperarm_r": "upper_arm.r", "hand_r": "hand.r",
		},
	},
	# "Nathan" (Renderpeople free CC-BY, photo-scanned, RP rig) — a realistic
	# casual pedestrian. Model is authored ~186.9u tall; 1.91 / 186.9 ≈ 0.0102.
	# Ships a baked "Take 001" walk clip on an AnimationPlayer — unlike the other
	# three rigs, animate() plays THAT instead of procedurally posing the bones
	# (see the "anim_player" meta in build_model / animate()); the bones/bonemap
	# below are still resolved and used for the weapon-hand marker, sit(), and
	# the idle rest pose. Bone names come through prefixed
	# "rp_nathan_animated_003_walking_*" so match by the distinctive tail:
	# "upperleg_l" lands on upperleg_l_074 (not upperleg_twist_l).
	"nathan": {
		"scene": NATHAN_SCENE, "height_scale": 0.0102, "face_offset": 0.0, "clothed": true,
		"bones": {
			"thigh_l": "upperleg_l", "thigh_r": "upperleg_r",
			"upperarm_l": "upperarm_l", "upperarm_r": "upperarm_r", "hand_r": "hand_r",
		},
	},
	# "Spider-Man Peter Parker (the photographer)" (CC-BY, Unreal-mannequin rig) —
	# a clothed, smart-casual civilian used as the PLAYER model (not in the
	# civilian mix). Skinned-mesh AABB collapses to a bind bbox, so scale is off
	# the skeleton extent instead (~1.846u raw → ~1.9u at 1.03). UE bone names:
	# "thigh_l"/"upperarm_l" land on the real bones, not their *_twist_* children
	# (those read "thigh_twist"/"upperarm_twist" — no "thigh_l"/"upperarm_l"
	# substring). Arm-down is auto-measured from the rest pose like the others.
	"peter": {
		"scene": PETER_SCENE, "height_scale": 1.03, "face_offset": 0.0, "clothed": true,
		# The importer plugin maps this rig to SkeletonProfileHumanoid names.
		"bones": {
			"thigh_l": "LeftUpperLeg", "thigh_r": "RightUpperLeg",
			"upperarm_l": "LeftUpperArm", "upperarm_r": "RightUpperArm", "hand_r": "RightHand",
		},
	},
}

## Civilians pick from this list so the street shows a mix of clothed looks
## instead of one repeated body — weighted so the tinted UBC body (which has
## the widest skin/shirt/pants/hair randomisation) is still the majority, with
## suits sprinkled in as if a few office workers were out and about. Add more
## Sketchfab model ids here (plus a MODELS entry) to widen the mix further.
const CIVILIAN_KINDS := ["ubc", "ubc", "ubc", "nathan", "nathan", "vip_suit", "guard_suit"]


## Same signature as before — the default "civilian" model, tint-driven.
static func build(skin: int, shirt: int, pants := 0x2a2a3a, hair := 0x2a1a08, hat := -1, female := false) -> Node3D:
	return build_model(DEFAULT_KIND, skin, shirt, pants, hair, hat, female)


## The general entry point: `kind` selects a MODELS catalog entry. skin/shirt/
## pants/hair/hat are only used by models with clothed == false (currently
## just "ubc") — clothed models ignore them and show their own baked textures.
# `_pants` stays in the public positional signature for compatibility. The UBC
# source mesh has one combined material, so a separate trouser tint cannot be applied.
static func build_model(kind: String, skin := -1, shirt := -1, _pants := 0x2a2a3a, hair := 0x2a1a08, hat := -1, female := false) -> Node3D:
	var cfg: Dictionary = MODELS.get(kind, MODELS[DEFAULT_KIND])
	var g := Node3D.new()

	var model: Node3D = ((FEMALE if female else MALE) if cfg.scene == null else cfg.scene).instantiate()
	model.scale = Vector3(cfg.height_scale, cfg.height_scale, cfg.height_scale)
	model.rotation.y = cfg.face_offset
	g.add_child(model)

	var sk: Skeleton3D = _find(model, "Skeleton3D")

	if not cfg.clothed:
		# The UBC body is one full-body material, so per-garment tinting isn't
		# possible — blend the SHIRT colour into the body tone instead. Cops read
		# navy, SWAT near-black, guards charcoal, VIPs cream, civilians earthy;
		# a pure skin wash made every faction an identical pale civilian.
		var body := Build.hex(skin).lerp(Build.hex(shirt), 0.5).lerp(Color.WHITE, 0.35)
		_tint(model, body, 0.32, 0.32, 0.32)

		# Hair — a static mesh authored at the head's rest position, so parenting it
		# under the (scaled) model drops it onto the head. Tinted after the body so it
		# takes the hair colour, not the skin tone. A hat colour (uniform headgear —
		# police caps etc.) overrides the hair colour so it reads as a dark cap.
		var hair_node: Node3D = (HAIR_FEMALE if female else HAIR_MALE).instantiate()
		model.add_child(hair_node)
		# Keep the authored rest transform, but bind the hair to the animated head
		# bone below so it follows head turns and the subtle gait sway.
		model.set_meta("secondary_hair_node", hair_node)
		var head_col := Build.hex(hat) if hat >= 0 else Build.hex(hair).lerp(Color.WHITE, 0.25)
		_tint(hair_node, head_col, 0.05, 0.05, 0.05)
	# Clothed models (vip_suit, guard_suit) ship their own suit/skin/hair
	# textures already baked in — nothing to tint.

	# Resolve this rig's real bone names once (substring match, case-insensitive)
	# and cache them on the node so animate()/sit() don't have to re-resolve.
	var bonemap := {}
	if sk != null:
		for logical in cfg.bones:
			var candidates: Array = [String(cfg.bones[logical])]
			if kind == "peter":
				# Depending on whether the editor retarget importer has run, Peter's
				# real GLTF bones are either Humanoid names or these source names.
				var raw_aliases := {
					"thigh_l": "thigh_l", "thigh_r": "thigh_r",
					"upperarm_l": "upperarm_l", "upperarm_r": "upperarm_r",
					"hand_r": "hand_r"}
				if raw_aliases.has(logical):
					candidates.append(raw_aliases[logical])
			var idx := _find_bone_like_any(sk, candidates)
			bonemap[logical] = (sk.get_bone_name(idx) if idx >= 0 else "")

		# Resolve knee and elbow joints for an articulated gait on each rig.
		var joint_names := {
			"ubc": ["calf_l", "calf_r", "lowerarm_l", "lowerarm_r"],
			"peter": ["LeftLowerLeg", "RightLowerLeg", "LeftLowerArm", "RightLowerArm"],
			"vip_suit": ["leftleg", "rightleg", "leftforearm", "rightforearm"],
			"guard_suit": ["shin.l", "shin.r", "forearm.l", "forearm.r"],
			"nathan": ["lowerleg_l", "lowerleg_r", "lowerarm_l", "lowerarm_r"]}
		var logical_joints := ["knee_l", "knee_r", "elbow_l", "elbow_r"]
		var peter_joint_aliases := ["calf_l", "calf_r", "lowerarm_l", "lowerarm_r"]
		for j in 4:
			var joint_candidates: Array = [String(joint_names[kind][j])]
			if kind == "peter":
				joint_candidates.append(peter_joint_aliases[j])
			var joint := _find_bone_like_any(sk, joint_candidates)
			bonemap[logical_joints[j]] = sk.get_bone_name(joint) if joint >= 0 else ""
		# Extra joints are resolved for the PLAYER rig only. NPCs keep the lean
		# four-joint walk pose so the richer hair/cloth gait adds no crowd cost.
		if kind == "peter":
			var player_needles := {
				"pelvis": "Hips", "spine_low": "Spine",
				"spine_mid": "Chest", "spine_high": "UpperChest",
				"spine": "UpperChest", "neck": "Neck",
				"clavicle_l": "LeftShoulder", "clavicle_r": "RightShoulder",
				"hand_l": "LeftHand", "head": "Head",
				"foot_l": "LeftFoot", "foot_r": "RightFoot",
				"toe_l": "LeftToes", "toe_r": "RightToes",
				"hair_root": "hair_510_root", "hem_root": "hem_510_root",
				"bag_a1": "bag_510_a1", "bag_a2": "bag_510_a2"}
			var peter_extra_aliases := {
				"pelvis": "pelvis", "spine_low": "spine_01",
				"spine_mid": "spine_02", "spine_high": "spine_03",
				"spine": "spine_03", "neck": "neck_01",
				"clavicle_l": "clavicle_l", "clavicle_r": "clavicle_r",
				"hand_l": "hand_l", "head": "head",
				"foot_l": "foot_l", "foot_r": "foot_r",
				"toe_l": "ball_l", "toe_r": "ball_r"}
			for logical_name in player_needles:
				var candidates: Array = [String(player_needles[logical_name])]
				if peter_extra_aliases.has(logical_name):
					candidates.append(peter_extra_aliases[logical_name])
				var player_bone := _find_bone_like_any(sk, candidates)
				bonemap[logical_name] = sk.get_bone_name(player_bone) if player_bone >= 0 else ""
			for side in ["l", "r"]:
				var wrist_candidates: Array = ["hand_" + side, "LeftHand" if side == "l" else "RightHand"]
				var wrist_idx := _find_bone_like_any(sk, wrist_candidates)
				bonemap["wrist_" + side] = sk.get_bone_name(wrist_idx) if wrist_idx >= 0 else ""
			for strand in ["a", "b", "c", "d", "e", "f", "g", "h", "i"]:
				for segment in range(1, 5):
					var hair_idx := _find_bone_like(sk, "hair_510_" + strand + str(segment))
					bonemap["hair_" + strand + str(segment)] = sk.get_bone_name(hair_idx) if hair_idx >= 0 else ""
			for side in ["l", "r"]:
				for panel in ["a", "b", "c"]:
					for segment in range(1, 5):
						var hem_idx := _find_bone_like(sk, side + "_hem_510_" + panel + str(segment))
						bonemap["hem_" + side + "_" + panel + str(segment)] = sk.get_bone_name(hem_idx) if hem_idx >= 0 else ""
			for side in ["l", "r"]:
				for digit in ["index", "middle", "ring", "pinky", "thumb"]:
					for segment in range(1, 4):
						var finger_idx := _find_bone_like(sk, digit + "_0" + str(segment) + "_" + side)
						bonemap["finger_" + digit + "_" + side + "_" + str(segment)] = sk.get_bone_name(finger_idx) if finger_idx >= 0 else ""

		# This rig's measured arm-down angle (see _measure_arm_down) — one
		# measurement per KIND, not per instance, since the rest pose baked
		# into the imported scene is identical for every spawn of the same kind.
		if not _ARM_DOWN_CACHE.has(kind):
			_ARM_DOWN_CACHE[kind] = _measure_arm_down(sk, bonemap)
		var arm_down: float = _ARM_DOWN_CACHE[kind]

		_pose_walk(sk, 0.0, 0.0, bonemap, arm_down)      # drop into the idle (arms-down) pose now
		# UBC hair is a separate static mesh. Attach it to the head bone while
		# preserving its imported world transform; otherwise the head moves but
		# the hair appears glued to the character's root.
		if model.has_meta("secondary_hair_node"):
			var hair_node: Node3D = model.get_meta("secondary_hair_node")
			var head_idx := _find_bone_like(sk, "head")
			if head_idx >= 0 and is_instance_valid(hair_node):
				var hair_attach := BoneAttachment3D.new()
				hair_attach.bone_name = sk.get_bone_name(head_idx)
				sk.add_child(hair_attach)
				hair_node.reparent(hair_attach, true)
				bonemap["head"] = sk.get_bone_name(head_idx)
		g.set_meta("skel", sk)
		g.set_meta("bonemap", bonemap)
		g.set_meta("arm_down", arm_down)

		# "nathan" ships a baked mocap walk clip — hand animate() over to it
		# fully (see animate()) instead of procedurally posing its bones, since
		# a real walk cycle reads better than our swing approximation. pause()
		# stops it free-running so seek() alone drives the timeline, in lock
		# step with the game's walk phase; seek(0.0) right away replaces the
		# _pose_walk() idle drop above with the clip's own (already-natural)
		# rest frame, so there's no one-frame flash of the procedural pose.
		if kind == "nathan":
			var ap := _find(model, "AnimationPlayer") as AnimationPlayer
			var clips: PackedStringArray = (ap.get_animation_list() if ap != null else PackedStringArray())
			if ap != null and clips.size() > 0:
				var clip_name: String = clips[0]
				ap.play(clip_name)
				ap.pause()
				ap.seek(0.0, true)
				g.set_meta("anim_player", ap)
				g.set_meta("anim_length", ap.get_animation(clip_name).length)

		# The player uses the full retargeted animation library. NPCs continue to
		# use their original low-cost locomotion path.
		if kind == "peter":
			PLAYER_ANIMATIONS.attach(g, model)

	# Weapon hand — a marker bone-attached to the right hand so a held weapon
	# tracks the hand through the walk cycle. Weapons are modelled pointing +Z
	# with the grip at -Y, so we cancel the hand bone's orientation to make the
	# marker axis-aligned with the character (weapon then points forward).
	var armR := Node3D.new()
	var hand_bone: String = bonemap.get("hand_r", "")
	var hand_idx := (sk.find_bone(hand_bone) if sk != null and hand_bone != "" else -1)
	if sk != null and hand_idx >= 0:
		var hand_basis := sk.get_bone_global_pose(hand_idx).basis.orthonormalized()
		var ba := BoneAttachment3D.new()
		ba.bone_name = hand_bone
		sk.add_child(ba)
		ba.add_child(armR)
		armR.transform = Transform3D(hand_basis.inverse(), Vector3(0.0, 0.0, 0.08))
	else:
		armR.position = Vector3(-0.25, 1.2, 0.15)
		g.add_child(armR)

	# Remaining markers exist only so legacy code (sitting pose pokes, armL
	# holders) keeps working; rotating them has no visible effect on the rig.
	var armL := _marker(g, Vector3(0.25, 1.2, 0.15))
	var legL := _marker(g, Vector3(0.12, 0.95, 0.0))
	var legR := _marker(g, Vector3(-0.12, 0.95, 0.0))
	var headG := _marker(g, Vector3(0.0, 1.6, 0.0))
	g.set_meta("limbs", {"armL": armL, "armR": armR, "legL": legL, "legR": legR, "headG": headG})
	g.set_meta("model_kind", kind)
	return g


static func _marker(parent: Node3D, pos: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	parent.add_child(n)
	return n


## Multiply every material under `node` by `tone` (clamped to per-channel floors
## so it never goes muddy). Used for subtle per-character skin and hair variation.
static func _tint(node: Node3D, tone: Color, rmin: float, gmin: float, bmin: float) -> void:
	var c := Color(clampf(tone.r, rmin, 1.0), clampf(tone.g, gmin, 1.0), clampf(tone.b, bmin, 1.0))
	for mi in _all(node, "MeshInstance3D"):
		var inst := mi as MeshInstance3D
		var surfaces: int = (inst.mesh.get_surface_count() if inst.mesh != null else 0)
		for s in surfaces:
			var base := inst.get_active_material(s)
			if base is StandardMaterial3D:
				var m := (base as StandardMaterial3D).duplicate() as StandardMaterial3D
				m.albedo_color = c
				inst.set_surface_override_material(s, m)


# =====================================================================
# Animation
# =====================================================================
## Walk / idle. Rigged figures swing real bones; the legacy box figure (Iron Man
## suit) still gets per-limb rotation. "nathan" is a further special case (see
## the "anim_player" meta from build_model) — its walk is a baked mocap clip,
## so it's driven by seeking that clip in proportion to `phase` instead of by
## posing bones ourselves.
static func animate(node: Node3D, phase: float, moving: bool, leg_amp := 0.7, arm_amp := 0.49) -> void:
	if node.has_meta("anim_player"):
		var ap: AnimationPlayer = node.get_meta("anim_player")
		if not is_instance_valid(ap):
			return
		# Idle always seeks the same fixed frame (0.0) so it never jitters;
		# while moving, the phase (which the caller drives from the walk
		# cycle, same as the sin(phase) rigs below) maps linearly onto the
		# clip's timeline. seek(..., true) forces an immediate re-pose instead
		# of waiting for the AnimationPlayer's own (paused, so otherwise inert)
		# process step.
		var anim_len: float = node.get_meta("anim_length", 1.0)
		var t: float = (fposmod(phase, TAU) / TAU * anim_len) if moving else 0.0
		ap.seek(t, true)
		return

	if node.has_meta("skel"):
		var sk: Skeleton3D = node.get_meta("skel")
		if not is_instance_valid(sk):
			return
		var bonemap: Dictionary = node.get_meta("bonemap", {})
		var arm_down: float = node.get_meta("arm_down", ARM_DOWN)
		var s: float = (sin(phase) if moving else 0.0)
		_pose_walk(sk, s * leg_amp, s * arm_amp, bonemap, arm_down)
		return

	# ---- Legacy box-figure fallback (the Iron Man suit) ----
	if not node.has_meta("limbs"):
		return
	var lim: Dictionary = node.get_meta("limbs")
	var sw: float = (sin(phase) if moving else 0.0)
	lim.legL.rotation.x = sw * leg_amp
	lim.legR.rotation.x = -sw * leg_amp
	lim.armL.rotation.x = -sw * arm_amp
	lim.armR.rotation.x = sw * arm_amp


## Play one of the retargeted player clips by manifest alias. The old gait remains
## a fallback only when the editor import did not finish successfully.
static func play_player_animation(node: Node3D, clip_alias: String, blend := 0.12, speed := 1.0, one_shot := true, hold_pose_after_finish := false) -> bool:
	return PLAYER_ANIMATIONS.play(node, clip_alias, blend, speed, one_shot, hold_pose_after_finish)


static func release_player_animation_hold(node: Node3D) -> void:
	PLAYER_ANIMATIONS.release_hold_pose(node)


static func player_animation_length(node: Node3D, clip_alias: String, fallback := 1.0) -> float:
	if not PLAYER_ANIMATIONS.is_attached(node):
		return fallback
	var anim_player := node.get_meta("player_anim_player") as AnimationPlayer
	var full_name := "player/" + clip_alias
	if not is_instance_valid(anim_player) or not anim_player.has_animation(full_name):
		return fallback
	var clip := anim_player.get_animation(full_name)
	return maxf(clip.length, 0.05) if clip != null else fallback


static func is_player_animation_current(node: Node3D, clip_alias: String) -> bool:
	if not PLAYER_ANIMATIONS.is_attached(node):
		return false
	var anim_player := node.get_meta("player_anim_player") as AnimationPlayer
	if not is_instance_valid(anim_player):
		return false
	var current := String(anim_player.current_animation)
	var slash := current.rfind("/")
	var current_alias := current.substr(slash + 1) if slash >= 0 else current
	return current_alias == clip_alias


static func cancel_player_animation(node: Node3D, expected_alias := "") -> void:
	if not PLAYER_ANIMATIONS.is_attached(node):
		return
	var anim_player := node.get_meta("player_anim_player") as AnimationPlayer
	if not is_instance_valid(anim_player):
		return
	var current := String(anim_player.current_animation)
	var slash := current.rfind("/")
	var current_alias := current.substr(slash + 1) if slash >= 0 else current
	if expected_alias != "" and current_alias != expected_alias:
		return
	anim_player.stop()
	node.set_meta("player_anim_action_active", false)
	node.set_meta("player_anim_hold_pose", false)
	node.set_meta("player_anim_hold_after_finish", false)
	node.set_meta("player_anim_movement_lock", false)


## Rich procedural gait for the player avatar only. NPCs continue to call
## animate(), which deliberately keeps their cheaper four-joint pose.
## The Peter rig exposes separate hip/knee/ankle/toe, clavicle/elbow/wrist,
## spine, hair-strand and coat-hem joints, so this cycle articulates the whole
## body instead of swinging two rigid arms and legs.
static func animate_player(node: Node3D, phase: float, moving: bool, delta: float, sprint := false) -> void:
	if PLAYER_ANIMATIONS.is_attached(node):
		if bool(node.get_meta("player_anim_hold_pose", false)):
			return
		if bool(node.get_meta("player_anim_action_active", false)):
			return
		var clip := "kiq_idle_relaxed"
		var crouched := bool(node.get_meta("player_crouched", false))
		var airborne := bool(node.get_meta("player_airborne", false))
		var backwards := bool(node.get_meta("player_backward_movement", false))
		var leaning_left := bool(node.get_meta("player_strafing_left", false))
		var formal_walk := bool(node.get_meta("player_formal_walk", false))
		var carrying := bool(node.get_meta("player_carrying", false))
		var blade_equipped := bool(node.get_meta("player_has_blade", false))
		var talking := bool(node.get_meta("player_talking", false))
		var idle_time := float(node.get_meta("player_idle_time", 0.0))
		if bool(node.get_meta("player_sitting", false)):
			clip = "mix_sitting_idle03_loop" if float(node.get_meta("player_sit_duration", 0.0)) > 8.0 else "kiq_idle_sitting"
		elif bool(node.get_meta("player_sleeping", false)):
			return
		elif airborne and bool(node.get_meta("player_falling_fast", false)):
			clip = "mix_move_falling_from_the_air"
		elif airborne:
			clip = "kiq_jump_in_the_air"
		elif blade_equipped and not moving:
			clip = "kiq_idle_with_a_sword"
		elif crouched:
			if moving and backwards:
				clip = "mix_crouch_bwd_r_loop"
			elif moving:
				clip = "kiq_walk_crouched_forwards"
			else:
				clip = "mix_idle_crouching" if idle_time > 3.0 else "kiq_idle_crouching"
		elif moving and carrying:
			clip = "kiq_walk_carrying"
		elif moving and formal_walk and not sprint:
			clip = "kiq_walk_formal"
		elif moving and backwards:
			clip = "mix_jog_bwd_l_loop"
		elif moving and sprint and leaning_left:
			clip = "mix_jog_fwd_leanl_loop"
		elif moving and sprint:
			clip = "kiq_run_sprint"
		elif moving and float(node.get_meta("player_move_speed", 0.0)) > 3.35:
			clip = "kiq_run_jog_forwards"
		elif moving:
			clip = "kiq_walk_forwards"
		elif talking:
			clip = "kiq_idle_talking"
		elif idle_time > 7.0:
			clip = "kiq_idle_arms_folded_waiting"
		if PLAYER_ANIMATIONS.play(node, clip, 0.18, 1.0 if not sprint else 1.05, false):
			return
	if not node.has_meta("skel"):
		return
	var sk: Skeleton3D = node.get_meta("skel")
	if not is_instance_valid(sk):
		return
	var bonemap: Dictionary = node.get_meta("bonemap", {})
	var blend := float(node.get_meta("player_gait_blend", 0.0))
	var dt := clampf(delta, 0.0, 0.05)
	# Track body rotation so the head, hair and loose clothing respond when the
	# player turns, not only when the feet are moving.
	var previous_yaw := float(node.get_meta("player_anim_previous_yaw", node.rotation.y))
	var turn_rate := 0.0
	if node.has_meta("player_anim_previous_yaw") and dt > 0.0001:
		turn_rate = clampf(wrapf(node.rotation.y - previous_yaw, -PI, PI) / dt, -4.0, 4.0)
	node.set_meta("player_anim_previous_yaw", node.rotation.y)
	var idle_clock := float(node.get_meta("player_idle_clock", 0.0)) + dt
	node.set_meta("player_idle_clock", idle_clock)
	# Start briskly, but let the body, hair and loose clothing settle more gently
	# when the player releases the controls.
	blend = move_toward(blend, 1.0 if moving else 0.0, dt * (9.0 if moving else 7.0))
	node.set_meta("player_gait_blend", blend)
	_pose_player_gait(sk, phase, blend, sprint, bonemap,
		float(node.get_meta("arm_down", ARM_DOWN)), dt, node, turn_rate, idle_clock)


## Full-body gait for the player rig. Each major joint is posed from its bind
## pose, while the loose hair, coat hems and bag use damped secondary motion.
## This function is intentionally player-only; NPCs keep the cheaper gait.
static func _pose_player_gait(sk: Skeleton3D, phase: float, blend: float, sprint: bool,
		bonemap: Dictionary, arm_down: float, delta: float, node: Node3D,
		turn_rate: float, idle_clock: float) -> void:
	var secondary_state: Dictionary = node.get_meta("secondary_motion_state", {})
	var idle_weight := 1.0 - blend
	var idle_breath := sin(idle_clock * 1.75) * idle_weight
	var head_turn := _spring_secondary(secondary_state, "head_turn", turn_rate * 0.024, delta, 48.0, 13.0)
	var neck_turn := _spring_secondary(secondary_state, "neck_turn", turn_rate * 0.014, delta, 42.0, 12.0)
	# A complete gait cycle is driven by distance travelled (phase), not by a
	# frame-rate timer. The slightly larger arm counter-swing is intentional: the
	# previous 0.82 multiplier left the player's hands looking almost fixed beside
	# the torso, especially at the camera's normal third-person distance.
	var stride_gain := 1.24 if sprint else 1.0
	var s := sin(phase)
	var c := cos(phase)
	var double_c := cos(phase * 2.0)
	var left_leg := s * 0.52 * stride_gain * blend
	var right_leg := -left_leg
	var knee_gain := 0.88 if sprint else 0.70
	var left_knee := maxf(0.0, sin(phase + 0.38)) * knee_gain * blend
	var right_knee := maxf(0.0, sin(phase + PI + 0.38)) * knee_gain * blend
	# Arms swing opposite their matching legs. Both shoulders and elbows now
	# contribute, so the whole arm visibly travels instead of rotating only at
	# the upper-arm joint.
	var left_arm := -left_leg * 1.04
	var right_arm := -right_leg * 1.04
	var bob := double_c * blend
	var side_sway := s * blend

	# The pelvis leads the stride; the chest counter-rotates to keep the upper
	# body from looking like one rigid block. The head then stabilises against
	# that motion with a small, natural delayed response.
	_pose(sk, bonemap.get("pelvis", ""),
		Quaternion(_Y, side_sway * 0.040) * Quaternion(_X, bob * 0.018) * Quaternion(_Z, c * 0.022 * blend))
	_pose(sk, bonemap.get("spine_low", ""),
		Quaternion(_Y, -side_sway * 0.018) * Quaternion(_X, -bob * 0.024 + idle_breath * 0.008) * Quaternion(_Z, -side_sway * 0.014))
	_pose(sk, bonemap.get("spine_mid", ""),
		Quaternion(_Y, -side_sway * 0.012) * Quaternion(_X, bob * 0.020) * Quaternion(_Z, side_sway * 0.030))
	_pose(sk, bonemap.get("spine_high", ""),
		Quaternion(_X, -bob * 0.012) * Quaternion(_Z, -side_sway * 0.018))
	_pose(sk, bonemap.get("neck", ""),
		Quaternion(_Y, -side_sway * 0.024 + neck_turn) * Quaternion(_X, bob * 0.010 + idle_breath * 0.006) * Quaternion(_Z, -side_sway * 0.020))
	_pose(sk, bonemap.get("head", ""),
		Quaternion(_Y, -side_sway * 0.030 + head_turn + sin(phase * 0.5) * 0.014 * blend)
		* Quaternion(_X, -bob * 0.012 + c * 0.006 * blend + sin(idle_clock * 1.35) * 0.004 * idle_weight)
		* Quaternion(_Z, -side_sway * 0.024 + sin(idle_clock * 1.1) * 0.003 * idle_weight))

	# Leg chain: hip swing, knee flex, ankle recovery and toe push-off. The
	# clothing skinned to these bones follows the stride instead of sliding.
	_pose(sk, bonemap.get("thigh_l", ""), Quaternion(_X, -left_leg))
	_pose(sk, bonemap.get("thigh_r", ""), Quaternion(_X, -right_leg))
	_pose(sk, bonemap.get("knee_l", ""), Quaternion(_X, left_knee))
	_pose(sk, bonemap.get("knee_r", ""), Quaternion(_X, right_knee))
	var left_ankle := -left_leg * 0.30 - left_knee * 0.25 + maxf(0.0, -c) * 0.15 * blend
	var right_ankle := -right_leg * 0.30 - right_knee * 0.25 + maxf(0.0, c) * 0.15 * blend
	_pose(sk, bonemap.get("foot_l", ""), Quaternion(_X, left_ankle))
	_pose(sk, bonemap.get("foot_r", ""), Quaternion(_X, right_ankle))
	_pose(sk, bonemap.get("toe_l", ""), Quaternion(_X, -maxf(0.0, -c) * 0.24 * blend))
	_pose(sk, bonemap.get("toe_r", ""), Quaternion(_X, -maxf(0.0, c) * 0.24 * blend))

	# Arm counter-swing, shoulder follow-through, alternating elbow bend and
	# small wrist/finger corrections give the hands a softer, less mechanical arc.
	_pose(sk, bonemap.get("clavicle_l", ""), Quaternion(_X, left_arm * 0.24) * Quaternion(_Z, side_sway * 0.040))
	_pose(sk, bonemap.get("clavicle_r", ""), Quaternion(_X, right_arm * 0.24) * Quaternion(_Z, -side_sway * 0.040))
	_pose(sk, bonemap.get("upperarm_l", ""), Quaternion(_X, left_arm * 1.10) * Quaternion(_Z, -arm_down))
	_pose(sk, bonemap.get("upperarm_r", ""), Quaternion(_X, right_arm * 1.10) * Quaternion(_Z, arm_down))
	# Keep a visible but relaxed elbow bend throughout the cycle. The flex
	# increases with swing magnitude, rather than appearing on only one half of
	# the stride as in the previous version.
	var left_elbow := -0.16 - absf(left_arm) * 0.42 * blend
	var right_elbow := -0.16 - absf(right_arm) * 0.42 * blend
	_pose(sk, bonemap.get("elbow_l", ""), Quaternion(_X, left_elbow))
	_pose(sk, bonemap.get("elbow_r", ""), Quaternion(_X, right_elbow))
	# Wrists lag slightly behind the forearms, giving the hands a readable arc.
	_pose(sk, bonemap.get("wrist_l", ""), Quaternion(_X, side_sway * 0.075) * Quaternion(_Z, -c * 0.052 * blend))
	_pose(sk, bonemap.get("wrist_r", ""), Quaternion(_X, -side_sway * 0.075) * Quaternion(_Z, c * 0.052 * blend))
	for side in ["l", "r"]:
		var hand_sign := 1.0 if side == "l" else -1.0
		for digit in ["index", "middle", "ring", "pinky"]:
			for segment in range(1, 4):
				var finger_bone: String = bonemap.get("finger_" + digit + "_" + side + "_" + str(segment), "")
				var curl := (0.022 + 0.016 * float(segment)) * blend * (1.0 + 0.22 * sin(phase + hand_sign * 0.35))
				_pose(sk, finger_bone, Quaternion(_X, curl))
		var thumb_bone: String = bonemap.get("finger_thumb_" + side + "_1", "")
		_pose(sk, thumb_bone, Quaternion(_X, -0.032 * blend))

	# Hair: a spring-damped response is calculated independently for every
	# segment. The tips lag behind the roots, so motion travels down the strands
	# rather than rotating the entire hairstyle as a single rigid piece.
	_pose(sk, bonemap.get("hair_root", ""),
		Quaternion(_Z, side_sway * 0.025 + head_turn * 0.12) * Quaternion(_X, bob * 0.010 + idle_breath * 0.004))
	var strands := ["a", "b", "c", "d", "e", "f", "g", "h", "i"]
	for strand_index in strands.size():
		var strand: String = strands[strand_index]
		var strand_phase := float(strand_index) * 0.31
		for segment in range(1, 5):
			var hair_bone: String = bonemap.get("hair_" + strand + str(segment), "")
			if hair_bone == "":
				continue
			var lag := 0.20 + float(segment) * 0.43 + strand_phase
			var amplitude := (0.105 + (0.035 if sprint else 0.0)) / sqrt(float(segment))
			var idle_wisp := sin(idle_clock * 1.25 - strand_phase) * 0.010 * idle_weight
			var target_x := sin(phase - lag) * amplitude * blend + bob * 0.012 / float(segment) + idle_wisp
			var target_z := cos(phase - lag * 0.82) * amplitude * 0.34 * blend + clampf(turn_rate, -4.0, 4.0) * 0.004 + idle_wisp * 0.45
			var hair_x := _spring_secondary(secondary_state, hair_bone + "_x", target_x, delta, 82.0, 15.0)
			var hair_z := _spring_secondary(secondary_state, hair_bone + "_z", target_z, delta, 76.0, 14.0)
			_pose(sk, hair_bone, Quaternion(_X, hair_x) * Quaternion(_Z, hair_z))

	# Coat hems ripple a little later than the torso. The trouser meshes inherit
	# their larger folds from hip/knee/ankle joints above; these chains add only
	# secondary cloth motion and are kept deliberately subtle to avoid clipping.
	_pose(sk, bonemap.get("hem_root", ""), Quaternion(_Z, side_sway * 0.014))
	for side in ["l", "r"]:
		var side_offset := 0.0 if side == "l" else PI
		for panel in ["a", "b", "c"]:
			for segment in range(1, 5):
				var hem_bone: String = bonemap.get("hem_" + side + "_" + panel + str(segment), "")
				if hem_bone == "":
					continue
				var lag := float(segment) * 0.48 + (0.20 if panel == "b" else 0.0)
				var amplitude := (0.058 + (0.024 if sprint else 0.0)) / sqrt(float(segment))
				var target_x := sin(phase - lag + side_offset) * amplitude * blend
				var target_z := cos(phase - lag + side_offset) * amplitude * 0.28 * blend + clampf(turn_rate, -4.0, 4.0) * 0.003
				var hem_x := _spring_secondary(secondary_state, hem_bone + "_x", target_x, delta, 68.0, 13.0)
				var hem_z := _spring_secondary(secondary_state, hem_bone + "_z", target_z, delta, 62.0, 12.0)
				_pose(sk, hem_bone, Quaternion(_X, hem_x) * Quaternion(_Z, hem_z))

	# A shoulder bag reacts to the body's acceleration and then settles after
	# stopping, instead of being locked to the same sine wave as the legs.
	for bag_bone in [str(bonemap.get("bag_a1", "")), str(bonemap.get("bag_a2", ""))]:
		if bag_bone == "":
			continue
		var bag_scale := 0.050 if bag_bone == str(bonemap.get("bag_a1", "")) else 0.036
		var bag_target := sin(phase - (0.55 if bag_scale > 0.04 else 0.95)) * bag_scale * blend
		var bag_angle := _spring_secondary(secondary_state, bag_bone + "_z", bag_target, delta, 48.0, 10.0)
		_pose(sk, bag_bone, Quaternion(_Z, bag_angle))
	node.set_meta("secondary_motion_state", secondary_state)


## Damped spring used for loose hair, hems and accessories. The stored state is
## per character and per bone, so every strand can trail with its own phase.
static func _spring_secondary(state: Dictionary, key: String, target: float,
		delta: float, stiffness: float, damping: float) -> float:
	var position_value := float(state.get(key + "_position", 0.0))
	var velocity_value := float(state.get(key + "_velocity", 0.0))
	var dt := clampf(delta, 0.0, 0.05)
	if dt > 0.0:
		velocity_value += (target - position_value) * stiffness * dt
		velocity_value *= exp(-damping * dt)
		position_value += velocity_value * dt
	position_value = clampf(position_value, -0.30, 0.30)
	state[key + "_position"] = position_value
	state[key + "_velocity"] = velocity_value
	return position_value


## Seated riding pose for the rigged figure — thighs tucked forward to the
## pegs, arms reaching the handlebars. Same bones as the walk cycle, so the
## next animate() call recovers the standing pose. The bone-attached weapon
## marker (armR) is deliberately untouched.
static func sit(node: Node3D) -> void:
	if PLAYER_ANIMATIONS.play(node, "mix_action_driving", 0.14, 1.0, false):
		return
	if not node.has_meta("skel"):
		return
	var sk: Skeleton3D = node.get_meta("skel")
	if not is_instance_valid(sk):
		return
	var bm: Dictionary = node.get_meta("bonemap", {})
	var arm_down: float = node.get_meta("arm_down", ARM_DOWN)
	_pose(sk, bm.get("thigh_r", "thigh_r"), Quaternion(_X, 0.95))
	_pose(sk, bm.get("thigh_l", "thigh_l"), Quaternion(_X, 0.95))
	_pose(sk, bm.get("upperarm_r", "upperarm_r"), Quaternion(_X, -1.05) * Quaternion(_Z, arm_down))
	_pose(sk, bm.get("upperarm_l", "upperarm_l"), Quaternion(_X, -1.05) * Quaternion(_Z, -arm_down))


## Pose the four swing bones: legs swing fore/aft about X; arms hang down (about
## Z) and swing opposite the legs about X. `bonemap` resolves the logical
## thigh_l/thigh_r/upperarm_l/upperarm_r names to this rig's real bone names
## (see build_model) — an empty string is a bone that didn't resolve, and
## _pose() below no-ops on it, so that joint just holds its rest pose instead
## of erroring (a per-joint idle fallback for a partially-mappable rig).
static func _pose_walk(sk: Skeleton3D, leg: float, arm: float, bonemap: Dictionary, arm_down := ARM_DOWN) -> void:
	# Swing leg bends during recovery; stance leg stays nearly straight.
	_pose(sk, bonemap.get("knee_r", ""), Quaternion(_X, maxf(0.0, leg) * 1.32))
	_pose(sk, bonemap.get("knee_l", ""), Quaternion(_X, maxf(0.0, -leg) * 1.32))
	# Elbows flex alternately with the opposing arm swing instead of holding
	# one identical, rigid bend on both sides.
	var elbow_r := -0.08 - maxf(0.0, arm) * 0.30
	var elbow_l := -0.08 - maxf(0.0, -arm) * 0.30
	_pose(sk, bonemap.get("elbow_r", ""), Quaternion(_X, elbow_r))
	_pose(sk, bonemap.get("elbow_l", ""), Quaternion(_X, elbow_l))
	_pose(sk, bonemap.get("thigh_r", "thigh_r"), Quaternion(_X, -leg))
	_pose(sk, bonemap.get("thigh_l", "thigh_l"), Quaternion(_X, leg))
	_pose(sk, bonemap.get("upperarm_r", "upperarm_r"), Quaternion(_X, arm * 1.12) * Quaternion(_Z, arm_down))
	_pose(sk, bonemap.get("upperarm_l", "upperarm_l"), Quaternion(_X, -arm * 1.12) * Quaternion(_Z, -arm_down))
	# The torso subtly follows the hips while the shoulders counter-rotate,
	# keeping the chest from looking like a rigid block during each stride.
	# Secondary motion: torso/shoulders counter-rotate against the hips;
	# the skinned jacket and shirt inherit this movement from their bones.
	_pose(sk, bonemap.get("spine", ""), Quaternion(_Z, -arm * 0.085) * Quaternion(_X, absf(leg) * 0.055))
	_pose(sk, bonemap.get("neck", ""), Quaternion(_Z, arm * 0.045) * Quaternion(_X, leg * 0.025))


## Apply a skeleton-space rotation `qc` to a bone, on top of its rest pose, by
## converting through the (un-animated) parent's basis. Robust to whatever the
## bone's own local axes happen to be.
##
## The bone index, parent rotation and rest rotation are all constant for a
## given skeleton (the parents are never animated), so they're cached on the
## skeleton after the first lookup — find_bone() is a linear name scan and
## get_bone_global_pose() forces a full dirty-pose recompute, which at 40+
## animated NPCs × 4 bones per frame was a real frame-time cost.
static func _pose(sk: Skeleton3D, bone: String, qc: Quaternion) -> void:
	var cache: Dictionary
	if sk.has_meta("pose_cache"):
		cache = sk.get_meta("pose_cache")
	else:
		cache = {}
		sk.set_meta("pose_cache", cache)
	var e: Dictionary = cache.get(bone, {})
	if e.is_empty():
		var idx := (sk.find_bone(bone) if bone != "" else -1)
		if idx < 0:
			cache[bone] = {"idx": -1}
			return
		var p := sk.get_bone_parent(idx)
		e = {
			"idx": idx,
			"pb": sk.get_bone_global_rest(p).basis.get_rotation_quaternion() if p >= 0 else Quaternion.IDENTITY,
			"rest": sk.get_bone_rest(idx).basis.get_rotation_quaternion(),
		}
		cache[bone] = e
	if e.idx < 0:
		return
	var pb: Quaternion = e.pb
	sk.set_bone_pose_rotation(e.idx, pb.inverse() * qc * pb * e.rest)


## One measured arm-down angle (radians) per MODELS kind — see
## _measure_arm_down. Keyed by kind string rather than by Skeleton3D instance
## since every spawn of the same kind shares the same imported rest pose.
static var _ARM_DOWN_CACHE: Dictionary = {}


## Measure how far this rig's right upper-arm must rotate about the skeleton-
## space _Z axis to bring its REST-pose hand from wherever the bind pose left
## it (fully horizontal T-pose, partially-down A-pose, or "nathan"'s
## already-mostly-down baked-clip rest) to hanging straight down.
##
## Works in rest-pose WORLD space rather than any bone's local axes: the
## vector from the upperarm bone to the hand bone (both read via
## get_bone_global_rest, i.e. before any pose is applied) lives in the
## skeleton's own space no matter how each importer (Quaternius / Mixamo /
## Blender-Rigify / Renderpeople) authored that bone's local orientation. The
## hand rides passively on the end of the (as-yet unrotated) forearm/hand
## chain, so rotating that vector's X/Y (skeleton left-right vs up-down)
## component onto straight down — leaving Z (forward/back lean) alone — is
## exactly the correction _pose_walk needs to apply to the upperarm bone
## itself. _pose() already applies qc through the parent's basis, so this
## angle is correct for _pose_walk / sit() regardless of the bone's own local
## axis quirks.
##
## Falls back to the ubc-tuned ARM_DOWN constant if this rig doesn't resolve
## a hand_r/upperarm_r pair to measure (or they land on the same point).
static func _measure_arm_down(sk: Skeleton3D, bonemap: Dictionary) -> float:
	var ua_name: String = bonemap.get("upperarm_r", "")
	var hand_name: String = bonemap.get("hand_r", "")
	var ua_idx := (sk.find_bone(ua_name) if ua_name != "" else -1)
	var hand_idx := (sk.find_bone(hand_name) if hand_name != "" else -1)
	if ua_idx < 0 or hand_idx < 0:
		return ARM_DOWN
	var v: Vector3 = sk.get_bone_global_rest(hand_idx).origin - sk.get_bone_global_rest(ua_idx).origin
	if Vector2(v.x, v.y).length() < 0.001:
		return ARM_DOWN
	var current_angle := atan2(v.y, v.x)
	return wrapf(-PI * 0.5 - current_angle, -PI, PI)


# =====================================================================
# Helpers
# =====================================================================
static func _find(n: Node, cls: String) -> Node:
	if n.get_class() == cls:
		return n
	for c in n.get_children():
		var r := _find(c, cls)
		if r != null:
			return r
	return null


static func _all(n: Node, cls: String, acc: Array = []) -> Array:
	if n.get_class() == cls:
		acc.append(n)
	for c in n.get_children():
		_all(c, cls, acc)
	return acc


## Find a bone by a case-insensitive substring match against its name — the
## needed workaround since Mixamo / Blender / RPM importers each name bones
## differently, and Godot's glTF importer appends de-dupe suffixes on top
## (e.g. "RightArm_039"). Scans in bone-index order, so a base bone (added
## before its finger/toe children in the source rig) wins over any accidental
## substring hit in a longer descendant name.
static func _find_bone_like(sk: Skeleton3D, needle: String) -> int:
	var n := needle.to_lower()
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).to_lower().contains(n):
			return i
	return -1


## Try several known aliases for the same logical joint. This keeps the player
## gait alive both before and after Godot's humanoid retarget import renames bones.
static func _find_bone_like_any(sk: Skeleton3D, needles: Array) -> int:
	for needle in needles:
		var idx := _find_bone_like(sk, String(needle))
		if idx >= 0:
			return idx
	return -1
