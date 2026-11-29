extends CharacterBody3D
class_name SkylinePlayer

signal fell

@export var walk_speed := 7.0
@export var sprint_speed := 10.5
@export var jump_velocity := 8.5
@export var gravity := 22.0

var move_input := Vector2.ZERO
var sprinting := false
var jump_requested := false
var jump_buffer_time := 0.0
var coyote_time := 0.0
var visual: Node3D
var camera_pivot: Node3D
var left_leg: Node3D
var right_leg: Node3D
var left_arm: Node3D
var right_arm: Node3D
var anim_time := 0.0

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
    _build_character()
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

func _mat(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = 0.7
    return material

func _capsule(parent: Node3D, radius: float, height: float, color: Color, pos: Vector3) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    instance.mesh = mesh
    instance.position = pos
    instance.material_override = _mat(color)
    parent.add_child(instance)
    return instance

func _box(parent: Node3D, size: Vector3, color: Color, pos: Vector3) -> MeshInstance3D:
    var instance := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    instance.mesh = mesh
    instance.position = pos
    instance.material_override = _mat(color)
    parent.add_child(instance)
    return instance

func _build_character() -> void:
    visual = Node3D.new()
    visual.name = "CharacterVisual"
    add_child(visual)
    var body := Node3D.new()
    body.name = "Body"
    visual.add_child(body)

    var skin := Color(0.62, 0.36, 0.24)
    var shirt := Color(0.035, 0.22, 0.34)
    var shirt_light := Color(0.055, 0.34, 0.48)
    var pants := Color(0.055, 0.075, 0.105)
    var shoe_color := Color(0.025, 0.03, 0.04)

    # Athletic torso with a defined waist and shoulders.
    _capsule(body, 0.29, 0.76, shirt, Vector3(0, 1.28, 0))
    _box(body, Vector3(0.52, 0.16, 0.27), shirt_light, Vector3(0, 1.57, 0))
    _capsule(body, 0.105, 0.20, skin, Vector3(0, 1.76, 0))

    # Head, hair and subtle facial features; face points toward -Z.
    var head := MeshInstance3D.new()
    var head_mesh := SphereMesh.new()
    head_mesh.radius = 0.215
    head_mesh.height = 0.43
    head.mesh = head_mesh
    head.position = Vector3(0, 2.02, 0)
    head.material_override = _mat(skin)
    body.add_child(head)

    var hair := MeshInstance3D.new()
    var hair_mesh := SphereMesh.new()
    hair_mesh.radius = 0.225
    hair_mesh.height = 0.23
    hair.mesh = hair_mesh
    hair.position = Vector3(0, 2.16, 0.015)
    hair.scale = Vector3(1.0, 0.58, 1.0)
    hair.material_override = _mat(Color(0.025, 0.018, 0.015))
    body.add_child(hair)
    _box(body, Vector3(0.31, 0.075, 0.12), Color(0.025, 0.018, 0.015), Vector3(0, 2.10, -0.145))

    var eye_mat := _mat(Color(0.045, 0.035, 0.03))
    for side in [-1.0, 1.0]:
        var eye := MeshInstance3D.new()
        var eye_mesh := SphereMesh.new()
        eye_mesh.radius = 0.018
        eye_mesh.height = 0.025
        eye.mesh = eye_mesh
        eye.position = Vector3(side * 0.075, 2.035, -0.196)
        eye.material_override = eye_mat
        body.add_child(eye)
        var ear := MeshInstance3D.new()
        var ear_mesh := SphereMesh.new()
        ear_mesh.radius = 0.045
        ear_mesh.height = 0.075
        ear.mesh = ear_mesh
        ear.position = Vector3(side * 0.213, 2.015, 0)
        ear.material_override = _mat(skin)
        body.add_child(ear)

    # Arms start at the shoulder so the running swing feels connected.
    left_arm = Node3D.new()
    left_arm.position = Vector3(-0.34, 1.53, 0)
    body.add_child(left_arm)
    _capsule(left_arm, 0.105, 0.43, shirt_light, Vector3(0, -0.22, 0))
    _capsule(left_arm, 0.085, 0.34, skin, Vector3(0, -0.57, 0))
    _capsule(left_arm, 0.075, 0.15, skin, Vector3(0, -0.79, -0.005))

    right_arm = Node3D.new()
    right_arm.position = Vector3(0.34, 1.53, 0)
    body.add_child(right_arm)
    _capsule(right_arm, 0.105, 0.43, shirt_light, Vector3(0, -0.22, 0))
    _capsule(right_arm, 0.085, 0.34, skin, Vector3(0, -0.57, 0))
    _capsule(right_arm, 0.075, 0.15, skin, Vector3(0, -0.79, -0.005))

    # Dark tapered-looking trouser legs and separate trainers.
    left_leg = Node3D.new()
    left_leg.position = Vector3(-0.155, 0.94, 0)
    body.add_child(left_leg)
    _capsule(left_leg, 0.115, 0.72, pants, Vector3(0, -0.34, 0))
    _capsule(left_leg, 0.095, 0.18, pants, Vector3(0, -0.72, 0))
    _box(left_leg, Vector3(0.22, 0.13, 0.38), shoe_color, Vector3(0, -0.83, -0.055))
    _box(left_leg, Vector3(0.225, 0.035, 0.34), Color(0.72, 0.76, 0.78), Vector3(0, -0.895, -0.06))

    right_leg = Node3D.new()
    right_leg.position = Vector3(0.155, 0.94, 0)
    body.add_child(right_leg)
    _capsule(right_leg, 0.115, 0.72, pants, Vector3(0, -0.34, 0))
    _capsule(right_leg, 0.095, 0.18, pants, Vector3(0, -0.72, 0))
    _box(right_leg, Vector3(0.22, 0.13, 0.38), shoe_color, Vector3(0, -0.83, -0.055))
    _box(right_leg, Vector3(0.225, 0.035, 0.34), Color(0.72, 0.76, 0.78), Vector3(0, -0.895, -0.06))

    # Small rear running pack and shoulder straps add a finished silhouette.
    _box(body, Vector3(0.31, 0.38, 0.14), Color(0.018, 0.075, 0.095), Vector3(0, 1.34, 0.245))
    _box(body, Vector3(0.055, 0.34, 0.035), shirt_light, Vector3(-0.19, 1.36, 0.105))
    _box(body, Vector3(0.055, 0.34, 0.035), shirt_light, Vector3(0.19, 1.36, 0.105))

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
    move_and_slide()
    if direction.length() > 0.1:
        visual.rotation.y = lerp_angle(visual.rotation.y, atan2(direction.x, -direction.z), 10.0 * delta)
    _animate(delta, direction.length() > 0.1, speed > walk_speed)
    if global_position.y < -12:
        fell.emit()

func _animate(delta: float, moving: bool, running: bool) -> void:
    anim_time += delta
    var stride := sin(anim_time * (8.0 if running else 6.0)) * (0.25 if running else 0.18) if moving and is_on_floor() else 0.0
    left_leg.rotation.x = lerp_angle(left_leg.rotation.x, stride, 10.0 * delta)
    right_leg.rotation.x = lerp_angle(right_leg.rotation.x, -stride, 10.0 * delta)
    left_arm.rotation.x = lerp_angle(left_arm.rotation.x, -stride * 0.7, 10.0 * delta)
    right_arm.rotation.x = lerp_angle(right_arm.rotation.x, stride * 0.7, 10.0 * delta)

func set_move(value: Vector2) -> void:
    move_input = value.limit_length(1.0)

func request_jump() -> void:
    jump_requested = true
