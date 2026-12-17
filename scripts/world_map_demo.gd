extends Control

## Standalone World Map + Minimap Projection Starter (Godot 4.6, MIT)
## Controls:
## - Left-drag: Pan world map
## - Mouse wheel: Zoom in/out
## - Shift + Left-click: Place a custom pin
## - Filter buttons (top bar): Toggle POI categories

const WORLD_SIZE := Vector2(2048.0, 1440.0)
const MINIMAP_RECT := Rect2(968.0, 488.0, 288.0, 204.0)

var camera_center := Vector2(1024.0, 720.0)
var zoom_level := 0.78
var dragging := false
var last_mouse := Vector2.ZERO
var active_filter := "all"
var hovered_idx := -1
var custom_pin_counter := 1

var pois: Array[Dictionary] = [
	{"name": "Alderhaven Port", "category": "town", "pos": Vector2(610, 860), "color": Color("#d9822b")},
	{"name": "Sunken Crypt", "category": "dungeon", "pos": Vector2(1290, 520), "color": Color("#c0392b")},
	{"name": "Pinewatch Camp", "category": "camp", "pos": Vector2(880, 620), "color": Color("#2e8b57")},
	{"name": "Lantern Spire", "category": "shrine", "pos": Vector2(1480, 910), "color": Color("#5b7cfa")},
	{"name": "West Ferry Dock", "category": "town", "pos": Vector2(460, 580), "color": Color("#d9822b")},
	{"name": "Obsidian Vault", "category": "dungeon", "pos": Vector2(1140, 1020), "color": Color("#c0392b")},
	{"name": "Whispering Shrine", "category": "shrine", "pos": Vector2(780, 390), "color": Color("#5b7cfa")},
]

var player_world_pos := Vector2(960.0, 730.0)
var _capture_frames := 0
var _capture_path := ""

func _ready() -> void:
	_build_hud()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture="):
			_capture_path = arg.substr(10)
			_capture_frames = 4
	queue_redraw()

func _process(_delta: float) -> void:
	if _capture_frames > 0:
		_capture_frames -= 1
		queue_redraw()
		if _capture_frames == 0 and _capture_path != "":
			var img := get_viewport().get_texture().get_image()
			img.save_png(_capture_path)
			get_tree().quit()

func _build_hud() -> void:
	var bar := PanelContainer.new()
	bar.position = Vector2(20, 18)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.11, 0.14, 0.19, 0.90)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.border_color = Color(0.76, 0.65, 0.45, 0.7)
	style.set_border_width_all(2)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	bar.add_theme_stylebox_override("panel", style)
	add_child(bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	bar.add_child(hbox)

	var title := Label.new()
	title.text = "WORLD MAP  |  Filter:"
	title.add_theme_color_override("font_color", Color("#f4e8cf"))
	hbox.add_child(title)

	for cat in ["all", "town", "dungeon", "camp", "shrine"]:
		var btn := Button.new()
		btn.text = cat.capitalize()
		btn.pressed.connect(func() -> void:
			active_filter = cat
			queue_redraw()
		)
		hbox.add_child(btn)

	var hint := Label.new()
	hint.text = "  Drag: Pan  •  Wheel: Zoom  •  Shift+Click: Add Pin"
	hint.add_theme_color_override("font_color", Color("#b8c4d4"))
	hbox.add_child(hint)

func world_to_screen(wpos: Vector2) -> Vector2:
	return (wpos - camera_center) * zoom_level + size * 0.5

func screen_to_world(spos: Vector2) -> Vector2:
	return (spos - size * 0.5) / zoom_level + camera_center

func world_to_minimap(wpos: Vector2) -> Vector2:
	var norm := Vector2(
		clampf(wpos.x / WORLD_SIZE.x, 0.0, 1.0),
		clampf(wpos.y / WORLD_SIZE.y, 0.0, 1.0)
	)
	return MINIMAP_RECT.position + norm * MINIMAP_RECT.size

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			zoom_level = clampf(zoom_level * 1.12, 0.45, 2.2)
			queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			zoom_level = clampf(zoom_level / 1.12, 0.45, 2.2)
			queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.shift_pressed:
				var wp := screen_to_world(mb.position)
				pois.append({
					"name": "Custom Pin #%d" % custom_pin_counter,
					"category": "camp",
					"pos": wp.clamp(Vector2(60, 60), WORLD_SIZE - Vector2(60, 60)),
					"color": Color("#e65c4f")
				})
				custom_pin_counter += 1
				queue_redraw()
			else:
				dragging = mb.pressed
				last_mouse = mb.position
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if dragging:
			camera_center -= (mm.position - last_mouse) / zoom_level
			camera_center = camera_center.clamp(Vector2(200, 150), WORLD_SIZE - Vector2(200, 150))
			last_mouse = mm.position
			queue_redraw()
		else:
			var new_hover := -1
			for i in range(pois.size()):
				if active_filter != "all" and pois[i]["category"] != active_filter:
					continue
				if world_to_screen(pois[i]["pos"]).distance_to(mm.position) < 18.0:
					new_hover = i
					break
			if new_hover != hovered_idx:
				hovered_idx = new_hover
				queue_redraw()

func _draw() -> void:
	# Deep sea background
	draw_rect(Rect2(Vector2.ZERO, size), Color("#23394d"))

	# Parchment continent bounds
	var tl := world_to_screen(Vector2.ZERO)
	var br := world_to_screen(WORLD_SIZE)
	draw_rect(Rect2(tl, br - tl), Color("#2d4a63"))

	# Stylized main island landmass
	var land_world: PackedVector2Array = [
		Vector2(300, 560), Vector2(480, 320), Vector2(880, 260),
		Vector2(1380, 310), Vector2(1690, 520), Vector2(1740, 940),
		Vector2(1420, 1180), Vector2(960, 1190), Vector2(520, 1080),
		Vector2(310, 860)
	]
	var land_screen := PackedVector2Array()
	for p in land_world:
		land_screen.append(world_to_screen(p))
	draw_colored_polygon(land_screen, Color("#dfd1ae"))
	draw_polyline(land_screen + PackedVector2Array([land_screen[0]]), Color("#8a7450"), 4.0, true)

	# Forest highland patch
	var forest_world: PackedVector2Array = [
		Vector2(690, 460), Vector2(1060, 420), Vector2(1240, 620),
		Vector2(1040, 760), Vector2(720, 700)
	]
	var forest_screen := PackedVector2Array()
	for p in forest_world:
		forest_screen.append(world_to_screen(p))
	draw_colored_polygon(forest_screen, Color("#b8c89c"))

	# Subtle cartography grid
	for gx in range(0, int(WORLD_SIZE.x) + 1, 256):
		draw_line(world_to_screen(Vector2(gx, 0)), world_to_screen(Vector2(gx, WORLD_SIZE.y)), Color(1, 1, 1, 0.08), 1.0)
	for gy in range(0, int(WORLD_SIZE.y) + 1, 256):
		draw_line(world_to_screen(Vector2(0, gy)), world_to_screen(Vector2(WORLD_SIZE.x, gy)), Color(1, 1, 1, 0.08), 1.0)

	# Trade road polyline
	var road_pts := [Vector2(460, 580), Vector2(610, 860), Vector2(880, 620), Vector2(1290, 520), Vector2(1480, 910)]
	var road_screen := PackedVector2Array()
	for p in road_pts:
		road_screen.append(world_to_screen(p))
	draw_polyline(road_screen, Color("#9a7b56"), 3.0, true)

	# Draw POIs
	var font := ThemeDB.fallback_font
	for i in range(pois.size()):
		var poi := pois[i]
		if active_filter != "all" and poi["category"] != active_filter:
			continue
		var sp := world_to_screen(poi["pos"])
		var col: Color = poi["color"]
		var r := 13.0 if i == hovered_idx else 10.0
		draw_circle(sp + Vector2(0, 3), r, Color(0, 0, 0, 0.3))
		draw_circle(sp, r, col)
		draw_arc(sp, r, 0, TAU, 24, Color("#fff7e8"), 2.5, true)
		var label_pos := sp + Vector2(14, 5)
		draw_string(font, label_pos + Vector2(1, 1), poi["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.08, 0.08, 0.1, 0.85))
		draw_string(font, label_pos, poi["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#241c14"))

	# Player chevron marker
	var psp := world_to_screen(player_world_pos)
	draw_circle(psp, 9.0, Color("#2b7de9"))
	draw_arc(psp, 9.0, 0, TAU, 24, Color.WHITE, 2.5, true)
	draw_string(font, psp + Vector2(13, 5), "Player", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#153a6b"))

	# Draw Minimap Frame
	draw_rect(MINIMAP_RECT.grow(6.0), Color(0.10, 0.13, 0.18, 0.94))
	draw_rect(MINIMAP_RECT, Color("#243b50"))
	var mini_land := PackedVector2Array()
	for p in land_world:
		mini_land.append(world_to_minimap(p))
	draw_colored_polygon(mini_land, Color("#c7ba97"))
	for poi in pois:
		if active_filter != "all" and poi["category"] != active_filter:
			continue
		draw_circle(world_to_minimap(poi["pos"]), 4.0, poi["color"])
	draw_circle(world_to_minimap(player_world_pos), 4.5, Color("#4da3ff"))

	# Minimap live camera viewport rectangle
	var view_tl := world_to_minimap(screen_to_world(Vector2.ZERO))
	var view_br := world_to_minimap(screen_to_world(size))
	var vrect := Rect2(view_tl, view_br - view_tl).intersection(MINIMAP_RECT)
	draw_rect(vrect, Color(1.0, 0.92, 0.65, 0.95), false, 2.0)
	draw_rect(MINIMAP_RECT.grow(6.0), Color("#c4a875"), false, 2.0)
	draw_string(font, MINIMAP_RECT.position + Vector2(8, -10), "MINIMAP PROJECTION", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("#f4e8cf"))
