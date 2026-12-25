extends RefCounted
## Work shared out over all the computer's cores: job(0 .. n - 1).
##   Crew.all(job, n, "what")                      waits until it's done
##   Crew.start(job, n, "what", high, kinds)       returns the group's id for WorkerThreadPool.wait_for_group_task_completion()
## Always use this, never WorkerThreadPool.add_group_task directly. Godot (4.7.2, gdscript_vm.cpp OPCODE_OPERATOR) prepares an untyped
## sum like `list[0] * 4` the first time it runs, and marks it ready before it is: a second core in the same line at that moment
## calls nothing and the game is gone (it happened in the gloves on 2026-12-25). So the first piece is done alone, and the others
## start when every line in it has run once. `kinds`: which pieces run different code (one number a piece); the first of each goes alone.

class First extends RefCounted:
	var _m := Mutex.new()
	var _warm := false
	var _job: Callable

	func run(i: int) -> void:
		_m.lock()                      # (also makes sure this core sees what the first one wrote)
		var alone := not _warm
		if alone:
			_job.call(i)
			_warm = true
		_m.unlock()
		if not alone:
			_job.call(i)


static func start(job: Callable, n: int, what := "", high := true, kinds := PackedInt32Array()) -> int:
	var gates := {}
	var by: Array[First] = []
	for i in n:
		var k: int = kinds[i] if i < kinds.size() else 0
		if not gates.has(k):
			var f := First.new()
			f._job = job
			gates[k] = f
		by.append(gates[k])
	return WorkerThreadPool.add_group_task(func(i: int) -> void: by[i].run(i), n, -1, high, what)


static func all(job: Callable, n: int, what := "", high := true) -> void:
	if n > 0:
		WorkerThreadPool.wait_for_group_task_completion(start(job, n, what, high))
