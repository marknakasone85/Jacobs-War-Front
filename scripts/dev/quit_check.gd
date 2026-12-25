extends SceneTree
## Does the game really close while jobs are still waiting for a worker thread? (Settings.quit_game says why it might not.)
##   godot --headless --path . -s res://scripts/dev/quit_check.gd                 must close by itself after about 2 s
##   ... -- --raw                                                                 the engine alone: it stays open for ever
##   ... -- --button                                                              the window's own close button instead of our function
func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	for i in 20:
		WorkerThreadPool.add_task(func() -> void: OS.delay_msec(300), false, "slow")
	print("QUIT now")
	if "--raw" in OS.get_cmdline_user_args():
		quit()
	elif "--button" in OS.get_cmdline_user_args():
		root.propagate_notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	else:
		root.get_node("Settings").quit_game()
