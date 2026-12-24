# godot --headless --path . --script tools/ext_test.gd : does the simulation load and answer?
extends SceneTree
func _init() -> void:
	var s = ClassDB.instantiate("TerrainSim")
	print("class: ", s, " new: ", s.cmd("new 3 192"))
	var t := Time.get_ticks_msec()
	while float(s.cmd("time")) < 600: s.cmd("run 10 20")
	print("10 min in %d ms  " % (Time.get_ticks_msec() - t), s.cmd("stats"))
	t = Time.get_ticks_usec()
	var g: PackedByteArray = s.buf("ground"); print("ground ", g.size(), " ", Time.get_ticks_usec() - t, "us"); t = Time.get_ticks_usec()
	var b: PackedFloat32Array = s.buf("sprites 0 0 191 191 1.0").to_float32_array(); print("sprites ", b.size() / 16.0, " ", Time.get_ticks_usec() - t, "us")
	print(s.cmd("info 96 96")); print(s.cmd("events 3")); print(JSON.parse_string(s.cmd("colonies")).size(), " ", s.cmd("save " + OS.get_user_data_dir() + "/test.sav"), " ", s.cmd("load " + OS.get_user_data_dir() + "/test.sav"))
	DirAccess.remove_absolute(OS.get_user_data_dir() + "/test.sav"); quit()
