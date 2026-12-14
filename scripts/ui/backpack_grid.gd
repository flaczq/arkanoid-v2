class_name BackpackGrid
extends Control

signal cell_pressed(cell: Vector2i, button: int)
signal cell_released(cell: Vector2i, button: int)
signal item_hovered(item: ItemData, global_anchor: Vector2)
signal item_unhovered
signal hover_cell_changed(cell: Vector2i)
signal drag_combos_changed(combos: Array, global_anchor: Vector2)

const CELL_SIZE: float = 50.0
const CELL_GAP: float = 4.0
const INK_COLOR: Color = Color(0.06, 0.065, 0.085, 1.0)
const GOLD: Color = Color(0.92, 0.76, 0.34, 1.0)
const BRASS: Color = Color(0.68, 0.56, 0.34, 1.0)
const PARCHMENT_BEVEL: Color = Color(0.95, 0.91, 0.80, 0.24)

var inventory_system: InventorySystem = null
var held_item: ItemData = null
var hover_cell: Vector2i = Vector2i(-1, -1)

var _hovered_item: ItemData = null
var _trigger_flashes: Dictionary = {}
var highlighted_item_ids: Dictionary = {}
var _last_drag_sig: String = ""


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

	if inventory_system != null and inventory_system.sweep_active:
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
	if held_item == null or inventory_system == null or hover_cell.x < 0 or inventory_system.is_backpack_locked():
		if not _last_drag_sig.is_empty():
			_last_drag_sig = ""
			drag_combos_changed.emit([], global_position)
		return
	var origin: Vector2i = get_place_origin_for_held()
	var check: Dictionary = inventory_system.can_place_on_grid(held_item, origin, held_item)
	if not bool(check.get("valid", false)):
		if not _last_drag_sig.is_empty():
			_last_drag_sig = ""
			drag_combos_changed.emit([], global_position)
		return
	var swap_entry: Dictionary = check.get("swap_entry", {})
	var swap_item: ItemData = swap_entry.get("item", null) as ItemData if not swap_entry.is_empty() else null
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

	# 1. Clean Dark Tabletop slate grid cells (unlocked vs locked with recessed craft & hatch)
	for r in InventorySystem.GRID_ROWS:
		for c in InventorySystem.GRID_COLS:
			var cell := Vector2i(c, r)
			var rect: Rect2 = get_cell_rect(cell)
			if inventory_system.is_cell_unlocked(cell):
				draw_rect(rect, Color(0.095, 0.105, 0.145, 1.0), true)
				draw_rect(rect, Color(0.24, 0.22, 0.20, 0.95), false, 1.2)
				var tl := rect.position + Vector2(2.0, 2.0)
				var tr := Vector2(rect.end.x - 2.0, rect.position.y + 2.0)
				var bl := Vector2(rect.position.x + 2.0, rect.end.y - 2.0)
				var br := rect.end - Vector2(2.0, 2.0)
				draw_line(tl, tr, Color(0.03, 0.035, 0.05, 0.60), 1.5)
				draw_line(tl, bl, Color(0.03, 0.035, 0.05, 0.60), 1.5)
				draw_line(bl, br, Color(0.32, 0.29, 0.25, 0.26), 1.0)
				draw_line(tr, br, Color(0.32, 0.29, 0.25, 0.26), 1.0)
			else:
				draw_rect(rect, Color(0.052, 0.056, 0.075, 0.78), true)
				draw_rect(rect, Color(0.14, 0.13, 0.13, 0.65), false, 1.0)
				var hatch_col := Color(0.18, 0.17, 0.18, 0.30)
				var x0: float = rect.position.x
				var y0: float = rect.position.y
				var w: float = rect.size.x
				var h: float = rect.size.y
				for offset in [16.0, 32.0, 48.0]:
					draw_line(Vector2(x0 + offset, y0 + 2.0), Vector2(x0 + 2.0, y0 + offset), hatch_col, 1.0)
					draw_line(Vector2(x0 + w - 2.0, y0 + offset), Vector2(x0 + offset, y0 + h - 2.0), hatch_col, 1.0)

	# 2. Placed Relics: ONE unified sculpted tabletop tile per item (no internal cell lines)
	var font: Font = CartoonThemeFactory.create_body_font()
	var step: float = CELL_SIZE + CELL_GAP
	var is_locked_phase: bool = inventory_system.is_backpack_locked()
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
		var bg := Color(0.118, 0.128, 0.172, 1.0).lerp(r_col, 0.14)
		var is_linked_glow: bool = linked_items.has(item) or highlighted_item_ids.has(item.id)
		var border: Color = Color(0.96, 0.94, 0.88, 1.0) if item == _hovered_item else (GOLD if is_linked_glow else r_col)

		# Soft drop shadow
		draw_rect(Rect2(rect.position + Vector2(2.0, 2.5), rect.size), Color(0.02, 0.02, 0.03, 0.45), true)
		# Unified sculpted tile fill
		draw_rect(rect, bg, true)
		# Subtle warm-parchment top/left bevel & dark bottom/right bevel
		draw_line(rect.position + Vector2(2.0, 2.0), Vector2(rect.end.x - 2.0, rect.position.y + 2.0), PARCHMENT_BEVEL, 1.5)
		draw_line(rect.position + Vector2(2.0, 2.0), Vector2(rect.position.x + 2.0, rect.end.y - 2.0), PARCHMENT_BEVEL, 1.5)
		draw_line(Vector2(rect.position.x + 2.0, rect.end.y - 2.0), rect.end - Vector2(2.0, 2.0), Color(0.03, 0.03, 0.04, 0.55), 1.5)
		draw_line(Vector2(rect.end.x - 2.0, rect.position.y + 2.0), rect.end - Vector2(2.0, 2.0), Color(0.03, 0.03, 0.04, 0.55), 1.5)
		# Crisp brass/rarity outer border
		draw_rect(rect, border, false, 2.0)

		if is_linked_glow:
			draw_rect(rect, Color(GOLD.r, GOLD.g, GOLD.b, 0.16 * pulse_t), true)
			draw_rect(rect.grow(1.5), Color(GOLD.r, GOLD.g, GOLD.b, 0.85 * pulse_t), false, 2.5)

		var glyph_dim: float = minf(rect.size.x, rect.size.y) * 0.78
		ItemGlyphs.draw_item_glyph(self, item.slot_type, rect.get_center(), glyph_dim, Color(0.96, 0.94, 0.90, 1.0), item.rotation)

		var fl: float = float(_trigger_flashes.get(item.id, 0.0))
		if is_locked_phase and fl <= 0.05:
			# Dim non-firing items slightly with a clean lock tint during SWEEP
			draw_rect(rect, Color(0.04, 0.045, 0.065, 0.34), true)

		# Bright warm-gold glow frame burst on trigger
		if fl > 0.0:
			draw_rect(rect, Color(1.0, 0.88, 0.42, fl * 0.38), true)
			draw_rect(rect.grow((1.0 - fl) * 6.0), Color(1.0, 0.90, 0.48, fl), false, 3.0)

		var hits: int = int(inventory_system.stats.item_star_hits.get(item.id, 0))
		if hits > 0:
			draw_string(font, rect.position + Vector2(rect.size.x - 15.0, 13.0), "★", HORIZONTAL_ALIGNMENT_RIGHT, 14.0, 12, GOLD)

	# 4. 2-Phase Bazaar Sweep Header & Beam
	if inventory_system.sweep_active:
		var active_cols: int = inventory_system.get_active_sweep_cols()
		var max_x: float = float(active_cols) * step - CELL_GAP
		if inventory_system.sweep_phase == InventorySystem.SweepPhase.ARRANGE:
			var prog: float = inventory_system.get_arrange_progress()
			var rem_w: float = max_x * (1.0 - prog)
			draw_rect(Rect2(0.0, -5.0, max_x, 3.5), Color(0.11, 0.11, 0.13, 0.85), true)
			if rem_w > 0.5:
				draw_rect(Rect2(0.0, -5.0, rem_w, 3.5), Color(0.86, 0.70, 0.34, 0.92), true)
			# Subtle waiting marker parked at x = 0
			draw_line(Vector2(0.0, -2.0), Vector2(0.0, size.y + 2.0), Color(0.86, 0.70, 0.34, 0.38), 2.0)
		else:
			var sweep_x: float = clampf(inventory_system.get_sweep_col_f() * step, 0.0, max_x)
			draw_rect(Rect2(0.0, -5.0, max_x, 3.5), Color(0.11, 0.11, 0.13, 0.85), true)
			if sweep_x > 0.5:
				draw_rect(Rect2(0.0, -5.0, sweep_x, 3.5), Color(1.0, 0.86, 0.38, 0.95), true)

			var trail_w: float = minf(28.0, sweep_x)
			if trail_w > 1.0:
				draw_rect(Rect2(sweep_x - trail_w, 0.0, trail_w, size.y), Color(0.95, 0.78, 0.32, 0.08), true)
				var inner_trail: float = minf(10.0, sweep_x)
				draw_rect(Rect2(sweep_x - inner_trail, 0.0, inner_trail, size.y), Color(1.0, 0.86, 0.38, 0.16), true)

			# Glowing vertical golden activation beam
			draw_line(Vector2(sweep_x, -2.0), Vector2(sweep_x, size.y + 2.0), Color(0.96, 0.76, 0.28, 0.36), 7.0)
			draw_line(Vector2(sweep_x, -2.0), Vector2(sweep_x, size.y + 2.0), Color(1.0, 0.92, 0.52, 0.96), 2.5)

	# 5. Placement preview (unified outline), conflict highlight & live neighbor synergy highlights
	if held_item != null and hover_cell.x >= 0:
		var origin: Vector2i = get_place_origin_for_held()
		var check: Dictionary = inventory_system.can_place_on_grid(held_item, origin, held_item)
		var valid: bool = (not is_locked_phase) and bool(check.get("valid", false))
		var reason: String = "locked_sweep" if is_locked_phase else str(check.get("reason", ""))
		var swap_entry: Dictionary = check.get("swap_entry", {})
		var is_swap: bool = not swap_entry.is_empty()
		var swap_item: ItemData = swap_entry.get("item", null) as ItemData if is_swap else null
		var preview_rect: Rect2 = get_item_rect(origin, held_item.get_grid_size())
		var p_col: Color = Color(0.36, 0.82, 0.96, 1.0) if (valid and is_swap) else (Color(0.32, 0.86, 0.52, 1.0) if valid else Color(0.84, 0.30, 0.34, 1.0))

		if reason == "duplicate_type":
			var conflict_entry: Dictionary = check.get("conflict_entry", {})
			if not conflict_entry.is_empty():
				var c_item: ItemData = conflict_entry.get("item", null) as ItemData
				var c_pos: Vector2i = conflict_entry.get("pos", Vector2i.ZERO)
				if c_item != null:
					var c_rect: Rect2 = get_item_rect(c_pos, c_item.get_grid_size())
					var pulse: float = 0.55 + 0.45 * sin(float(Time.get_ticks_msec()) * 0.008)
					var warn_col := Color(0.96, 0.42, 0.24, pulse)
					draw_rect(c_rect.grow(2.0), Color(warn_col.r, warn_col.g, warn_col.b, 0.16 * pulse), true)
					draw_rect(c_rect.grow(2.0), warn_col, false, 2.5)

		if valid:
			var neighbors: Array[Dictionary] = _get_synergy_highlight_items(held_item, origin, swap_item)
			for nb: Dictionary in neighbors:
				var nb_item: ItemData = nb.get("item", null) as ItemData
				var nb_pos: Vector2i = nb.get("pos", Vector2i.ZERO)
				var nb_rect: Rect2 = get_item_rect(nb_pos, nb_item.get_grid_size())
				draw_rect(nb_rect, Color(GOLD.r, GOLD.g, GOLD.b, 0.22), true)
				draw_rect(nb_rect, GOLD, false, 3.0)

		# Clean unified held-item preview outline
		draw_rect(preview_rect, Color(p_col.r, p_col.g, p_col.b, 0.20), true)
		draw_rect(preview_rect, p_col, false, 2.2)
		if held_item.has_adjacency_synergy():
			_draw_synergy_stars(held_item, origin, font)
	elif _hovered_item != null and _hovered_item.has_adjacency_synergy():
		var hov_entry: Dictionary = inventory_system.get_entry_for_item(_hovered_item)
		if not hov_entry.is_empty():
			_draw_synergy_stars(_hovered_item, hov_entry.get("pos", Vector2i.ZERO), font)


func _get_synergy_highlight_items(item: ItemData, origin: Vector2i, swap_item: ItemData) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if item == null or inventory_system == null or not item.is_relic():
		return result
	for entry: Dictionary in inventory_system.placed_items:
		var other: ItemData = entry.get("item", null) as ItemData
		if other == null or other == item or other == swap_item or not other.is_relic():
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
		var r: Rect2 = get_cell_rect(sc)
		var target_entry: Dictionary = inventory_system.get_entry_at_cell(sc)
		var active: bool = false
		if not target_entry.is_empty():
			var dst: ItemData = target_entry.get("item", null) as ItemData
			if dst != null and dst != item:
				active = ItemData.items_synergize(item, dst)
		var star_col: Color = GOLD if active else Color(0.92, 0.90, 0.88, 0.50)
		var star_sz: int = 18 if active else 14
		draw_string(font, r.get_center() + Vector2(-7.0, 6.0), "★", HORIZONTAL_ALIGNMENT_CENTER, 16.0, star_sz, star_col)
