extends RefCounted
## Local popup presentation only. Rows and handles are detached scalar projections;
## the radar alone owns the snapshot, semantic validation and active selection.


static func popup_invalidated(available: Array[Dictionary], displayed: Array[Dictionary]) -> bool:
	if available.is_empty() or displayed.is_empty():
		return true
	return available[0].handle.context != displayed[0].handle.context


## An open native popup must keep the mapping that its user actually saw.
static func rows_for_refresh(available: Array[Dictionary], displayed: Array[Dictionary], popup_open: bool) -> Array[Dictionary]:
	if popup_open and not popup_invalidated(available, displayed):
		return displayed.duplicate(true)
	return available.duplicate(true)


## Copy again at activation; no callback may give away its frozen row containers.
## The caller resolves this semantic handle against the radar's current snapshot.
static func handle_at(rows: Array[Dictionary], index: int) -> Dictionary:
	if index <= 0 or index > rows.size():
		return {}
	return rows[index - 1].handle.duplicate(true)
