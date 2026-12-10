extends "res://tests/expedition_app_test.gd"
## Runs only Stage46's additive real-app assertions; the original complete
## expedition_app suite also invokes these checks before its preserved journeys.


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = OS.get_environment("TMP").path_join("stormline-stage46-app-%d" % OS.get_process_id())
	if not _folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(_folder) != OK:
		printerr("FAIL: absolute isolated TMP required")
		quit(1)
		return
	_records = _folder.path_join("best.json")
	await _storm_marker_visual_integration(_folder.path_join("campaign.json"))
	_clean_fixtures()
	print("Stormline storm marker visual integration: %d checks, %d failures; headless/Dummy; synthetic movement is labelled; no human play." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
