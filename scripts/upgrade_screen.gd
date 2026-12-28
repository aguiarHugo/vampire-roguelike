class_name UpgradeScreen
extends CanvasLayer
## Tela de escolha: sorteia 3 melhorias, mostra as cartas e avisa a escolhida.

# Avisa a sala qual melhoria o jogador escolheu.
signal upgrade_chosen(upgrade: Dictionary)

const CARD_COUNT: int = 3
# Trava curta ao abrir, para um clique de ataque não escolher sem querer.
const INPUT_LOCK_TIME: float = 0.4

# Banco de melhorias. O efeito de cada "id" fica em player.gd (apply_upgrade).
# "max_stacks" é o limite de vezes que pode ser pega (0 = sem limite).
const UPGRADES: Array[Dictionary] = [
	{
		"id": "damage",
		"name": "Lâmina Afiada",
		"description": "+1 de dano do espadão",
		"max_stacks": 0,
	},
	{
		"id": "max_health",
		"name": "Coração Robusto",
		"description": "+2 de vida máxima e cura 2 na hora",
		"max_stacks": 0,
	},
	{
		"id": "move_speed",
		"name": "Passos Ligeiros",
		"description": "+15% de velocidade de movimento",
		"max_stacks": 0,
	},
	{
		"id": "attack_speed",
		"name": "Mãos Rápidas",
		"description": "Golpe 20% mais rápido (menos recarga)",
		"max_stacks": 4,
	},
	{
		"id": "swing_arc",
		"name": "Golpe Amplo",
		"description": "+30° no arco do golpe, atinge mais inimigos",
		"max_stacks": 4,
	},
	{
		"id": "full_heal",
		"name": "Sangue Novo",
		"description": "Cura completa na hora",
		"max_stacks": 0,
	},
	{
		"id": "floor_regen",
		"name": "Fôlego de Caçador",
		"description": "+1 de vida ao limpar cada andar",
		"max_stacks": 0,
	},
	{
		"id": "knockback",
		"name": "Impacto Brutal",
		"description": "O golpe empurra os servos para longe",
		"max_stacks": 0,
	},
]

var _cards: Array[Button] = []
var _options: Array[Dictionary] = [] # as melhorias mostradas agora
var _accepts_choice: bool = false

@onready var dim: ColorRect = $Dim
@onready var title_label: Label = $TitleLabel


func _ready() -> void:
	# Esta tela precisa funcionar enquanto o resto do jogo está pausado.
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	dim.color = Color(0.0, 0.0, 0.0, 0.75)
	title_label.text = "Escolha uma melhoria"
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 36)
	for i: int in CARD_COUNT:
		var card: Button = get_node("Card%d" % (i + 1))
		_style_card(card)
		card.pressed.connect(_choose.bind(i))
		_cards.append(card)


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or event.is_echo():
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null:
		return
	# Aceita os números de cima do teclado e os do teclado numérico.
	match key_event.keycode:
		KEY_1, KEY_KP_1:
			_choose(0)
		KEY_2, KEY_KP_2:
			_choose(1)
		KEY_3, KEY_KP_3:
			_choose(2)


## Sorteia e mostra as cartas. Recebe quantas vezes cada melhoria já foi pega.
func open(taken_counts: Dictionary) -> void:
	_options = _draw_options(taken_counts)
	for i: int in CARD_COUNT:
		var upgrade: Dictionary = _options[i]
		_cards[i].text = "[ %d ]\n\n%s\n\n%s" % [
			i + 1, upgrade["name"], upgrade["description"]
		]
	_accepts_choice = false
	visible = true
	# Este temporizador continua contando mesmo com o jogo pausado.
	await get_tree().create_timer(INPUT_LOCK_TIME).timeout
	_accepts_choice = true


func _draw_options(taken_counts: Dictionary) -> Array[Dictionary]:
	# Só entram no sorteio as que ainda não chegaram ao limite.
	var pool: Array[Dictionary] = []
	for upgrade: Dictionary in UPGRADES:
		var max_stacks: int = upgrade["max_stacks"]
		var taken: int = taken_counts.get(upgrade["id"], 0)
		if max_stacks == 0 or taken < max_stacks:
			pool.append(upgrade)
	# Embaralha e pega as 3 primeiras: assim nenhuma se repete.
	pool.shuffle()
	pool.resize(CARD_COUNT)
	return pool


func _choose(index: int) -> void:
	if not _accepts_choice:
		return
	_accepts_choice = false
	visible = false
	upgrade_chosen.emit(_options[index])


func _style_card(card: Button) -> void:
	# Sem foco: impede que o Espaço (ataque) acione uma carta.
	card.focus_mode = Control.FOCUS_NONE
	card.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	card.add_theme_font_size_override("font_size", 22)
	card.add_theme_stylebox_override(
		"normal", _make_card_style(Color(0.16, 0.12, 0.2), Color(0.4, 0.3, 0.5))
	)
	# Destaque ao passar o mouse.
	card.add_theme_stylebox_override(
		"hover", _make_card_style(Color(0.35, 0.1, 0.16), Color(1.0, 0.8, 0.3))
	)
	card.add_theme_stylebox_override(
		"pressed", _make_card_style(Color(0.5, 0.12, 0.2), Color(1.0, 0.9, 0.6))
	)


func _make_card_style(background: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(4)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(16.0)
	return style
