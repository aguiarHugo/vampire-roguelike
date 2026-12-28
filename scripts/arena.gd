extends Node2D
## Sala-arena: controla andares, servos, melhorias, HUD e reinício.

# Cena usada para criar cada servo.
const SERVANT_SCENE: PackedScene = preload("res://scenes/vampire_servant.tscn")
# Centro da sala, onde o jogador começa cada andar.
const ROOM_CENTER: Vector2 = Vector2(576, 332)
# Área onde os servos podem nascer: o chão, com folga até as paredes.
const SPAWN_AREA: Rect2 = Rect2(94, 110, 964, 444)
# Quantas posições são sorteadas, no máximo, para cada servo.
const MAX_SPAWN_ATTEMPTS: int = 50

# --- Valores ajustáveis pelo Inspetor ---
## Quantidade de servos no andar 1. Cada andar seguinte tem um a mais.
@export var first_floor_servants: int = 2
## Distância mínima entre o jogador e um servo que acaba de nascer.
@export var min_spawn_distance: float = 220.0
## Espera entre limpar um andar e abrir a tela de melhorias (segundos).
@export var next_floor_delay: float = 1.0
## Se ligado, a vida volta ao máximo a cada andar (como era na Etapa 2).
@export var full_heal_each_floor: bool = false

var current_floor: int = 0

var _servants_alive: int = 0
var _upgrade_counts: Dictionary = {} # id da melhoria -> vezes que foi pega

@onready var player: Player = $Player
@onready var enemies: Node2D = $Enemies
@onready var player_health_label: Label = $HUD/PlayerHealthLabel
@onready var floor_label: Label = $HUD/FloorLabel
@onready var message_label: Label = $HUD/MessageLabel
@onready var game_over_label: Label = $HUD/GameOverLabel
@onready var upgrades_label: Label = $HUD/UpgradesLabel
@onready var upgrade_screen: UpgradeScreen = $UpgradeScreen


func _ready() -> void:
	game_over_label.visible = false
	player.health_changed.connect(_on_player_health_changed)
	player.died.connect(_on_player_died)
	upgrade_screen.upgrade_chosen.connect(_on_upgrade_chosen)
	_update_upgrades_label()
	_start_floor(1)


func _process(_delta: float) -> void:
	# R só funciona depois da morte. Recarregar a cena volta ao andar 1.
	if player.is_dead and Input.is_action_just_pressed("restart"):
		get_tree().reload_current_scene()


func _start_floor(floor_number: int) -> void:
	current_floor = floor_number
	floor_label.text = "Andar %d" % current_floor
	message_label.visible = false
	# Volta ao centro (a HUD se atualiza pelo sinal).
	player.reset_for_floor(ROOM_CENTER, full_heal_each_floor)
	# Andar 1 = 2 servos, andar 2 = 3, andar 3 = 4...
	_spawn_servants(first_floor_servants + current_floor - 1)


func _spawn_servants(amount: int) -> void:
	_servants_alive = amount
	for i: int in amount:
		var servant: VampireServant = SERVANT_SCENE.instantiate()
		servant.position = _get_spawn_position()
		servant.died.connect(_on_servant_died)
		enemies.add_child(servant)


func _get_spawn_position() -> Vector2:
	var best_position: Vector2 = SPAWN_AREA.position
	var best_distance: float = -1.0
	for attempt: int in MAX_SPAWN_ATTEMPTS:
		var candidate: Vector2 = Vector2(
			randf_range(SPAWN_AREA.position.x, SPAWN_AREA.end.x),
			randf_range(SPAWN_AREA.position.y, SPAWN_AREA.end.y)
		)
		var distance: float = candidate.distance_to(player.global_position)
		if distance >= min_spawn_distance:
			return candidate
		# Guarda a mais distante, caso nenhuma cumpra a distância mínima.
		if distance > best_distance:
			best_distance = distance
			best_position = candidate
	return best_position


func _on_servant_died() -> void:
	_servants_alive -= 1
	if _servants_alive == 0 and not player.is_dead:
		_finish_floor()


func _finish_floor() -> void:
	# Regeneração entre andares (0 se a melhoria não foi pega).
	player.heal(player.floor_regen)
	message_label.text = "Andar limpo!"
	message_label.visible = true
	await get_tree().create_timer(next_floor_delay).timeout
	message_label.visible = false
	# Pausa o jogo até o jogador escolher uma carta.
	get_tree().paused = true
	upgrade_screen.open(_upgrade_counts)


func _on_upgrade_chosen(upgrade: Dictionary) -> void:
	var id: String = upgrade["id"]
	_upgrade_counts[id] = _upgrade_counts.get(id, 0) + 1
	player.apply_upgrade(id)
	_update_upgrades_label()
	get_tree().paused = false
	_start_floor(current_floor + 1)


func _update_upgrades_label() -> void:
	# Fica vazio até a primeira melhoria.
	var lines: PackedStringArray = []
	for upgrade: Dictionary in UpgradeScreen.UPGRADES:
		var count: int = _upgrade_counts.get(upgrade["id"], 0)
		if count > 0:
			lines.append("%s x%d" % [upgrade["name"], count])
	upgrades_label.text = "\n".join(lines)


func _on_player_health_changed(current: int, maximum: int) -> void:
	player_health_label.text = "Vida: %d / %d" % [current, maximum]


func _on_player_died() -> void:
	game_over_label.text = (
		"Você morreu\nVocê chegou ao andar %d\nPressione R para reiniciar" % current_floor
	)
	game_over_label.visible = true
