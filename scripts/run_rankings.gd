extends RefCounted

const SAVE_PATH := "user://shellvive_rankings.cfg"
const SESSION_RUNS := &"shellvive_rankings"
const LIMIT := 5


static func get_runs(tree: SceneTree, path: String = SAVE_PATH) -> Array[Dictionary]:
	if tree.has_meta(SESSION_RUNS):
		return tree.get_meta(SESSION_RUNS)
	var config := ConfigFile.new()
	var runs: Array[Dictionary] = []
	if config.load(path) == OK:
		var saved: Variant = config.get_value("rankings", "runs", [])
		if saved is Array:
			for run in saved:
				if run is Dictionary and run.get("score") is int and run.get("time") is int:
					runs.append(run)
	_sort_runs(runs)
	tree.set_meta(SESSION_RUNS, runs)
	return runs


static func record(tree: SceneTree, score: int, elapsed: float, path: String = SAVE_PATH) -> void:
	var runs := get_runs(tree, path)
	runs.append({"score": score, "time": floori(elapsed)})
	_sort_runs(runs)
	var config := ConfigFile.new()
	config.set_value("rankings", "runs", runs)
	var result := config.save(path)
	if result != OK:
		push_warning("Could not save Shellvive rankings (%s)." % error_string(result))


static func _sort_runs(runs: Array[Dictionary]) -> void:
	runs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.score == b.score:
			return a.time > b.time
		return a.score > b.score
	)
	runs.resize(mini(runs.size(), LIMIT))
