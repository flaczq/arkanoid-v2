class_name BackpackGrid
extends Control

signal cell_pressed(cell: Vector2i, button: int)
signal cell_released(cell: Vector2i, button: int)
signal item_hovered(item: ItemData, global_anchor: Vector2)
signal item_unhovered
signal hover_cell_changed(cell: Vector2i)
signal drag_combos_changed(combos: Array, global_anchor: Vector2)
signal drag_preview_changed(held_item: ItemData, origin: Vector2i, valid: bool, swap_item: ItemData)

const CELL_SIZE: float = 54.0
const CELL_GAP: float = 4.0
const INK_COLOR: Color = Color(0.173, 0.118, 0.086, 1.0)
const PENCIL_BORDER: Color = Color(0.557, 0.427, 0.298, 1.0)
const PAPER_UNLOCKED: Color = Color(0.992, 0.969, 0.914, 1.0)
const PAPER_LOCKED: Color = Color(0.824, 0.753, 0.624, 1.0)
const GOLD: Color = Color(0.922, 0.643, 0.125, 1.0)
const AMBER_GLOW: Color = Color(1.0, 0.78, 0.24, 1.0)
const PARCHMENT_BEVEL: Color = Color(1.0, 0.992, 0.965, 0.85)
const PANEL_INSET: Color = Color(0.902, 0.835, 0.706, 1.0)
const STEEL_BORDER: Color = Color(0.557, 0.427, 0.298, 1.0)
const BONE_TEXT: Color = Color(0.173, 0.118, 0.086, 1.0)
const CRIMSON_ACCENT: Color = Color(0.859, 0.267, 0.275, 1.0)
const AZURE_ACCENT: Color = Color(0.247, 0.588, 0.871, 1.0)
const EMERALD_ACCENT: Color = Color(0.239, 0.659, 0.357, 1.0)

var inventory_system: InventorySystem = null
var held_item: ItemData = null
var hover_cell: Vector2i = Vector2i(-1, -1)

var _hovered_item: ItemData = null
var _trigger_flashes: Dictionary = {}
var highlighted_item_ids: Dictionary = {}
var _last_drag_sig: String = ""
var _last_preview_sig: String = ""


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_STOP
	var total_w: float = float(InventorySystem.GRID_COLS) * CELL_SIZE + float(InventorySystem.GRID_COLS - 1) * CELL_GAP
	var total_h: float = float(InventorySystem.GRID_ROWS) * CELL_SIZE + float(InventorySystem.GRID_ROWS - 1) * CELL_GAP
	custom_minimum_size = Vector2(total_w, total_h)
	mouse_exited.connect(_on_mouse_exited)


func setup(p_inv: InventorySystem) -> void:
	inventory_system = p_inv
	queue_redraw()


func set_held_item(p_item: ItemData) -> void:
	held_item = p_item
	if held_item != null:
		_hovered_item = null
		item_unhovered.emit()
	_update_drag_combos()
	queue_redraw()


func set_highlighted_items(ids: Array) -> void:
	highlighted_item_ids.clear()
	for id_val in ids:
		var s: String = str(id_val)
		if not s.is_empty():
			highlighted_item_ids[s] = true
	queue_redraw()


func refresh_drag_combos() -> void:
	_update_drag_combos()


func flash_item(item_id: String) -> void:
	if item_id.is_empty():
		return
	_trigger_flashes[item_id] = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	var dirty: bool = false
	if not _trigger_flashes.is_empty():
		var to_erase: Array[String] = []
		for k: String in _trigger_flashes.keys():
			var next_v: float = float(_trigger_flashes[k]) - delta * 1.9
			if next_v <= 0.0:
				to_erase.append(k)
			else:
				_trigger_flashes[k] = next_v
		for k: String in to_erase:
			_trigger_flashes.erase(k)
		dirty = true

	if held_item != null and hover_cell.x >= 0:
		dirty = true
	if _hovered_item != null or not highlighted_item_ids.is_empty():
		dirty = true

	if dirty:
		queue_redraw()


func get_cell_rect(cell: Vector2i) -> Rect2:
	var step: float = CELL_SIZE + CELL_GAP
	return Rect2(float(cell.x) * step, float(cell.y) * step, CELL_SIZE, CELL_SIZE)


func get_item_rect(pos: Vector2i, sz: Vector2i) -> Rect2:
	var step: float = CELL_SIZE + CELL_GAP
	return Rect2(
		float(pos.x) * step,
		float(pos.y) * step,
		float(sz.x) * CELL_SIZE + float(sz.x - 1) * CELL_GAP,
		float(sz.y) * CELL_SIZE + float(sz.y - 1) * CELL_GAP
	)


func get_cell_at_local(local_pos: Vector2) -> Vector2i:
	var step: float = CELL_SIZE + CELL_GAP
	var c: int = int(floor(local_pos.x / step))
	var r: int = int(floor(local_pos.y / step))
	if c < 0 or c >= InventorySystem.GRID_COLS or r < 0 or r >= InventorySystem.GRID_ROWS:
		return Vector2i(-1, -1)
	return Vector2i(c, r)


func get_place_origin_for_held() -> Vector2i:
	if held_item == null or hover_cell.x < 0:
		return Vector2i(-1, -1)
	var sz: Vector2i = held_item.get_grid_size()
	var ox: int = hover_cell.x - int(floor(float(sz.x - 1) * 0.5))
	var oy: int = hover_cell.y - int(floor(float(sz.y - 1) * 0.5))
	ox = clampi(ox, 0, InventorySystem.GRID_COLS - sz.x)
	oy = clampi(oy, 0, InventorySystem.GRID_ROWS - sz.y)
	return Vector2i(ox, oy)


func _gui_input(event: InputEvent) -> void:
	if inventory_system == null:
		return
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		var c: Vector2i = get_cell_at_local(mm.position)
		if c != hover_cell:
			hover_cell = c
			hover_cell_changed.emit(hover_cell)
			_update_drag_combos()
			queue_redraw()
		_update_hover_item()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		var c: Vector2i = get_cell_at_local(mb.position)
		if c != hover_cell:
			hover_cell = c
			hover_cell_changed.emit(hover_cell)
		if mb.pressed:
			cell_pressed.emit(c, mb.button_index)
		else:
			cell_released.emit(c, mb.button_index)
		accept_event()


func _update_hover_item() -> void:
	if held_item != null or inventory_system == null or hover_cell.x < 0:
		if _hovered_item != null:
			_hovered_item = null
			item_unhovered.emit()
		return
	var entry: Dictionary = inventory_system.get_entry_at_cell(hover_cell)
	var found: ItemData = entry.get("item", null) as ItemData if not entry.is_empty() else null
	if found != _hovered_item:
		_hovered_item = found
		if found != null:
			var pos: Vector2i = entry.get("pos", Vector2i.ZERO)
			var rect: Rect2 = get_item_rect(pos, found.get_grid_size())
			item_hovered.emit(found, global_position + rect.position)
		else:
			item_unhovered.emit()
		queue_redraw()


func _on_mouse_exited() -> void:
	hover_cell = Vector2i(-1, -1)
	hover_cell_changed.emit(hover_cell)
	_update_drag_combos()
	if _hovered_item != null:
		_hovered_item = null
		item_unhovered.emit()
	queue_redraw()


func _update_drag_combos() -> void:
	if held_item == null or inventory_system == null or hover_cell.x < 0:
		if not _last_drag_sig.is_empty():
			_last_drag_sig = ""
			drag_combos_changed.emit([], global_position)
		if not _last_preview_sig.is_empty():
			_last_preview_sig = ""
			drag_preview_changed.emit(null, Vector2i(-1, -1), false, null)
		return
	var origin: Vector2i = get_place_origin_for_held()
	var check: Dictionary = inventory_system.can_place_on_grid(held_item, origin, held_item)
	if not bool(check.get("valid", false)):
		if not _last_drag_sig.is_empty():
			_last_drag_sig = ""
			drag_combos_changed.emit([], global_position)
		var invalid_sig: String = "invalid|%s|%s" % [held_item.id, str(origin)]
		if invalid_sig != _last_preview_sig:
			_last_preview_sig = invalid_sig
			drag_preview_changed.emit(held_item, origin, false, null)
		return
	var swap_entry: Dictionary = check.get("swap_entry", {})
	var swap_item: ItemData = swap_entry.get("item", null) as ItemData if not swap_entry.is_empty() else null
	var valid_sig: String = "valid|%s|%s|%d|%s" % [held_item.id, str(origin), held_item.rotation, swap_item.id if swap_item != null else ""]
	if valid_sig != _last_preview_sig:
		_last_preview_sig = valid_sig
		drag_preview_changed.emit(held_item, origin, true, swap_item)
	var neighbors: Array[Dictionary] = _get_synergy_highlight_items(held_item, origin, swap_item)
	var found_combos: Array = []
	var sig_parts: PackedStringArray = [str(origin), str(held_item.rotation)]
	for nb: Dictionary in neighbors:
		var nb_item: ItemData = nb.get("item", null) as ItemData
		if nb_item == null:
			continue
		var combo: Dictionary = ItemData.get_combo_between(held_item, nb_item)
		if not combo.is_empty():
			var cname: String = str(combo.get("name", ""))
			var cdesc: String = str(combo.get("desc", ""))
			found_combos.append({
				"name": cname,
				"desc": cdesc,
				"partner": nb_item.display_name,
				"held_name": held_item.display_name,
			})
			sig_parts.append("%s:%s" % [nb_item.id, cname])
	var new_sig: String = "|".join(sig_parts) if not found_combos.is_empty() else ""
	if new_sig != _last_drag_sig:
		_last_drag_sig = new_sig
		var preview_rect: Rect2 = get_item_rect(origin, held_item.get_grid_size())
		drag_combos_changed.emit(found_combos, global_position + preview_rect.position)


func _draw() -> void:
	if inventory_system == null:
		return

	# 0. Warm Cozy Rectangular Backpack Frame (drawn behind grid cells)
	_draw_backpack_frame()

	# 1. Warm Cozy Cream Grid Cells (6x5 rectangular grid)
	for r in InventorySystem.GRID_ROWS:
		for c in InventorySystem.GRID_COLS:
			var cell := Vector2i(c, r)
			var rect: Rect2 = get_cell_rect(cell)
			if inventory_system.is_cell_unlocked(cell):
				draw_rect(rect, PAPER_UNLOCKED, true)
				draw_rect(rect, PENCIL_BORDER, false, 1.2)
				var tl := rect.position + Vector2(2.0, 2.0)
				var top_right := Vector2(rect.end.x - 2.0, rect.position.y + 2.0)
				var bl := Vector2(rect.position.x + 2.0, rect.end.y - 2.0)
				var br := rect.end - Vector2(2.0, 2.0)
				draw_line(tl, top_right, PARCHMENT_BEVEL, 1.2)
				draw_line(tl, bl, PARCHMENT_BEVEL, 1.2)
				draw_line(bl, br, Color(0.557, 0.427, 0.298, 0.28), 1.0)
				draw_line(top_right, br, Color(0.557, 0.427, 0.298, 0.28), 1.0)
			else:
				draw_rect(rect, PAPER_LOCKED, true)
				draw_rect(rect, Color(PENCIL_BORDER.r, PENCIL_BORDER.g, PENCIL_BORDER.b, 0.65), false, 1.0)
				var hatch_col := Color(0.557, 0.427, 0.298, 0.28)
				var x0: float = rect.position.x
				var y0: float = rect.position.y
				var w: float = rect.size.x
				var h: float = rect.size.y
				for offset in [12.0, 24.0, 36.0]:
					draw_line(Vector2(x0 + offset, y0 + 2.0), Vector2(x0 + 2.0, y0 + offset), hatch_col, 1.0)
					draw_line(Vector2(x0 + w - 2.0, y0 + offset), Vector2(x0 + offset, y0 + h - 2.0), hatch_col, 1.0)
				for offset in [14.0, 30.0]:
					draw_line(Vector2(x0 + w - offset, y0 + 2.0), Vector2(x0 + w - 2.0, y0 + offset), Color(0.557, 0.427, 0.298, 0.18), 0.9)
					draw_line(Vector2(x0 + 2.0, y0 + h - offset), Vector2(x0 + offset, y0 + h - 2.0), Color(0.557, 0.427, 0.298, 0.18), 0.9)
				var rivet_col := Color(0.557, 0.427, 0.298, 0.55)
				draw_circle(Vector2(x0 + 5.0, y0 + 5.0), 1.6, rivet_col)
				draw_circle(Vector2(x0 + w - 5.0, y0 + 5.0), 1.6, rivet_col)
				draw_circle(Vector2(x0 + 5.0, y0 + h - 5.0), 1.6, rivet_col)
				draw_circle(Vector2(x0 + w - 5.0, y0 + h - 5.0), 1.6, rivet_col)

	# 2. Placed Items: Bright sunlit cream cards per item (no internal cell lines)
	var font: Font = CartoonThemeFactory.create_body_font()
	var linked_items: Dictionary = {}
	if _hovered_item != null:
		for link: Dictionary in inventory_system.stats.synergy_links:
			var f_item: ItemData = link.get("from_item", null) as ItemData
			var t_item: ItemData = link.get("to_item", null) as ItemData
			if f_item == _hovered_item and t_item != null:
				linked_items[t_item] = true
			elif t_item == _hovered_item and f_item != null:
				linked_items[f_item] = true

	var pulse_t: float = 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.007)
	for entry: Dictionary in inventory_system.placed_items:
		var item: ItemData = entry.get("item", null) as ItemData
		if item == null:
			continue
		var pos: Vector2i = entry.get("pos", Vector2i.ZERO)
		var gsz: Vector2i = item.get_grid_size()
		var rect: Rect2 = get_item_rect(pos, gsz)
		var r_col: Color = ItemGlyphs.get_rarity_color(item.rarity)
		var bg: Color = PAPER_UNLOCKED.lerp(r_col, 0.16)
		var is_linked_glow: bool = linked_items.has(item) or highlighted_item_ids.has(item.id)
		var border: Color = INK_COLOR if item == _hovered_item else (AMBER_GLOW if is_linked_glow else r_col)

		# Warm drop shadow
		draw_rect(Rect2(rect.position + Vector2(2.0, 2.5), rect.size), Color(0.173, 0.118, 0.086, 0.18), true)
		# Bright sunlit item card fill
		draw_rect(rect, bg, true)
		# Warm bevel highlight & soft bottom/right edge
		draw_line(rect.position + Vector2(2.0, 2.0), Vector2(rect.end.x - 2.0, rect.position.y + 2.0), PARCHMENT_BEVEL, 1.2)
		draw_line(rect.position + Vector2(2.0, 2.0), Vector2(rect.position.x + 2.0, rect.end.y - 2.0), PARCHMENT_BEVEL, 1.2)
		draw_line(Vector2(rect.position.x + 2.0, rect.end.y - 2.0), rect.end - Vector2(2.0, 2.0), Color(0.557, 0.427, 0.298, 0.26), 1.2)
		draw_line(Vector2(rect.end.x - 2.0, rect.position.y + 2.0), rect.end - Vector2(2.0, 2.0), Color(0.557, 0.427, 0.298, 0.26), 1.2)
		# Crisp 2.2px rarity/hover outer border
		draw_rect(rect, border, false, 2.2)

		if is_linked_glow:
			draw_rect(rect, Color(AMBER_GLOW.r, AMBER_GLOW.g, AMBER_GLOW.b, 0.20 * pulse_t), true)
			draw_rect(rect.grow(1.5), Color(AMBER_GLOW.r, AMBER_GLOW.g, AMBER_GLOW.b, 0.90 * pulse_t), false, 2.5)

		var glyph_dim: float = minf(rect.size.x, rect.size.y) * 0.78
		ItemGlyphs.draw_item_glyph(self, item.slot_type, rect.get_center(), glyph_dim, Color(1.0, 1.0, 1.0, 1.0), item.rotation)

		var fl: float = float(_trigger_flashes.get(item.id, 0.0))
		# Warm amber/gold burst on trigger
		if fl > 0.0:
			draw_rect(rect, Color(AMBER_GLOW.r, AMBER_GLOW.g, AMBER_GLOW.b, fl * 0.36), true)
			draw_rect(rect.grow((1.0 - fl) * 5.0), Color(GOLD.r, GOLD.g, GOLD.b, fl), false, 3.0)

		var hits: int = int(inventory_system.stats.item_star_hits.get(item.id, 0))
		if hits > 0:
			draw_string(font, rect.position + Vector2(rect.size.x - 15.0, 13.0), "★", HORIZONTAL_ALIGNMENT_RIGHT, 14.0, 12, GOLD)

	# 3. Placement preview (unified outline), conflict highlight & live neighbor synergy highlights
	if held_item != null and hover_cell.x >= 0:
		var origin: Vector2i = get_place_origin_for_held()
		var check: Dictionary = inventory_system.can_place_on_grid(held_item, origin, held_item)
		var valid: bool = bool(check.get("valid", false))
		var reason: String = str(check.get("reason", ""))
		var swap_entry: Dictionary = check.get("swap_entry", {})
		var is_swap: bool = not swap_entry.is_empty()
		var swap_item: ItemData = swap_entry.get("item", null) as ItemData if is_swap else null
		var preview_rect: Rect2 = get_item_rect(origin, held_item.get_grid_size())
		var p_col: Color = AZURE_ACCENT if (valid and is_swap) else (EMERALD_ACCENT if valid else CRIMSON_ACCENT)

		if reason == "duplicate_type":
			var conflict_entry: Dictionary = check.get("conflict_entry", {})
			if not conflict_entry.is_empty():
				var c_item: ItemData = conflict_entry.get("item", null) as ItemData
				var c_pos: Vector2i = conflict_entry.get("pos", Vector2i.ZERO)
				if c_item != null:
					var c_rect: Rect2 = get_item_rect(c_pos, c_item.get_grid_size())
					var pulse: float = 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.008)
					var warn_col := Color(CRIMSON_ACCENT.r, CRIMSON_ACCENT.g, CRIMSON_ACCENT.b, pulse)
					draw_rect(c_rect.grow(2.0), Color(warn_col.r, warn_col.g, warn_col.b, 0.16 * pulse), true)
					draw_rect(c_rect.grow(2.0), warn_col, false, 2.5)

		if valid:
			var neighbors: Array[Dictionary] = _get_synergy_highlight_items(held_item, origin, swap_item)
			var combo_pulse: float = 0.65 + 0.35 * sin(float(Time.get_ticks_msec()) * 0.010)
			var beam_gold := Color(0.961, 0.773, 0.259, 1.0) # #F5C542
			var src_center: Vector2 = preview_rect.get_center()
			for nb: Dictionary in neighbors:
				var nb_item: ItemData = nb.get("item", null) as ItemData
				var nb_pos: Vector2i = nb.get("pos", Vector2i.ZERO)
				var nb_rect: Rect2 = get_item_rect(nb_pos, nb_item.get_grid_size())
				draw_rect(nb_rect, Color(beam_gold.r, beam_gold.g, beam_gold.b, 0.22 * combo_pulse), true)
				draw_rect(nb_rect, beam_gold, false, 3.0)
				# Pulsing golden combo beam connecting held item center to partner center
				var dst_center: Vector2 = nb_rect.get_center()
				draw_line(src_center, dst_center, Color(beam_gold.r, beam_gold.g, beam_gold.b, 0.36 * combo_pulse), 9.0, true)
				draw_line(src_center, dst_center, Color(beam_gold.r, beam_gold.g, beam_gold.b, 0.95 * combo_pulse), 4.0, true)
				var mid: Vector2 = src_center.lerp(dst_center, 0.5)
				draw_circle(mid, 10.5, Color(0.13, 0.10, 0.08, 0.96))
				draw_arc(mid, 10.5, 0.0, TAU, 24, beam_gold, 2.2, true)
				draw_string(font, mid + Vector2(-7.0, 5.5), "★", HORIZONTAL_ALIGNMENT_CENTER, 14.0, 14, beam_gold)

		# Clean unified held-item preview outline
		draw_rect(preview_rect, Color(p_col.r, p_col.g, p_col.b, 0.20), true)
		draw_rect(preview_rect, p_col, false, 2.2)
		if held_item.has_adjacency_synergy():
			_draw_synergy_stars(held_item, origin, font)
	elif _hovered_item != null and _hovered_item.has_adjacency_synergy():
		var hov_entry: Dictionary = inventory_system.get_entry_for_item(_hovered_item)
		if not hov_entry.is_empty():
			_draw_synergy_stars(_hovered_item, hov_entry.get("pos", Vector2i.ZERO), font)


func _draw_backpack_frame() -> void:
	var frame_rect := Rect2(Vector2.ZERO, size).grow(6.0)
	var shadow_rect := Rect2(frame_rect.position + Vector2(2.0, 3.0), frame_rect.size)
	draw_rect(shadow_rect, Color(INK_COLOR.r, INK_COLOR.g, INK_COLOR.b, 0.16), true)
	draw_rect(frame_rect, Color(0.969, 0.925, 0.831, 1.0), true) # #F7ECD4
	draw_rect(frame_rect.grow(-2.0), PANEL_INSET, true) # #E6D5B4
	draw_rect(frame_rect, INK_COLOR, false, 2.2) # #2C1E16
	draw_rect(frame_rect.grow(-2.5), Color(PENCIL_BORDER.r, PENCIL_BORDER.g, PENCIL_BORDER.b, 0.45), false, 1.0)
	var rivet_col := Color(PENCIL_BORDER.r, PENCIL_BORDER.g, PENCIL_BORDER.b, 0.72)
	for pt: Vector2 in [
		frame_rect.position + Vector2(6.0, 6.0),
		Vector2(frame_rect.end.x - 6.0, frame_rect.position.y + 6.0),
		Vector2(frame_rect.position.x + 6.0, frame_rect.end.y - 6.0),
		frame_rect.end - Vector2(6.0, 6.0),
	]:
		draw_circle(pt, 2.0, rivet_col)


func _get_synergy_highlight_items(item: ItemData, origin: Vector2i, swap_item: ItemData) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if item == null or inventory_system == null:
		return result
	for entry: Dictionary in inventory_system.placed_items:
		var other: ItemData = entry.get("item", null) as ItemData
		if other == null or other == item or other == swap_item:
			continue
		var o_pos: Vector2i = entry.get("pos", Vector2i.ZERO)
		if ItemData.are_items_adjacent(item, origin, other, o_pos) and not ItemData.get_combo_between(item, other).is_empty():
			result.append(entry)
	return result


func _draw_synergy_stars(item: ItemData, origin: Vector2i, font: Font) -> void:
	for off: Vector2i in item.get_synergy_star_offsets():
		var sc: Vector2i = origin + off
		if sc.x < 0 or sc.x >= InventorySystem.GRID_COLS or sc.y < 0 or sc.y >= InventorySystem.GRID_ROWS:
			continue
		if not inventory_system.is_cell_in_shape(sc):
			continue
		var r: Rect2 = get_cell_rect(sc)
		var target_entry: Dictionary = inventory_system.get_entry_at_cell(sc)
		var active: bool = false
		if not target_entry.is_empty():
			var dst: ItemData = target_entry.get("item", null) as ItemData
			if dst != null and dst != item:
				active = ItemData.items_synergize(item, dst)
		var star_col: Color = GOLD if active else Color(0.557, 0.427, 0.298, 0.55)
		var star_sz: int = 18 if active else 14
		draw_string(font, r.get_center() + Vector2(-7.0, 6.0), "★", HORIZONTAL_ALIGNMENT_CENTER, 16.0, star_sz, star_col)
