extends CanvasLayer

signal card_use_requested(slot: int, kind: int)
signal selection_closed

const RESCUE := 0
const CLEANUP := 1
const TAILWIND := 2
const STRENGTH := 3
const EMPTY := -1
const OFFER_COUNT := 2
const HOTBAR_SLOT_SIZE := Vector2(70, 52)
const HOTBAR_SLOT_GAP := 8
const HOTBAR_INSET := 16.0
const CARD_NAMES := {
	RESCUE: "Rescue Boat",
	CLEANUP: "Cleanup Boat",
	TAILWIND: "Tailwind",
	STRENGTH: "Turtle Strength",
}

const MARKER_FONT = preload("res://assets/Prototype2/hud/marker_glyphs.fnt")
const MARKER_INK = preload("res://assets/Prototype2/hud/marker_lettering_light.tres")
const CARD_BACK = preload("res://assets/Prototype2/cards/card-back.png")
const PICKER_SIZE := Vector2(492, 444)
const CHOICE_SIZE := Vector2(200, 300)
const FLIP_HALF_TIME := 0.16
const REVEAL_HOLD_TIME := 2.0

var inventory: Array[int] = [EMPTY, EMPTY]
var card_textures: Dictionary[int, Texture2D] = {
	RESCUE: preload("res://assets/Prototype2/cards/rescue-boat-beige.png"),
	CLEANUP: preload("res://assets/Prototype2/cards/cleanup-boat-vibrant.png"),
	TAILWIND: preload("res://assets/Prototype2/cards/tailwind-gradient.png"),
	STRENGTH: preload("res://assets/Prototype2/cards/turtle-strength-navy.png"),
}
var card_thumbnails: Dictionary[int, Texture2D] = {}

var choosing: bool = false
var pending_card: int = EMPTY
var picked_offer := -1
var reveal_tween: Tween
var offered_cards: Array[int] = []
var offer_buttons: Array[Button] = []
var slot_buttons: Array[Button] = []
var replace_buttons: Array[Button] = []

var overlay: Control
var hotbar: HBoxContainer
var replacement_row: HBoxContainer
var title: Label
var skip_button: Button


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_PAUSABLE
	for kind in card_textures:
		var texture := card_textures[kind]
		var thumbnail := AtlasTexture.new()
		thumbnail.atlas = texture
		var texture_size := texture.get_size()
		thumbnail.region = Rect2(texture_size * Vector2(0.05, 0.15), texture_size * Vector2(0.90, 0.40))
		thumbnail.filter_clip = true
		card_thumbnails[kind] = thumbnail

	var card_theme := _treasure_theme()
	_build_hotbar(card_theme)
	_build_offer(card_theme)
	_refresh_slots()


func _build_hotbar(card_theme: Theme) -> void:
	hotbar = HBoxContainer.new()
	hotbar.theme = card_theme
	add_child(hotbar)

	hotbar.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	var width := HOTBAR_SLOT_SIZE.x * inventory.size() + HOTBAR_SLOT_GAP * (inventory.size() - 1)
	hotbar.offset_left = -HOTBAR_INSET - width
	hotbar.offset_right = -HOTBAR_INSET
	hotbar.offset_top = HOTBAR_INSET
	hotbar.offset_bottom = HOTBAR_INSET + HOTBAR_SLOT_SIZE.y
	hotbar.add_theme_constant_override("separation", HOTBAR_SLOT_GAP)

	for i in range(inventory.size()):
		var button := _make_icon_button(HOTBAR_SLOT_SIZE)
		button.pressed.connect(_request_use.bind(i))
		hotbar.add_child(button)
		slot_buttons.append(button)


func _build_offer(card_theme: Theme) -> void:
	overlay = Control.new()
	overlay.process_mode = Node.PROCESS_MODE_WHEN_PAUSED
	overlay.theme = card_theme
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := Panel.new()
	panel.size = PICKER_SIZE
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("#112443")
	panel_style.shadow_color = Color("#06142485")
	panel_style.shadow_size = 16
	panel_style.shadow_offset = Vector2(0, 8)
	panel.add_theme_stylebox_override("panel", panel_style)
	overlay.add_child(panel)
	var fit_panel := func() -> void:
		var available := (overlay.size - Vector2(32, 32)).max(Vector2.ONE) / PICKER_SIZE
		var fit := minf(1.0, minf(available.x, available.y))
		panel.scale = Vector2.ONE * fit
		panel.position = (overlay.size - PICKER_SIZE * fit) * 0.5
	overlay.resized.connect(fit_panel)
	fit_panel.call()

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	panel.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)

	title = Label.new()
	title.custom_minimum_size.y = 52.0
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", MARKER_FONT)
	title.add_theme_font_size_override("font_size", 36)
	var title_ink := MARKER_INK.duplicate() as ShaderMaterial
	title_ink.set_shader_parameter("deep_ink", Color("#c2dfff"))
	title_ink.set_shader_parameter("teal_ink", Color("#e2efff"))
	title_ink.set_shader_parameter("light_ink", Color("#fff1d8"))
	title.material = title_ink
	column.add_child(title)

	var choices := HBoxContainer.new()
	choices.alignment = BoxContainer.ALIGNMENT_CENTER
	choices.size_flags_vertical = Control.SIZE_EXPAND_FILL
	choices.add_theme_constant_override("separation", 20)
	column.add_child(choices)
	for i in range(OFFER_COUNT):
		var choose := _make_icon_button(CHOICE_SIZE)
		choose.theme_type_variation = &"CardChoice"
		choose.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		choose.pressed.connect(_choose_card.bind(i))
		choices.add_child(choose)
		offer_buttons.append(choose)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.custom_minimum_size.y = 44.0
	actions.add_theme_constant_override("separation", 10)
	column.add_child(actions)
	replacement_row = HBoxContainer.new()
	replacement_row.add_theme_constant_override("separation", 10)
	actions.add_child(replacement_row)
	for i in range(inventory.size()):
		var replace_button := _make_icon_button(Vector2(66, 44))
		replace_button.pressed.connect(_replace_slot.bind(i))
		replacement_row.add_child(replace_button)
		replace_buttons.append(replace_button)

	skip_button = Button.new()
	skip_button.text = "Skip"
	skip_button.custom_minimum_size = Vector2(72, 34)
	skip_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	skip_button.pressed.connect(_close_offer)
	actions.add_child(skip_button)

	overlay.hide()


func _make_icon_button(minimum_size: Vector2) -> Button:
	var button := Button.new()
	button.custom_minimum_size = minimum_size
	button.expand_icon = true
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button


func _treasure_theme() -> Theme:
	var theme := Theme.new()
	theme.set_type_variation(&"CardChoice", &"Button")
	var invisible := StyleBoxEmpty.new()
	for state in [&"normal", &"pressed", &"disabled"]:
		theme.set_stylebox(state, &"CardChoice", invisible)
	var highlight := _button_ink(Color.TRANSPARENT, Color("#9dd4ef"))
	highlight.draw_center = false
	highlight.set_content_margin_all(0)
	theme.set_stylebox(&"hover", &"CardChoice", highlight)
	theme.set_stylebox(&"focus", &"CardChoice", highlight)
	theme.set_color(&"icon_disabled_color", &"CardChoice", Color.WHITE)
	theme.set_stylebox(&"normal", &"Button", _button_ink(Color("#172856"), Color("#768bd4")))
	theme.set_stylebox(&"hover", &"Button", _button_ink(Color("#2b4380"), Color("#f0cc74")))
	theme.set_stylebox(&"pressed", &"Button", _button_ink(Color("#354e87"), Color("#f0cc74")))
	theme.set_stylebox(&"disabled", &"Button", _button_ink(Color("#17285658"), Color("#a7c5ee92")))
	return theme


func _button_ink(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	return style


func open_offer(preferred_card: int = EMPTY) -> void:
	if choosing:
		return

	choosing = true
	pending_card = EMPTY
	picked_offer = -1
	offered_cards.assign(CARD_NAMES.keys())
	offered_cards.shuffle()
	offered_cards.resize(OFFER_COUNT)
	if CARD_NAMES.has(preferred_card) and not offered_cards.has(preferred_card):
		offered_cards[randi_range(0, OFFER_COUNT - 1)] = preferred_card
	for button in offer_buttons:
		button.icon = CARD_BACK
		button.tooltip_text = ""
		button.scale = Vector2.ONE
		button.modulate = Color.WHITE
		button.disabled = false
	skip_button.disabled = false
	_refresh_slots()
	get_tree().paused = true
	hotbar.hide()
	overlay.show()


func _choose_card(offer_index: int) -> void:
	if not choosing or picked_offer >= 0:
		return

	picked_offer = offer_index
	var kind := offered_cards[offer_index]
	var chosen := offer_buttons[offer_index]
	for button in offer_buttons:
		button.disabled = true
		if button != chosen:
			button.modulate.a = 0.45
	skip_button.disabled = true
	chosen.pivot_offset = chosen.size * 0.5
	reveal_tween = overlay.create_tween().set_trans(Tween.TRANS_SINE)
	reveal_tween.tween_property(chosen, "scale:x", 0.02, FLIP_HALF_TIME).set_ease(Tween.EASE_IN)
	reveal_tween.tween_callback(func() -> void:
		chosen.icon = card_textures[kind]
		chosen.tooltip_text = CARD_NAMES[kind]
	)
	reveal_tween.tween_property(chosen, "scale:x", 1.0, FLIP_HALF_TIME).set_ease(Tween.EASE_OUT)
	if inventory.has(EMPTY):
		reveal_tween.tween_interval(REVEAL_HOLD_TIME)
	reveal_tween.tween_callback(_finish_pick.bind(kind))


func _finish_pick(kind: int) -> void:
	reveal_tween = null
	var free_slot := inventory.find(EMPTY)
	if free_slot >= 0:
		inventory[free_slot] = kind
		_close_offer()
		return

	pending_card = kind
	skip_button.disabled = false
	_refresh_slots()
	replace_buttons[0].grab_focus()


func _replace_slot(slot: int) -> void:
	if not choosing or pending_card == EMPTY:
		return
	if slot < 0 or slot >= inventory.size():
		return
	inventory[slot] = pending_card
	_close_offer()


func _close_offer() -> void:
	if not choosing:
		return
	_cancel_reveal()
	choosing = false
	pending_card = EMPTY
	overlay.hide()
	hotbar.show()
	_refresh_slots()
	get_tree().paused = false
	selection_closed.emit()


func _request_use(slot: int) -> void:
	if choosing or get_tree().paused:
		return
	if slot < 0 or slot >= inventory.size():
		return
	if inventory[slot] == EMPTY:
		return
	card_use_requested.emit(slot, inventory[slot])


func consume_slot(slot: int) -> void:
	if slot < 0 or slot >= inventory.size():
		return
	inventory[slot] = EMPTY
	_refresh_slots()


func disable_for_game_over() -> void:
	_cancel_reveal()
	choosing = false
	pending_card = EMPTY
	hotbar.hide()
	overlay.hide()


func _cancel_reveal() -> void:
	if reveal_tween:
		reveal_tween.kill()
		reveal_tween = null


func _refresh_slots() -> void:
	var replacing := pending_card != EMPTY
	title.text = "Replace a card" if replacing else "Pick a card"
	replacement_row.visible = replacing
	for i in range(inventory.size()):
		var kind := inventory[i]
		var name_text: String = CARD_NAMES.get(kind, "Empty slot")
		var icon: Texture2D = card_thumbnails.get(kind)
		slot_buttons[i].tooltip_text = name_text
		slot_buttons[i].icon = icon
		slot_buttons[i].disabled = kind == EMPTY
		replace_buttons[i].tooltip_text = name_text
		replace_buttons[i].icon = icon
		replace_buttons[i].disabled = not replacing
