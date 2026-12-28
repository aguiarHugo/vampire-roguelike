class_name Player
extends CharacterBody2D
## Guerreiro: movimento em 8 direções e golpe de espadão em arco.

# Avisa a HUD sempre que a vida muda.
signal health_changed(current: int, maximum: int)
# Avisa a sala que o jogador morreu.
signal died

# --- Valores ajustáveis pelo Inspetor ---
@export var move_speed: float = 220.0
@export var max_health: int = 5
@export var attack_damage: int = 1
## Tempo mínimo entre o início de um golpe e o início do próximo (segundos).
@export var attack_cooldown: float = 0.45
## Quanto tempo a espada leva para percorrer o arco (segundos).
@export var swing_duration: float = 0.15
## Abertura total do arco, centralizada na direção do mouse.
@export var swing_arc_degrees: float = 120.0
## Tempo sem receber dano depois de ser atingido (segundos).
@export var invulnerability_time: float = 0.8

# --- Estado atual ---
var health: int = 0
var is_dead: bool = false

var _cooldown_left: float = 0.0
var _invulnerability_left: float = 0.0
var _is_swinging: bool = false
var _swing_progress: float = 0.0 # vai de 0.0 (início do arco) a 1.0 (fim)
var _aim_angle: float = 0.0
var _hit_targets: Array[Node2D] = [] # quem já foi atingido neste golpe

@onready var body_rect: ColorRect = $BodyRect
@onready var sword_pivot: Node2D = $SwordPivot
@onready var sword_hitbox: Area2D = $SwordPivot/SwordHitbox


func _ready() -> void:
	# O servo usa este grupo para encontrar o jogador.
	add_to_group("player")
	# Modo certo para jogos vistos de cima (sem noção de chão ou gravidade).
	motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	health = max_health
	# A espada começa guardada: invisível e sem detectar ninguém.
	sword_pivot.visible = false
	sword_hitbox.monitoring = false
	sword_hitbox.body_entered.connect(_on_sword_hitbox_body_entered)


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_handle_movement()
	if _is_swinging:
		_update_swing(delta)
	elif Input.is_action_just_pressed("attack") and _cooldown_left <= 0.0:
		_start_swing()


func _update_timers(delta: float) -> void:
	_cooldown_left = maxf(_cooldown_left - delta, 0.0)
	_invulnerability_left = maxf(_invulnerability_left - delta, 0.0)
	# Fica semitransparente enquanto está invulnerável.
	body_rect.modulate.a = 0.4 if _invulnerability_left > 0.0 else 1.0


func _handle_movement() -> void:
	# get_vector já normaliza: a diagonal não fica mais rápida.
	var direction: Vector2 = Input.get_vector(
		"move_left", "move_right", "move_up", "move_down"
	)
	velocity = direction * move_speed
	move_and_slide()


func _start_swing() -> void:
	_is_swinging = true
	_swing_progress = 0.0
	_cooldown_left = attack_cooldown
	_hit_targets.clear()
	# A direção é travada no início do golpe.
	_aim_angle = global_position.direction_to(get_global_mouse_position()).angle()
	_apply_swing_rotation()
	sword_pivot.visible = true
	sword_hitbox.monitoring = true


func _update_swing(delta: float) -> void:
	# Se o arco já foi percorrido por inteiro, guarda a espada.
	if _swing_progress >= 1.0:
		_end_swing()
		return
	_swing_progress = minf(_swing_progress + delta / swing_duration, 1.0)
	_apply_swing_rotation()


func _apply_swing_rotation() -> void:
	var half_arc: float = deg_to_rad(swing_arc_degrees) / 2.0
	sword_pivot.global_rotation = _aim_angle + lerpf(-half_arc, half_arc, _swing_progress)


func _end_swing() -> void:
	_is_swinging = false
	sword_pivot.visible = false
	# set_deferred evita erro caso isto ocorra durante o cálculo da física.
	sword_hitbox.set_deferred("monitoring", false)


func _on_sword_hitbox_body_entered(target: Node2D) -> void:
	# Cada golpe acerta o mesmo alvo no máximo uma vez.
	if not _is_swinging or target in _hit_targets:
		return
	if target.has_method("take_damage"):
		_hit_targets.append(target)
		target.call("take_damage", attack_damage)


func take_damage(amount: int) -> void:
	if is_dead or _invulnerability_left > 0.0:
		return
	health = maxi(health - amount, 0)
	health_changed.emit(health, max_health)
	if health == 0:
		_die()
	else:
		_invulnerability_left = invulnerability_time


## Prepara o jogador para um novo andar: posição, vida e golpe zerados.
func reset_for_floor(start_position: Vector2) -> void:
	global_position = start_position
	velocity = Vector2.ZERO
	_cooldown_left = 0.0
	_invulnerability_left = 0.0
	_end_swing()
	health = max_health
	health_changed.emit(health, max_health)


func _die() -> void:
	is_dead = true
	_end_swing()
	visible = false
	# Desliga movimento e ataque.
	set_physics_process(false)
	died.emit()
