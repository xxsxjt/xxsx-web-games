extends RefCounted
## UI-only composition from one public snapshot. No observer/model/disk access.
const Motion = preload("res://src/navigation_motion.gd")
const Clearance = preload("res://src/navigation_clearance.gd")


static func compose(public: Dictionary, navigation: Dictionary, leg: Dictionary, approach: Dictionary) -> Dictionary:
	var active: bool = navigation.get("active") is bool and bool(navigation.get("active"))
	var stamp: Variant = public.get("time")
	var timed: bool = (stamp is int or stamp is float) and is_finite(float(stamp))
	var waypoint: Dictionary = {"available": active, "text": String(navigation.get("summary", "公开航点不可用")) + "\n" + String(navigation.get("detail", "仅公开参考；仍须手动驾驶。"))}
	var leg_copy: Dictionary = leg.duplicate(true) if active and not leg.is_empty() else {"available": false, "reason": "unselected", "text": "航段参考未建立 · 请选点"}
	var approach_copy: Dictionary = approach.duplicate(true) if active and not approach.is_empty() else {"state": "unselected", "reason": "unselected", "text": "距变未建立 · 请选点"}
	return {"time": stamp if timed else null, "time_text": ("模拟时刻 %.3f s" % float(stamp) if timed else "模拟时刻不可用") + " · 暂停中读数冻结",
		"navigation": navigation.duplicate(true), "waypoint": waypoint,
		"leg": leg_copy, "approach": approach_copy,
		"motion": Motion.project(public, navigation), "clearance": Clearance.project(public, navigation)}
