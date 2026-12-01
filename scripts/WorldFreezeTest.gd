extends Node
class_name WorldFreezeTest

## Godot 4.x mobile world-freeze controller.
## Attach to the root of the gameplay scene, or add as an Autoload.
## Uses SceneTree.paused so physics, timers, animations and scripts pause together.

@export var start_frozen: bool = false
@export var button_text_size: int = 18
@export var button_width: float = 190.0
@export var button_height: float = 62.0
## Optional exact paths relative to this node for the player and camera/UI roots.
@export var always_active_paths: Array[NodePath] = []

var _freeze_active: bool = false
var _tree_was_paused: bool = false
var _saved_process_modes: Dictionary = {}
var _button: Button
var _layer: CanvasLayer


func _ready() -> void:
    # The controller and its touch UI must remain responsive while the tree is paused.
    process_mode = Node.PROCESS_MODE_ALWAYS
    _create_button()
    _set_frozen(start_frozen)


func _create_button() -> void:
    _layer = CanvasLayer.new()
    _layer.name = "WorldFreezeTouchLayer"
    _layer.layer = 100
    _layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(_layer)

    _button = Button.new()
    _button.name = "WorldFreezeTouchButton"
    _button.process_mode = Node.PROCESS_MODE_ALWAYS
    _button.custom_minimum_size = Vector2(button_width, button_height)
    _button.add_theme_font_size_override("font_size", button_text_size)
    _button.focus_mode = Control.FOCUS_NONE
    _button.mouse_filter = Control.MOUSE_FILTER_STOP
    _button.text = "فریز محیط"
    _button.tooltip_text = "توقف یا ادامه فعالیت محیط"

    # Bottom-left corner; offsets account for the button's own size.
    _button.anchor_left = 0.0
    _button.anchor_top = 1.0
    _button.anchor_right = 0.0
    _button.anchor_bottom = 1.0
    _button.offset_left = 20.0
    _button.offset_top = -button_height - 24.0
    _button.offset_right = 20.0 + button_width
    _button.offset_bottom = -24.0
    _button.pressed.connect(_on_button_pressed)
    _layer.add_child(_button)


func _on_button_pressed() -> void:
    _set_frozen(not _freeze_active)


func _set_frozen(enable: bool) -> void:
    if enable == _freeze_active:
        _refresh_button()
        return

    if enable:
        _tree_was_paused = get_tree().paused
        _saved_process_modes.clear()
        _mark_always_active_nodes()
        _freeze_active = true
        get_tree().paused = true
        print("[WorldFreeze] Frozen: SceneTree paused; player/camera/UI kept active.")
    else:
        get_tree().paused = _tree_was_paused
        _restore_process_modes()
        _freeze_active = false
        print("[WorldFreeze] Unfrozen: previous pause state restored.")

    _refresh_button()


func _mark_always_active_nodes() -> void:
    # Explicit paths are the most reliable way to keep the player's controls alive.
    for path in always_active_paths:
        var target := get_node_or_null(path)
        if target is Node:
            _set_subtree_root_always(target)

    # Also detect common player, camera and UI groups/names automatically.
    var scene := get_tree().current_scene
    if scene != null:
        _scan_for_exempt_roots(scene)

    # Always keep this controller and its touch layer alive.
    _set_subtree_root_always(self)
    if is_instance_valid(_layer):
        _set_subtree_root_always(_layer)


func _scan_for_exempt_roots(parent: Node) -> void:
    for child in parent.get_children():
        if _is_always_active_root(child):
            _set_subtree_root_always(child)
        else:
            _scan_for_exempt_roots(child)


func _is_always_active_root(node: Node) -> bool:
    if node.is_in_group("player") or node.is_in_group("camera") or node.is_in_group("ui"):
        return true

    var node_label := String(node.name).to_lower().replace("_", "").replace("-", "")
    return (
        node_label == "player"
        or node_label.begins_with("player")
        or node_label.contains("playercontroller")
        or node_label == "camera"
        or node_label.ends_with("camera")
        or node_label == "hud"
        or node_label.contains("uiroot")
    )


func _set_subtree_root_always(node: Node) -> void:
    var instance_id := node.get_instance_id()
    if not _saved_process_modes.has(instance_id):
        _saved_process_modes[instance_id] = {
            "ref": weakref(node),
            "mode": node.process_mode
        }
    node.process_mode = Node.PROCESS_MODE_ALWAYS


func _restore_process_modes() -> void:
    for saved_value in _saved_process_modes.values():
        var saved: Dictionary = saved_value
        var target := (saved["ref"] as WeakRef).get_ref() as Node
        if is_instance_valid(target):
            target.process_mode = saved["mode"]
    _saved_process_modes.clear()


func _refresh_button() -> void:
    if not is_instance_valid(_button):
        return
    _button.text = "ادامه محیط" if _freeze_active else "فریز محیط"


func is_world_frozen() -> bool:
    return _freeze_active


func _exit_tree() -> void:
    # Avoid leaving the game paused if this controller is removed.
    if _freeze_active and is_inside_tree():
        get_tree().paused = _tree_was_paused
        _restore_process_modes()
