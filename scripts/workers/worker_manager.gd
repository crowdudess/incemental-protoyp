class_name WorkerManager
extends Node3D
## Spawns visible workers to match purchased counts.

var world: Node
var workers := {"collector": [], "loader": [], "sorter": [], "mechanic": []}

func _ready() -> void:
	Game.stats_changed.connect(_sync)
	_sync.call_deferred()

func _sync() -> void:
	var want := {"collector": Game.stats["collectors"], "loader": Game.stats["feeders"],
		"sorter": Game.stats["sorters"], "mechanic": Game.stats["mechanics"]}
	for role in want:
		while workers[role].size() < int(want[role]):
			var w := Worker.new()
			w.role = role
			w.world = world
			add_child(w)
			w.global_position = world.worker_spawn + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1, 1))
			workers[role].append(w)
