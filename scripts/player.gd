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
var ground_shadow: MeshInstance3D
var ground_shadow_material: StandardMaterial3D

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
    _create_ground_shadow()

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
    animation_player.root_node = NodePath("..")
    _style_character_meshes(visual)

    var skeleton := visual.find_child("Skeleton3D", true, false) as Skeleton3D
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
        # Convert GLB bone-node transform tracks to Godot Skeleton3D bone tracks.
        for track_index in range(source_animation.get_track_count()):
            var source_track_path := String(source_animation.track_get_path(track_index))
            var source_parts := source_track_path.split("/")
            if source_parts.size() > 0:
                var bone_name := source_parts[source_parts.size() - 1]
                var track_type: int = source_animation.track_get_type(track_index)
                if track_type in [Animation.TYPE_POSITION_3D, Animation.TYPE_ROTATION_3D, Animation.TYPE_SCALE_3D]:
                    var target_path := "KinemIQ_Mannequin/Scene/Armature/Skeleton3D:" + bone_name
                    source_animation.track_set_path(track_index, NodePath(target_path))
        _soften_upper_body_animation(source_animation, skeleton)
        if animation_name in ["Idle", "Walk", "Run", "JumpAir"]:
            source_animation.loop_mode = Animation.LOOP_LINEAR
        else:
            source_animation.loop_mode = Animation.LOOP_NONE
        library.add_animation(animation_name, source_animation)
        source_root.queue_free()

    if not library.get_animation_list().is_empty():
        animation_player.add_animation_library("game", library)
        _play_character_animation("Idle")


func _soften_upper_body_animation(animation: Animation, skeleton: Skeleton3D) -> void:
    if skeleton == null:
        return
    # Reduce extreme source-clip rotations around the spine, neck, head and shoulders.
    for track_index in range(animation.get_track_count()):
        if animation.track_get_type(track_index) != Animation.TYPE_ROTATION_3D:
            continue
        var track_path := String(animation.track_get_path(track_index))
        var path_parts := track_path.split(":")
        if path_parts.size() < 2:
            continue
        var bone_name := path_parts[path_parts.size() - 1]
        var lower_name := bone_name.to_lower()
        var influence := 1.0
        if lower_name.contains("spine") or lower_name.contains("chest"):
            influence = 0.58
        elif lower_name.contains("neck") or lower_name.contains("head"):
            influence = 0.48
        elif lower_name.contains("shoulder") or lower_name.contains("clavicle"):
            influence = 0.68
        if influence >= 1.0:
            continue
        var bone_index := skeleton.find_bone(bone_name)
        if bone_index < 0:
            continue
        var rest_rotation := skeleton.get_bone_rest(bone_index).basis.get_rotation_quaternion()
        for key_index in range(animation.track_get_key_count(track_index)):
            var key_value: Variant = animation.track_get_key_value(track_index, key_index)
            if key_value is Quaternion:
                animation.track_set_key_value(track_index, key_index, rest_rotation.slerp(Quaternion(key_value), influence))


func _create_ground_shadow() -> void:
    ground_shadow = MeshInstance3D.new()
    ground_shadow.name = "PlayerGroundContactShadow"
    var disk := CylinderMesh.new()
    disk.top_radius = 0.42
    disk.bottom_radius = 0.42
    disk.height = 0.012
    disk.radial_segments = 32
    ground_shadow.mesh = disk
    ground_shadow_material = StandardMaterial3D.new()
    ground_shadow_material.albedo_color = Color(0.015, 0.025, 0.04, 0.24)
    ground_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    ground_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    ground_shadow_material.cull_mode = BaseMaterial3D.CULL_DISABLED
    ground_shadow.material_override = ground_shadow_material
    ground_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    get_parent().add_child(ground_shadow)
    ground_shadow.visible = false


func _update_ground_shadow() -> void:
    if ground_shadow == null or not is_instance_valid(ground_shadow):
        return
    var query := PhysicsRayQueryParameters3D.create(
        global_position + Vector3.UP * 0.12,
        global_position + Vector3.DOWN * 24.0
    )
    query.exclude = [get_rid()]
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty():
        ground_shadow.visible = false
        return
    var floor_position: Vector3 = hit.position
    var height_above_floor := maxf(global_position.y - floor_position.y, 0.0)
    ground_shadow.global_position = floor_position + Vector3.UP * 0.018
    var disk_scale := 1.0 + minf(height_above_floor * 0.055, 0.65)
    ground_shadow.scale = Vector3(disk_scale, 1.0, disk_scale)
    var alpha := clampf(0.24 - height_above_floor * 0.018, 0.045, 0.24)
    var shadow_color := ground_shadow_material.albedo_color
    shadow_color.a = alpha
    ground_shadow_material.albedo_color = shadow_color
    ground_shadow.visible = height_above_floor < 12.0


func _style_character_meshes(root: Node) -> void:
    var skin := _character_material(Color(0.72, 0.43, 0.30), 0.88)
    var shirt := _character_material(Color(0.035, 0.22, 0.58), 0.82)
    var pants := _character_material(Color(0.045, 0.065, 0.11), 0.92)
    var hair := _character_material(Color(0.025, 0.018, 0.015), 0.95)
    var shoes := _character_material(Color(0.012, 0.018, 0.028), 0.95)
    var eyes := _character_material(Color(0.012, 0.02, 0.035), 0.3)
    for node in root.find_children("*", "MeshInstance3D", true, false):
        var mesh_node := node as MeshInstance3D
        var mesh_key := (mesh_node.name + " " + str(mesh_node.mesh.resource_name if mesh_node.mesh != null else "")).to_lower()
        if mesh_key.contains("superhero_male"):
            # The CC0 hero is one skinned mesh, so use its original local
            # coordinates to colour exposed skin, suit, trousers and boots.
            var shader := Shader.new()
            shader.code = """
shader_type spatial;
varying vec3 local_position;
void vertex() {
    local_position = VERTEX;
}
void fragment() {
    vec3 skin = vec3(0.72, 0.43, 0.30);
    vec3 suit = vec3(0.035, 0.22, 0.58);
    vec3 trousers = vec3(0.045, 0.065, 0.11);
    vec3 boots = vec3(0.012, 0.018, 0.028);
    vec3 color = suit;
    if (local_position.y < 0.14) {
        color = boots;
    } else if (local_position.y < 0.91) {
        color = trousers;
    } else if (local_position.y > 1.53) {
        color = skin;
    } else if (abs(local_position.x) > 0.49 && local_position.y > 0.70) {
        color = skin;
    } else if (local_position.y > 1.43) {
        color = skin;
    }
    ALBEDO = color;
    ROUGHNESS = 0.82;
    METALLIC = 0.0;
}
"""
            var body_material := ShaderMaterial.new()
            body_material.shader = shader
            mesh_node.material_override = body_material
        elif mesh_key.contains("eyebrow") or mesh_key.contains("hair"):
            mesh_node.material_override = hair
        elif mesh_key.contains("eye"):
            mesh_node.material_override = eyes
        else:
            mesh_node.material_override = shirt

func _character_material(color: Color, roughness_value: float) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness_value
    material.metallic = 0.0
    return material

func _play_character_animation(animation_name: String) -> void:
    if animation_player == null:
        return
    if not animation_player.has_animation("game/" + animation_name):
        return
    if current_animation == animation_name and animation_player.is_playing():
        return
    current_animation = animation_name
    var blend_time := 0.28 if animation_name == "Land" else 0.24
    animation_player.play("game/" + animation_name, blend_time)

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
    _update_ground_shadow()

    if direction.length() > 0.1:
        # The imported KinemIQ mannequin faces +Z by default; rotate it 180°
        # so its chest faces the direction of travel (Godot forward is -Z).
        var facing_angle := atan2(direction.x, -direction.z) + PI
        visual.rotation.y = lerp_angle(visual.rotation.y, facing_angle, 10.0 * delta)

    _update_character_animation(delta, direction.length() > 0.1)
    if global_position.y < -12:
        fell.emit()

func _update_character_animation(delta: float, moving: bool) -> void:
    if animation_player == null:
        return

    if not is_on_floor():
        was_airborne = true
        jump_animation_time += delta
        # Keep take-off through ascent; enter the softened air loop near the apex or on descent.
        if jump_animation_time > 0.28 and velocity.y < 0.55:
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
