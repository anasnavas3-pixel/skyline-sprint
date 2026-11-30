extends CharacterBody3D
class_name SkylinePlayer

signal fell

@export var walk_speed := 7.0
@export var sprint_speed := 10.5
@export var jump_velocity := 8.5
@export var gravity := 22.0

const CHARACTER_SCENE: PackedScene = preload("res://assets/character/player.glb")
const ANIMATION_FILES := {
    "Idle": "res://assets/character/animations/Idle_relaxed.glb",
    "Walk": "res://assets/character/animations/Walk_forwards.glb",
    "Run": "res://assets/character/animations/Run_sprint.glb",
    "JumpStart": "res://assets/character/animations/Jump_take_off.glb",
    "JumpAir": "res://assets/character/animations/Jump_in_the_air.glb",
    "Land": "res://assets/character/animations/Jump_landing.glb"
}

var move_input := Vector2.ZERO
var sprinting := false
var jump_requested := false
var jump_buffer_time := 0.0
var coyote_time := 0.0
var visual: Node3D
var camera_pivot: Node3D
var animation_player: AnimationPlayer
var current_animation := ""
var jump_animation_time := 0.0
var was_airborne := false

func _ready() -> void:
    name = "Player"
    floor_snap_length = 0.25

    var collider := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.36
    capsule.height = 1.8
    collider.shape = capsule
    collider.position.y = 0.9
    add_child(collider)

    _load_character()

    camera_pivot = Node3D.new()
    camera_pivot.name = "CameraPivot"
    camera_pivot.position.y = 1.5
    add_child(camera_pivot)

    var camera := Camera3D.new()
    camera.position = Vector3(0, 2.0, 5.2)
    camera.rotation_degrees.x = -12
    camera.fov = 60
    camera.current = true
    camera_pivot.add_child(camera)

func _load_character() -> void:
    visual = CHARACTER_SCENE.instantiate() as Node3D
    visual.name = "CharacterVisual"
    add_child(visual)
    visual.position = Vector3.ZERO
    visual.scale = Vector3.ONE

    var players := visual.find_children("*", "AnimationPlayer", true, false)
    if players.is_empty():
        push_error("Rigged character GLB has no AnimationPlayer")
        return
    animation_player = players[0] as AnimationPlayer
    print("RIG DEBUG visual=", visual.name, " anim_player_path=", animation_player.get_path(), " anim_root=", animation_player.root_node)
    _debug_rig_tree(visual, 0)
    for skeleton_node in visual.find_children("*", "Skeleton3D", true, false):
        print("RIG DEBUG SKELETON path=", skeleton_node.get_path(), " bones=", (skeleton_node as Skeleton3D).get_bone_count())

    var library := AnimationLibrary.new()
    for animation_name in ANIMATION_FILES:
        var source_scene := load(ANIMATION_FILES[animation_name]) as PackedScene
        if source_scene == null:
            push_error("Could not load character animation: " + ANIMATION_FILES[animation_name])
            continue
        var source_root := source_scene.instantiate()
        var source_players := source_root.find_children("*", "AnimationPlayer", true, false)
        if source_players.is_empty():
            push_error("Animation GLB has no AnimationPlayer: " + animation_name)
            source_root.queue_free()
            continue
        var source_player := source_players[0] as AnimationPlayer
        var source_library := source_player.get_animation_library("")
        if source_library == null or source_library.get_animation_list().is_empty():
            push_error("Animation GLB contains no clips: " + animation_name)
            source_root.queue_free()
            continue
        var source_animation := source_library.get_animation(source_library.get_animation_list()[0]).duplicate(true)
        # Each animation GLB names its root after the clip. Retarget those
        # paths to the mannequin scene root so all 66 bones resolve correctly.
        for track_index in range(source_animation.get_track_count()):
            var track_path := String(source_animation.track_get_path(track_index))
            # GLB clip paths include the clip-specific scene root. Strip that
            # first segment and point them at the mannequin's matching rig.
            var root_separator := track_path.find("/")
            if root_separator >= 0:
                track_path = "KinemIQ_Mannequin/" + track_path.substr(root_separator + 1)
                source_animation.track_set_path(track_index, NodePath(track_path))
        print("RIG DEBUG clip=", animation_name, " first_track_after=", source_animation.track_get_path(0), " track_type=", source_animation.track_get_type(0), " total_tracks=", source_animation.get_track_count())
        if animation_name in ["Idle", "Walk", "Run", "JumpAir"]:
            source_animation.loop_mode = Animation.LOOP_LINEAR
        else:
            source_animation.loop_mode = Animation.LOOP_NONE
        library.add_animation(animation_name, source_animation)
        source_root.queue_free()

    if not library.get_animation_list().is_empty():
        animation_player.add_animation_library("game", library)
        _play_character_animation("Idle")

func _play_character_animation(animation_name: String) -> void:
    if animation_player == null:
        return
    if not animation_player.has_animation("game/" + animation_name):
        return
    if current_animation == animation_name and animation_player.is_playing():
        return
    current_animation = animation_name
    animation_player.play("game/" + animation_name, 0.12)

func _physics_process(delta: float) -> void:
    var keyboard := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
    var input_vec := move_input if move_input.length() > 0.08 else keyboard
    var forward := -camera_pivot.global_transform.basis.z
    var right := camera_pivot.global_transform.basis.x
    forward.y = 0
    right.y = 0
    var direction := (right.normalized() * input_vec.x + forward.normalized() * -input_vec.y).normalized()
    var speed := sprint_speed if sprinting else walk_speed
    velocity.x = move_toward(velocity.x, direction.x * speed, 24.0 * delta)
    velocity.z = move_toward(velocity.z, direction.z * speed, 24.0 * delta)

    if is_on_floor():
        coyote_time = 0.12
    else:
        coyote_time = maxf(coyote_time - delta, 0.0)
        velocity.y -= gravity * delta

    if jump_requested or Input.is_action_just_pressed("jump"):
        jump_buffer_time = 0.16
    else:
        jump_buffer_time = maxf(jump_buffer_time - delta, 0.0)
    jump_requested = false

    if jump_buffer_time > 0.0 and coyote_time > 0.0:
        velocity.y = jump_velocity
        jump_buffer_time = 0.0
        coyote_time = 0.0
        jump_animation_time = 0.0
        was_airborne = true
        _play_character_animation("JumpStart")

    move_and_slide()

    if direction.length() > 0.1:
        visual.rotation.y = lerp_angle(visual.rotation.y, atan2(direction.x, -direction.z), 10.0 * delta)

    _update_character_animation(delta, direction.length() > 0.1)
    if global_position.y < -12:
        fell.emit()

func _update_character_animation(delta: float, moving: bool) -> void:
    if animation_player == null:
        return

    if not is_on_floor():
        was_airborne = true
        jump_animation_time += delta
        if jump_animation_time > 0.22 and velocity.y < 1.8:
            _play_character_animation("JumpAir")
        elif jump_animation_time > 0.22 and current_animation == "JumpStart":
            _play_character_animation("JumpAir")
        return

    if was_airborne:
        was_airborne = false
        _play_character_animation("Land")
        jump_animation_time = 0.0
        return

    if current_animation == "Land" and animation_player.is_playing():
        return

    if moving:
        _play_character_animation("Run" if sprinting else "Walk")
    else:
        _play_character_animation("Idle")

func set_move(value: Vector2) -> void:
    move_input = value.limit_length(1.0)

func request_jump() -> void:
    jump_requested = true

func _debug_rig_tree(node: Node, depth: int) -> void:
    print("RIG TREE ", "  ".repeat(depth), node.name, " [", node.get_class(), "] path=", node.get_path())
    for child in node.get_children():
        _debug_rig_tree(child, depth + 1)
