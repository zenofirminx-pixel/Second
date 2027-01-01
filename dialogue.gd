extends Control
# Face-à-face avant le combat : toucher l'écran pour avancer.

signal finished

const LINES := [
	["ELLE", "Halte. Vous êtes sur mon territoire."],
	["SOLDAT", "..."],
	["ELLE", "Je ne veux pas de vous ici. Faites demi-tour."],
	["SOLDAT", "On n'a rien à te dire."],
	["ELLE", "Je vous laisse une dernière chance de vous expliquer."],
	["SOLDAT", "Pas de discussion. Écarte-toi."],
	["ELLE", "Très bien. Vous l'aurez voulu."]]

var index := 0
var wait := 0.4
var who: Label
var text: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel := PanelContainer.new()
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	panel.offset_left = 120
	panel.offset_right = -120
	panel.offset_top = -200
	panel.offset_bottom = -24
	var box := VBoxContainer.new()
	panel.add_child(box)
	who = _label(box, 30, Color(0.93, 0.74, 0.32))
	text = _label(box, 34, Color.WHITE)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_label(box, 18, Color(0.6, 0.88, 1.0)).text = "Touche pour continuer"
	_show()

func _label(parent: Node, px: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _show() -> void:
	who.text = LINES[index][0]
	text.text = LINES[index][1]

func _process(delta: float) -> void:
	wait -= delta

func _input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventScreenTouch or event is InputEventMouseButton or event is InputEventKey) and event.pressed
	if not tap or wait > 0.0:
		return
	wait = 0.25
	index += 1
	if index < LINES.size():
		_show()
	else:
		finished.emit()
		queue_free()
