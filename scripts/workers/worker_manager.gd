class_name WorkerManager
extends Node3D
## Spawns one visible monster per "Buy Flesh Monster" level.

var world: Node
var workers := {"monster": []}

func _ready() -> void:
	Game.stats_changed.connect(_sync)
	_sync.call_deferred()

func _sync() -> void:
	while workers["monster"].size() < int(Game.stats["monsters"]):
		var w := Worker.new()
		w.world = world
		add_child(w)
		w.global_position = world.worker_spawn + Vector3(randf_range(-1.5, 1.5), 0, randf_range(-1, 1))
		workers["monster"].append(w)
