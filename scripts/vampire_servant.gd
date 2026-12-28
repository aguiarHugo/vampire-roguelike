class_name VampireServant
extends CharacterBody2D
## Servo vampiro: persegue o jogador e causa dano ao encostar.

# Avisa a sala que este servo foi derrotado.
signal died

# --- Valores ajustáveis pelo Inspetor ---
@export var move_speed: float = 90.0
@export var max_health: int = 3
@export var contact_damage: int = 1
## Distância em que para de avançar, para não tremer em cima do jogador.
@export var stop_distance: float = 24.0
## Quão rápido o empurrão perde força (pixels por segundo ao quadrado).
@export var knockback_friction: float = 900.0

var health: int = 0
var is_dead: bool = false

var _target: Player = null
var _health_bar_full_width: float = 0.0
var _knockback_velocity: Vector2 = Vector2.ZERO

@onready var damage_area: Area2D = $DamageArea
@onready var health_bar_fill: ColorRect = $HealthBarFill


func _ready() -> void:
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	health = max_health
	# Guarda a largura definida no editor: ela representa 100% da vida.
	_health_bar_full_width = health_bar_fill.size.x


func _physics_process(delta: float) -> void:
	# Procura o jogador apenas enquanto ainda não o encontrou.
	if _target == null:
		_target = get_tree().get_first_node_in_group("player") as Player
	if _target == null or _target.is_dead:
		return

	# Enquanto é empurrado, o servo não persegue.
	if _knockback_velocity != Vector2.ZERO:
		_slide_back(delta)
	else:
		_chase_target()

	# A invulnerabilidade do jogador impede dano em todos os quadros.
	if damage_area.overlaps_body(_target):
		_target.take_damage(contact_damage)


func _chase_target() -> void:
	if global_position.distance_to(_target.global_position) > stop_distance:
		velocity = global_position.direction_to(_target.global_position) * move_speed
	else:
		velocity = Vector2.ZERO
	move_and_slide()


func _slide_back(delta: float) -> void:
	velocity = _knockback_velocity
	move_and_slide()
	_knockback_velocity = _knockback_velocity.move_toward(
		Vector2.ZERO, knockback_friction * delta
	)


## Recebe o empurrão do golpe (direção multiplicada pela força).
func apply_knockback(push: Vector2) -> void:
	if not is_dead:
		_knockback_velocity = push


func take_damage(amount: int) -> void:
	# Garante que cada servo morra (e seja contado) uma única vez.
	if is_dead:
		return
	health = maxi(health - amount, 0)
	health_bar_fill.size.x = _health_bar_full_width * float(health) / float(max_health)
	if health == 0:
		_die()


func _die() -> void:
	is_dead = true
	# Para na hora: um servo derrotado não pode mais causar dano.
	set_physics_process(false)
	died.emit()
	queue_free()
