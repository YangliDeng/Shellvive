extends PanelContainer

enum Lesson { SWIM, JELLYFISH, SHARK, PLASTIC, NET, CARGO }

const TITLES := ["Swim", "Jellyfish", "Shark", "Plastic", "Fishing net", "Falling cargo"]
const TIPS := [
	"Move with WASD.",
	"Eat jellyfish to restore survival and collect points.",
	"Watch for the warning, then swim away from the shark's charge.",
	"Dodge plastic. It can slow you down or block your view.",
	"Swim below the net. If caught, tap Space repeatedly to escape.",
	"See a red shadow? Swim left or right before cargo drops.",
]
const TIP_DURATION := 5.5
const PREFERENCES_PATH := "user://shellvive_preferences.cfg"
const TUTORIAL_SEEN := &"shellvive_tutorial_seen"
const REPLAY_TUTORIAL := &"shellvive_replay_tutorial"

@onready var heading: Label = $Tips/Heading
@onready var instruction: Label = $Tips/Instruction

var active: bool
var remaining: float = 0.0
var offered: Array[Lesson] = []
var pending: Array[Lesson] = []


static func has_seen(tree: SceneTree) -> bool:
	if tree.has_meta(TUTORIAL_SEEN):
		return true
	var preferences := ConfigFile.new()
	return preferences.load(PREFERENCES_PATH) == OK and preferences.get_value("tutorial", "seen", false)


func _ready() -> void:
	active = get_tree().has_meta(REPLAY_TUTORIAL) or not has_seen(get_tree())
	if get_tree().has_meta(REPLAY_TUTORIAL):
		get_tree().remove_meta(REPLAY_TUTORIAL)
	hide()


func teach(lesson: Lesson) -> void:
	if not active or offered.has(lesson):
		return
	offered.append(lesson)
	pending.append(lesson)
	if remaining <= 0.0:
		_show_next()


func advance(delta: float, escaping_net: bool) -> void:
	if not active or remaining <= 0.0:
		return
	visible = not escaping_net
	if escaping_net:
		return
	remaining -= delta
	if remaining <= 0.0:
		_show_next()


func _show_next() -> void:
	if not pending.is_empty():
		var lesson: Lesson = pending.pop_front()
		heading.text = TITLES[lesson]
		instruction.text = TIPS[lesson]
		remaining = 4.0 if lesson == Lesson.SWIM or lesson == Lesson.JELLYFISH else TIP_DURATION
		show()
		return
	hide()
	if offered.size() == TITLES.size():
		active = false
		get_tree().set_meta(TUTORIAL_SEEN, true)
		var preferences := ConfigFile.new()
		preferences.load(PREFERENCES_PATH)
		preferences.set_value("tutorial", "seen", true)
		preferences.save(PREFERENCES_PATH)
