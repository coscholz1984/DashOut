
class_name GarageUI
extends Control
## Manages the garage interface, including item selection,
## upgrades, customization and the live 3D preview.
## Emits selection signals; main.gd handles purchases and equips.

signal track_selected(skin: Dictionary)
signal model_selected(model: Dictionary)
signal upgrade_selected(upgrade: Dictionary, ship_id: String)
signal effect_color_changed(key: String, color: Color)
signal close_requested

var ship_page: VBoxContainer
var themes_page: ScrollContainer
var race_active := false

var cash_label: Label
var equipped_label: Label
var tabs: TabContainer

# Ship presentation page.
var selected_model_id := ""
var ship_name_label: Label
var ship_affiliation_label: Label
var ship_description_label: Label
var ship_stats_container: VBoxContainer
var upgrade_section: VBoxContainer
var ship_action_button: Button
var ship_page_counter: Label
var race_restriction_notice: PanelContainer
var previous_ship_button: Button
var next_ship_button: Button

## Colour pickers in the EFFECTS tab, keyed by their SaveManager
## field names ("effect_flame", "effect_shot", "effect_overdrive").
var effect_pickers: Dictionary = {}
var track_grid: GridContainer
var upgrade_grid: GridContainer

var preview_viewport: SubViewport
var preview_theme_root: Node3D
var preview_root: Node3D
var preview_ship: PlayerShip
## Blob shadow of the preview ship. Its offset is counter-rotated
## in _process() to keep the shadow direction fixed in world space.
var preview_blob: Node3D
var road_layout: TrackLayout
var focused_item_id := ""
var _preview_rotation := 0.0

## Temporary preview overrides for unowned skins.
## Empty IDs show the currently equipped skin; these overrides
## never modify SaveManager data.
var preview_track_id := ""
var preview_model_id := ""

## Animated neon shader for the front layer of the DashOut title.
const TITLE_SHADER: Shader = preload("res://shaders/title_gradient.gdshader")

## Creates the ShaderMaterial used by the animated title label.
static func title_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = TITLE_SHADER
	return mat

# =============================================================
# LIFECYCLE
# =============================================================

func configure_road_layout(shared_layout: TrackLayout) -> void:
	road_layout = shared_layout


func _ready() -> void:
	if road_layout == null:
		road_layout = TrackLayout.new(TrackConfig.new())
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	refresh()


func _process(delta: float) -> void:
	if not visible or not is_instance_valid(preview_ship):
		return

	_preview_rotation += delta * 0.45
	preview_ship.rotation.y = _preview_rotation
	preview_ship.update_craft(delta, 0.0, 0.0)

	# Counter-rotate the shadow offset so the ship's rotation
	# does not change its direction in world space.
	if preview_blob != null and is_instance_valid(preview_blob):
		preview_blob.position = (
			(preview_blob.get_meta("offset") as Vector3)
			.rotated(Vector3.UP, -preview_ship.rotation.y)
		)


# =============================================================
# GARAGE UI
# =============================================================

func _build_ui() -> void:
	var background := ColorRect.new()
	background.name = "GarageBackground"
	background.color = Color(0.025, 0.035, 0.065, 0.98)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	margin.add_child(layout)

	# ---------------------------------------------------------
	# Header.
	# ---------------------------------------------------------
	var header := HBoxContainer.new()
	layout.add_child(header)

	var title_stack := VBoxContainer.new()
	header.add_child(title_stack)

	var garage_title := _label("DASHOUT // GARAGE", 42)
	garage_title.add_theme_font_override("font", _title_font())
	garage_title.add_theme_color_override(
		"font_color", Color(0.95, 1.0, 1.0)
	)
	title_stack.add_child(garage_title)

	await get_tree().process_frame
	garage_title.material = title_material()

	cash_label = _label("Credits: 0", 16)
	title_stack.add_child(cash_label)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)

	var exit_button := Button.new()
	exit_button.text = "EXIT  [ESC]"
	exit_button.custom_minimum_size = Vector2(120, 42)
	exit_button.pressed.connect(_on_close_pressed)
	header.add_child(exit_button)

	# ---------------------------------------------------------
	# Main columns.
	# ---------------------------------------------------------
	var columns := HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 18)
	layout.add_child(columns)

	# =========================================================
	# LEFT: catalog and ship information.
	# =========================================================
	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.size_flags_stretch_ratio = 1.0
	columns.add_child(left_panel)

	# Inner padding keeps the menu content away from the panel edges.
	var panel_margin := MarginContainer.new()
	panel_margin.add_theme_constant_override("margin_left", 28)
	panel_margin.add_theme_constant_override("margin_right", 28)
	panel_margin.add_theme_constant_override("margin_top", 24)
	panel_margin.add_theme_constant_override("margin_bottom", 24)
	left_panel.add_child(panel_margin)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 18)
	panel_margin.add_child(left)

	equipped_label = _label("", 14)
	left.add_child(equipped_label)

	tabs = TabContainer.new()
	tabs.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(tabs)

	# ---------------------------------------------------------
	# SHIP presentation page.
	# ---------------------------------------------------------
	ship_page = VBoxContainer.new()
	ship_page.name = "SHIP"
	ship_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ship_page.add_theme_constant_override("separation", 8)
	tabs.add_child(ship_page)
	
	# ---------------------------------------------------------
	# Race restriction notice.
	# Remains visible while the ship details are scrolled.
	# ---------------------------------------------------------
	race_restriction_notice = PanelContainer.new()
	race_restriction_notice.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var notice_style := StyleBoxFlat.new()
	notice_style.bg_color = Color(0.12, 0.055, 0.17, 0.95)
	notice_style.border_color = Color(0.72, 0.3, 1.0, 0.85)
	notice_style.set_border_width_all(1)
	notice_style.set_corner_radius_all(4)
	notice_style.content_margin_left = 12.0
	notice_style.content_margin_right = 12.0
	notice_style.content_margin_top = 8.0
	notice_style.content_margin_bottom = 8.0
	race_restriction_notice.add_theme_stylebox_override(
		"panel", notice_style
	)

	var notice_content := VBoxContainer.new()
	notice_content.add_theme_constant_override("separation", 3)
	race_restriction_notice.add_child(notice_content)

	var notice_title := _label("🔒 RACE IN PROGRESS", 14)
	notice_title.add_theme_color_override(
		"font_color", Color("#d99aff")
	)
	notice_content.add_child(notice_title)

	var notice_description := _label(
	    "You can inspect your current ship, but ship selection and "
		+ "upgrades are only available between races.",
		12
	)
	notice_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_description.add_theme_color_override(
		"font_color", Color(0.85, 0.82, 0.92)
	)
	notice_content.add_child(notice_description)

	race_restriction_notice.visible = false
	ship_page.add_child(race_restriction_notice)
	
	var ship_scroll := ScrollContainer.new()
	ship_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ship_scroll.horizontal_scroll_mode = (
		ScrollContainer.SCROLL_MODE_DISABLED
	)
	ship_page.add_child(ship_scroll)

	var ship_margin := MarginContainer.new()
	ship_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_margin.add_theme_constant_override("margin_top", 12)
	ship_margin.add_theme_constant_override("margin_left", 4)
	ship_margin.add_theme_constant_override("margin_right", 4)
	ship_scroll.add_child(ship_margin)

	var ship_content := VBoxContainer.new()
	ship_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_content.add_theme_constant_override("separation", 10)
	ship_margin.add_child(ship_content)

	# Ship identity.
	ship_name_label = _label("", 28)
	ship_content.add_child(ship_name_label)
	
	var stats_legend := HBoxContainer.new()
	stats_legend.add_theme_constant_override("separation", 16)

	var base_legend := _label("■ BASE PERFORMANCE", 11)
	base_legend.add_theme_color_override(
		"font_color", Color("#36e6df")
	)
	stats_legend.add_child(base_legend)

	var upgrade_legend := _label("■ UPGRADES", 11)
	upgrade_legend.add_theme_color_override(
		"font_color", Color("#c45cff")
	)
	stats_legend.add_child(upgrade_legend)

	ship_content.add_child(stats_legend)

	ship_affiliation_label = _label("", 14)
	ship_affiliation_label.add_theme_color_override(
		"font_color", Color(0.2, 0.85, 1.0)
	)
	ship_content.add_child(ship_affiliation_label)

	# Description.
	ship_description_label = _label("", 14)
	ship_description_label.autowrap_mode = (
		TextServer.AUTOWRAP_WORD_SMART
	)
	ship_description_label.add_theme_color_override(
		"font_color", Color(0.8, 0.85, 0.95)
	)
	ship_content.add_child(ship_description_label)

	# Performance statistics.
	ship_content.add_child(_label("PERFORMANCE", 17))

	ship_stats_container = VBoxContainer.new()
	ship_stats_container.add_theme_constant_override("separation", 5)
	ship_content.add_child(ship_stats_container)

	# Purchasable gameplay upgrades.
	upgrade_section = VBoxContainer.new()
	upgrade_section.add_theme_constant_override("separation", 8)
	ship_content.add_child(upgrade_section)

	upgrade_section.add_child(_label("RACE SYSTEM UPGRADES", 17))

	upgrade_grid = GridContainer.new()
	upgrade_grid.columns = 2
	upgrade_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	upgrade_grid.add_theme_constant_override("v_separation", 8)
	upgrade_section.add_child(upgrade_grid)

	# Buy/equip action.
	ship_action_button = Button.new()
	ship_action_button.custom_minimum_size = Vector2(0, 42)
	ship_action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_action_button.pressed.connect(_on_ship_action_pressed)
	ship_content.add_child(ship_action_button)

	# ---------------------------------------------------------
	# Ship navigation.
	# Keep the arrows outside the scroll container.
	# ---------------------------------------------------------
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 10)
	ship_page.add_child(navigation)

	previous_ship_button = Button.new()
	previous_ship_button .text = "◀"
	previous_ship_button.custom_minimum_size = Vector2(64, 48)
	previous_ship_button.add_theme_font_size_override("font_size", 24)
	previous_ship_button.pressed.connect(_show_previous_ship)
	navigation.add_child(previous_ship_button)

	var navigation_spacer := Control.new()
	navigation_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_child(navigation_spacer)

	ship_page_counter = _label("", 13)
	ship_page_counter.add_theme_font_size_override("font_size", 17)
	ship_page_counter.custom_minimum_size = Vector2(65, 0)
	ship_page_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ship_page_counter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	navigation.add_child(ship_page_counter)

	var navigation_spacer_right := Control.new()
	navigation_spacer_right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	navigation.add_child(navigation_spacer_right)

	next_ship_button = Button.new()
	next_ship_button.text = "▶"
	next_ship_button.custom_minimum_size = Vector2(64, 48)
	next_ship_button.add_theme_font_size_override("font_size", 24)
	next_ship_button.pressed.connect(_show_next_ship)
	navigation.add_child(next_ship_button)

	# =========================================================
	# SCENERY SKINS page.
	# =========================================================
	var track_scroll := ScrollContainer.new()
	track_scroll.name = "THEMES"
	track_scroll.horizontal_scroll_mode = (
		ScrollContainer.SCROLL_MODE_DISABLED
	)
	track_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL

	var track_margin := MarginContainer.new()
	track_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_margin.add_theme_constant_override("margin_top", 12)
	track_margin.add_theme_constant_override("margin_left", 4)
	track_margin.add_theme_constant_override("margin_right", 4)
	track_scroll.add_child(track_margin)

	var track_column := VBoxContainer.new()
	track_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_column.add_theme_constant_override("separation", 12)
	track_margin.add_child(track_column)

	track_grid = GridContainer.new()
	track_grid.columns = 2
	track_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	track_grid.add_theme_constant_override("h_separation", 10)
	track_grid.add_theme_constant_override("v_separation", 10)
	track_column.add_child(track_grid)
	
	# ---------------------------------------------------------
	# Effect colour customization.
	# ---------------------------------------------------------
	track_column.add_child(_label("EFFECT COLOURS", 17))

	var customization_row := HBoxContainer.new()
	customization_row.add_theme_constant_override("separation", 12)
	track_column.add_child(customization_row)

	for entry in [
		["effect_flame", "EXH"],
		["effect_shot", "PLAS"],
		["effect_overdrive", "OVR"],
	]:
		var field := HBoxContainer.new()
		field.add_theme_constant_override("separation", 5)
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL

		var caption := _label(str(entry[1]), 13)
		field.add_child(caption)

		var picker := ColorPickerButton.new()
		picker.custom_minimum_size = Vector2(52, 30)
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.color = SaveManager.effect_color(str(entry[0]))
		picker.color_changed.connect(
			_on_effect_color_changed.bind(str(entry[0]))
		)
		picker.popup_closed.connect(_on_effect_color_picker_closed)

		effect_pickers[str(entry[0])] = picker
		field.add_child(picker)

		customization_row.add_child(field)

	var customization_hint := _label(
		"Customise your exhaust, plasma and overdrive effects.",
		12
	)
	customization_hint.add_theme_color_override(
		"font_color", Color(0.65, 0.72, 0.82)
	)
	track_column.add_child(customization_hint)
	
	themes_page = track_scroll
	tabs.add_child(themes_page)

	# =========================================================
	# RIGHT: live 3D preview.
	# =========================================================
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_constant_override("separation", 8)
	columns.add_child(right)

	right.add_child(_label("LIVE PREVIEW", 18))

	var preview_frame := PanelContainer.new()
	preview_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_frame.custom_minimum_size = Vector2(240, 320)

	var frame_style := StyleBoxFlat.new()
	frame_style.bg_color = Color(0.035, 0.055, 0.09, 1.0)
	frame_style.border_color = Color(0.1, 0.8, 1.0, 0.55)
	frame_style.set_border_width_all(1)
	frame_style.set_corner_radius_all(4)
	preview_frame.add_theme_stylebox_override("panel", frame_style)
	right.add_child(preview_frame)

	# Dedicated 3D preview viewport.
	preview_viewport = SubViewport.new()
	preview_viewport.name = "GaragePreviewViewport"
	preview_viewport.own_world_3d = true
	preview_viewport.transparent_bg = false
	preview_viewport.size = Vector2i(480, 720)
	preview_viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS
	)

	var viewport_container := SubViewportContainer.new()
	viewport_container.name = "GaragePreviewContainer"
	viewport_container.stretch = true
	viewport_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewport_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewport_container.add_child(preview_viewport)
	preview_frame.add_child(viewport_container)

	_build_preview_world()

## Updates the ship page for normal garage or race-active mode.
func _update_race_restriction_notice() -> void:
	if is_instance_valid(race_restriction_notice):
		race_restriction_notice.visible = race_active

	if is_instance_valid(previous_ship_button):
		previous_ship_button.disabled = race_active

	if is_instance_valid(previous_ship_button):
		previous_ship_button.visible = not race_active

	if is_instance_valid(next_ship_button):
		next_ship_button.visible = not race_active

	if is_instance_valid(ship_page_counter):
		ship_page_counter.visible = not race_active
		
	if is_instance_valid(ship_action_button):
		ship_action_button.visible = not race_active

	if is_instance_valid(upgrade_section):
		upgrade_section.visible = not race_active

## Disables or enables all buttons inside the upgrade grid.
func _set_upgrade_buttons_disabled(
	parent: Node,
	disabled: bool
) -> void:
	for child in parent.get_children():
		if child is Button:
			child.disabled = disabled

		_set_upgrade_buttons_disabled(child, disabled)

## Updates the garage between normal and race-active modes.
func set_race_active(active: bool) -> void:
	race_active = active

	if not is_instance_valid(tabs):
		return

	# Keep both tabs available, including during a race.
	tabs.set_tab_hidden(
		tabs.get_tab_idx_from_control(ship_page),
		false
	)
	tabs.set_tab_hidden(
		tabs.get_tab_idx_from_control(themes_page),
		false
	)

	# Preserve the player's current tab.
	if active and tabs.current_tab < 0:
		tabs.current_tab = 0

	_update_race_restriction_notice()

# =============================================================
# SHIP PRESENTATION
# =============================================================

## Returns the currently displayed catalog entry.
func _current_ship_model() -> Dictionary:
	for model in SaveManager.SHIP_MODELS:
		if str(model.id) == selected_model_id:
			return model

	return {}


## Displays a catalog entry by index.
## Navigation wraps around at both ends of the catalog.
func _show_ship_page(index: int) -> void:
	if race_active:
		return
	
	if SaveManager.SHIP_MODELS.is_empty():
		return

	var count := SaveManager.SHIP_MODELS.size()
	var wrapped_index := posmod(index, count)

	var model: Dictionary = SaveManager.SHIP_MODELS[wrapped_index]
	selected_model_id = str(model.id)

	_refresh_ship_page()
	_build_preview()


func _show_previous_ship() -> void:
	if race_active:
		return
	var index := _ship_model_index()
	_show_ship_page(index - 1)


func _show_next_ship() -> void:
	if race_active:
		return
	var index := _ship_model_index()
	_show_ship_page(index + 1)


## Finds the index of the currently displayed ship.
func _ship_model_index() -> int:
	for index in SaveManager.SHIP_MODELS.size():
		if str(SaveManager.SHIP_MODELS[index].id) == selected_model_id:
			return index

	return 0


## Refreshes all information and controls on the current ship page.
func _refresh_ship_page() -> void:
	var model := _current_ship_model()
	if model.is_empty():
		return

	ship_name_label.text = str(model.name)
	ship_affiliation_label.text = (
		str(model.get("affiliation", ""))
	)

	ship_description_label.text = str(
		model.get("description", model.get("desc", ""))
	)
	ship_description_label.custom_minimum_size = Vector2(0, 100)
	ship_description_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN

	_update_ship_stats(model)
	_update_ship_customisation()
	_update_ship_action(model)
	
	# Only owned ships can receive upgrades.
	var ship_id := str(model.get("id", selected_model_id))
	var ship_owned: bool = SaveManager.data.owned_models.has(ship_id)

	upgrade_section.visible = ship_owned and not race_active

	_clear_grid(upgrade_grid)

	if ship_owned:
		for upgrade in SaveManager.SHIP_UPGRADES:
			upgrade_grid.add_child(_make_upgrade_card(upgrade, ship_id))

	var index := _ship_model_index()
	ship_page_counter.text = "%d / %d" % [
		index + 1,
		SaveManager.SHIP_MODELS.size()
	]


## Builds performance bars from the ship's physical properties.
## Base performance is shown in cyan; upgrade contributions in purple.
func _update_ship_stats(model: Dictionary) -> void:
	for child in ship_stats_container.get_children():
		ship_stats_container.remove_child(child)
		child.queue_free()

	var ship_id := str(model.id)

	var stat_names := [
		["top_speed", "TOP SPEED"],
		["acceleration", "ACCELERATION"],
		["braking", "BRAKING"],
		["handling", "HANDLING"],
		["ammo_capacity", "AMMO CAPACITY"],
		["shield_duration", "SHIELD DURATION"],
		["max_lives", "MAX LIVES"],
	]

	for entry in stat_names:
		var stat_id: String = entry[0]
		var title: String = entry[1]

		var values: Dictionary = SaveManager.get_ship_stat_bar_values(
			ship_id, stat_id
		)

		var base_rating := float(values.get("base", 0.0))
		var upgrade_rating := float(values.get("upgrade", 0.0))
		var total_rating := float(values.get("total", 0.0))

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)

		var caption := _label(title, 13)
		caption.custom_minimum_size.x = 115
		row.add_child(caption)

		# Bar background.
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(0, 15)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(bar)

		var background := ColorRect.new()
		background.color = Color("#10252f")
		background.set_anchors_and_offsets_preset(
			Control.PRESET_FULL_RECT
		)
		bar.add_child(background)

		# Base performance: neon cyan.
		var base_fill := ColorRect.new()
		base_fill.color = Color("#36e6df")
		base_fill.anchor_right = clampf(base_rating / 10.0, 0.0, 1.0)
		base_fill.anchor_bottom = 1.0
		bar.add_child(base_fill)

		# Upgrade contribution: neon purple.
		var upgrade_fill := ColorRect.new()
		upgrade_fill.color = Color("#c45cff")
		upgrade_fill.anchor_left = clampf(base_rating / 10.0, 0.0, 1.0)
		upgrade_fill.anchor_right = clampf(total_rating / 10.0, 0.0, 1.0)
		upgrade_fill.anchor_bottom = 1.0
		bar.add_child(upgrade_fill)

		var value_label := _label("%.1f / 10" % total_rating, 13)
		value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value_label.custom_minimum_size.x = 55
		row.add_child(value_label)

		ship_stats_container.add_child(row)


## Synchronises the colour pickers with the saved customisation.
func _update_ship_customisation() -> void:
	for key in effect_pickers:
		var picker := effect_pickers[key] as ColorPickerButton
		if is_instance_valid(picker):
			picker.color = SaveManager.effect_color(str(key))


## Updates the BUY / EQUIP button for the displayed ship.
func _update_ship_action(model: Dictionary) -> void:
	var id := str(model.id)
	var owned: bool = SaveManager.data.owned_models.has(id)
	var equipped: bool = SaveManager.data.ship_model == id

	ship_action_button.set_meta("item_id", id)

	if equipped:
		ship_action_button.text = "CURRENTLY EQUIPPED"
		ship_action_button.disabled = true
	elif owned:
		ship_action_button.text = "EQUIP SHIP"
		ship_action_button.disabled = false
	else:
		var price := int(model.price)
		ship_action_button.text = "PURCHASE  ·  %d CREDITS" % price
		ship_action_button.disabled = SaveManager.data.cash < price


## The page action uses the existing model_selected signal.
## main.gd continues to handle the actual purchase or equip.
func _on_ship_action_pressed() -> void:
	if race_active:
		return
	var model := _current_ship_model()
	if model.is_empty():
		return

	focused_item_id = str(model.id)
	model_selected.emit(model)


# =============================================================
# PREVIEW WORLD INITIALIZATION
# =============================================================

func _build_preview_world() -> void:
	# Keep the environment separate so it can be rebuilt without
	# removing the camera or preview objects.
	preview_theme_root = Node3D.new()
	preview_theme_root.name = "PreviewThemeRoot"
	preview_viewport.add_child(preview_theme_root)

	_refresh_preview_theme()

	# The ship, road and scenery live under a separate root.
	preview_root = Node3D.new()
	preview_root.name = "PreviewRoot"
	preview_viewport.add_child(preview_root)

	var camera := Camera3D.new()
	camera.name = "PreviewCamera"
	camera.position = Vector3(road_layout.road_center, 3.4, 7.5)
	camera.fov = 48.0
	preview_viewport.add_child(camera)

	camera.look_at(
		Vector3(road_layout.road_center, 0.8, -2.5),
		Vector3.UP
	)
	camera.make_current()


func _refresh_preview_theme() -> void:
	if not is_instance_valid(preview_theme_root):
		return

	# Clear the previous environment before rebuilding it.
	for child in preview_theme_root.get_children():
		preview_theme_root.remove_child(child)
		child.queue_free()

	# Use the preview override when set, otherwise the equipped theme.
	var track: Dictionary = _preview_track_skin()

	WorldTheme.build(preview_theme_root, track)


# =============================================================
# PREVIEW CONTENT
# =============================================================

func _build_preview() -> void:
	if not is_instance_valid(preview_root):
		return

	# Clear only the preview objects, not its environment or camera.
	for child in preview_root.get_children():
		preview_root.remove_child(child)
		child.queue_free()

	# Use the preview override when set, otherwise the equipped theme.
	var track: Dictionary = _preview_track_skin()

	# Use the same theme for scenery and environment.
	var scenery := Scenery.new()
	scenery.name = "PreviewScenery"
	scenery.build(track, road_layout)
	scenery.position = Vector3(0.0, 0.0, -5.0)
	preview_root.add_child(scenery)
	scenery.update_scroll(0.0)

	# Road preview.
	var road := RoadMesh.new()
	road.configure(road_layout)
	road.name = "PreviewRoad"
	road.position = Vector3(0.0, -0.12, 0.0)
	road.scale = Vector3(0.7, 0.7, 0.7)
	preview_root.add_child(road)

	# Build the preview ship using the selected model and equipped paint.
	preview_ship = PlayerShip.new(
		_preview_ship_skin(),
		true
	)
	preview_ship.name = "PreviewCraft"
	preview_ship.position = Vector3(road_layout.road_center, 0.2, 0.0)
	preview_ship.scale = Vector3(0.8, 0.8, 0.8)
	preview_root.add_child(preview_ship)
	preview_ship.rotation.y = _preview_rotation

	# The preview uses a different hover height and scale from the race
	# ship, so its blob shadow needs a separate vertical offset.
	# Store the complete base offset for world-space counter-rotation
	# in _process().
	var blob := preview_ship.find_child(
		"BlobShadow", true, false
	)
	if blob is Node3D:
		preview_blob = blob
		(blob as Node3D).position = Vector3(0.22, -0.22, -0.38)
		(blob as Node3D).set_meta(
			"offset", Vector3(0.22, -0.22, -0.38)
		)


# =============================================================
# PREVIEW OVERRIDES
# =============================================================

## Returns the preview track override, or the equipped track if
## no preview override is active.
func _preview_track_skin() -> Dictionary:
	if preview_track_id != "":
		for skin in SaveManager.TRACK_SKINS:
			if skin.id == preview_track_id:
				return skin
	return SaveManager.track_skin()


## Builds the preview skin using the default paint and the
## currently displayed ship model.
func _preview_ship_skin() -> Dictionary:
	var ship_skin: Dictionary = SaveManager.DEFAULT_SHIP_SKIN.duplicate()
	ship_skin["model"] = selected_model_id
	return ship_skin


## Toggles a temporary preview override for an unowned scenery skin.
func _toggle_preview(kind: String, item: Dictionary) -> void:
	if kind != "track":
		return

	focused_item_id = str(item.id)

	var id := str(item.id)
	preview_track_id = "" if preview_track_id == id else id

	refresh()


# =============================================================
# REFRESH
# =============================================================

func refresh() -> void:
	if not is_instance_valid(tabs):
		return

	cash_label.text = "Credits: %d" % SaveManager.data.cash

	var track_skin: Dictionary = SaveManager.track_skin()

	equipped_label.text = "EQUIPPED: %s  |  SCENERY: %s" % [
		str(SaveManager.ship_model().name),
		str(track_skin.name)
	]

	# Always display the currently equipped ship when opening or refreshing
	# the garage, regardless of the previously inspected ship.
	selected_model_id = str(SaveManager.data.ship_model)

	_refresh_ship_page()

	# Scenery skins.
	_clear_grid(track_grid)

	for skin in SaveManager.TRACK_SKINS:
		track_grid.add_child(_make_card("track", skin))

	# Rebuild the preview environment and displayed ship.
	_refresh_preview_theme()
	_build_preview()

	_restore_focus()


# =============================================================
# SELECTION CARDS
# =============================================================

func _make_card(kind: String, item: Dictionary) -> PanelContainer:
	var selected: bool = (
		kind == "track"
		and item.id == SaveManager.data.track_skin
	)

	var owned: bool = (
		SaveManager.data.owned_tracks.has(item.id)
	)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var style := StyleBoxFlat.new()
	style.bg_color = (
		Color(0.08, 0.24, 0.19, 0.9)
		if selected
		else Color(0.08, 0.10, 0.16, 0.9)
	)
	style.border_color = (
		Color("51cf5e")
		if selected
		else Color(0.25, 0.35, 0.48, 0.8)
	)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", style)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	card.add_child(column)

	var colors: Array = [item.road, item.grass2, item.line]

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)

	for color_code in colors:
		var rect := ColorRect.new()
		rect.color = Color(str(color_code))
		rect.custom_minimum_size = Vector2(26, 18)
		rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(rect)

	column.add_child(row)

	var name_label := _label(str(item.name), 14)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)

	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 32)
	button.set_meta("item_id", str(item.id))

	if selected:
		button.text = "EQUIPPED"
		button.disabled = true
	elif owned:
		button.text = "EQUIP"
	else:
		button.text = "BUY · %d" % int(item.price)
		button.disabled = SaveManager.data.cash < int(item.price)

	button.pressed.connect(_select_item.bind(kind, item))
	column.add_child(button)

	# Unowned skins can be previewed without purchasing them.
	# Owned skins can be equipped directly.
	if not owned:
		var preview_button := Button.new()
		preview_button.custom_minimum_size = Vector2(0, 26)
		preview_button.set_meta("item_id", str(item.id))
		var previewing: bool = (
			preview_track_id == str(item.id)
		)
		preview_button.text = (
			"STOP PREVIEW" if previewing else "PREVIEW"
		)
		preview_button.pressed.connect(
			_toggle_preview.bind(kind, item)
		)
		column.add_child(preview_button)

	return card


## Updates a customization colour and propagates it to the gameplay ship and preview.
func _on_effect_color_changed(color: Color, key: String) -> void:
	SaveManager.set_effect_color(key, color)
	effect_color_changed.emit(key, color)

	if is_instance_valid(preview_ship):
		preview_ship.set_effect_color(key, color)
	
func _on_effect_color_picker_closed() -> void:
	SaveManager.save_effect_colors()


func _select_item(kind: String, item: Dictionary) -> void:
	focused_item_id = str(item.id)

	if kind == "track":
		preview_track_id = ""
		track_selected.emit(item)


## Creates a ship model card with its description and purchase options.
func _make_model_card(model: Dictionary) -> PanelContainer:
	var selected: bool = (
		model.id == SaveManager.data.ship_model
	)
	var owned: bool = (
		SaveManager.data.owned_models.has(model.id)
	)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var style := StyleBoxFlat.new()
	style.bg_color = (
		Color(0.08, 0.24, 0.19, 0.9)
		if selected
		else Color(0.08, 0.10, 0.16, 0.9)
	)
	style.border_color = (
		Color("51cf5e")
		if selected
		else Color(0.25, 0.35, 0.48, 0.8)
	)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", style)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	card.add_child(column)

	var name_label := _label(str(model.name), 14)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)

	var desc_label := _label(str(model.desc), 12)
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.add_theme_color_override(
		"font_color",
		Color(0.8, 0.85, 0.95)
	)
	column.add_child(desc_label)

	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 32)
	button.set_meta("item_id", str(model.id))

	if selected:
		button.text = "EQUIPPED"
		button.disabled = true
	elif owned:
		button.text = "EQUIP"
	else:
		button.text = "BUY · %d" % int(model.price)
		button.disabled = SaveManager.data.cash < int(model.price)

	button.pressed.connect(_select_item.bind("model", model))
	column.add_child(button)

	# Allow unowned models to be previewed with the equipped paint.
	if not owned:
		var preview_button := Button.new()
		preview_button.custom_minimum_size = Vector2(0, 26)
		preview_button.set_meta("item_id", str(model.id))
		preview_button.text = (
			"STOP PREVIEW" if preview_model_id == str(model.id)
			else "PREVIEW"
		)
		preview_button.pressed.connect(
			_toggle_preview.bind("model", model)
		)
		column.add_child(preview_button)

	return card


## Creates an upgrade card showing its current tier, effect
## and the purchase option for the next tier.
func _make_upgrade_card(
	item: Dictionary,
	ship_id: String
) -> PanelContainer:
	var id := str(item.id)

	var level: int = SaveManager.get_ship_upgrade_level(ship_id, id)
	var max_level: int = SaveManager.get_ship_upgrade_max_level(id)
	var maxed := level >= max_level
	var price := 0
	if not maxed:
		price = int(item.tiers[level])

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var style := StyleBoxFlat.new()
	style.bg_color = (
		Color(0.08, 0.16, 0.26, 0.9)
		if level > 0
		else Color(0.08, 0.10, 0.16, 0.9)
	)
	style.border_color = (
		Color("51cf5e")
		if level > 0
		else Color(0.25, 0.35, 0.48, 0.8)
	)
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	card.add_theme_stylebox_override("panel", style)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	card.add_child(column)

	var name_label := _label(str(item.name), 15)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(name_label)

	var tier_label := _label("TIER %d / %d" % [level, max_level], 12)
	tier_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tier_label.add_theme_color_override("font_color", Color("51cf5e"))
	column.add_child(tier_label)

	var desc_label := _label(str(item.get("desc", "")), 12)
	desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc_label.add_theme_color_override("font_color", Color(0.8, 0.85, 0.95))
	column.add_child(desc_label)

	# Show the actual effect at the currently owned tier.
	var effect_label := _label(_upgrade_effect_text(id, level), 12)
	effect_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	effect_label.add_theme_color_override("font_color", Color(0.9, 0.93, 0.98))
	column.add_child(effect_label)

	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 32)
	button.set_meta("item_id", str(item.id))

	if maxed:
		button.text = "MAXED"
		button.disabled = true
	else:
		button.text = "BUY · %d" % price
		button.disabled = SaveManager.data.cash < price

	button.pressed.connect(func():
		if race_active:
			return
		focused_item_id = str(item.id)
		upgrade_selected.emit(item, ship_id)
	)
	column.add_child(button)

	return card


## Returns the current effect of a ship upgrade at the given tier.
func _upgrade_effect_text(id: String, level: int) -> String:
	if level <= 0:
		return "No upgrades installed"

	match id:
		"top_speed":
			return "+%.1f%% top speed" % (level * 2.5)
		"acceleration":
			return "+%d%% acceleration" % (level * 6)
		"braking":
			return "+%d%% braking" % (level * 6)
		"handling":
			return "+%d%% handling" % (level * 6)
		"ammo_capacity":
			return "+%d starting ammo and capacity" % (level * 2)
		"shield_duration":
			return "+%.1f seconds shield duration" % (level * 0.5)
		"max_lives":
			return "+%d starting and maximum lives" % level

	return ""


func _restore_focus() -> void:
	# The ship action button belongs to the currently displayed page.
	if (
		is_instance_valid(ship_action_button)
		and str(ship_action_button.get_meta("item_id", ""))
		== focused_item_id
		and not ship_action_button.disabled
	):
		ship_action_button.grab_focus()
		return

	# Restore focus to scenery or upgrade controls when appropriate.
	for grid in [track_grid, upgrade_grid]:
		if not is_instance_valid(grid) or not grid.is_visible_in_tree():
			continue

		for card in grid.get_children():
			var column := (card as PanelContainer).get_child(0)

			for control in column.get_children():
				if (
					control is Button
					and str(control.get_meta("item_id", ""))
					== focused_item_id
					and not control.disabled
				):
					control.grab_focus()
					return


func _clear_grid(grid: GridContainer) -> void:
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()


func _on_close_pressed() -> void:
	close_requested.emit()
	

func _label(text: String, size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", Color.WHITE)
	return label


## Creates the faux-bold font variation used by the garage title.
func _title_font() -> FontVariation:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 1.0
	return font
