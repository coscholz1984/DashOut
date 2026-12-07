class_name DisplayManager
extends Node
## Manages window mode, resolution, VSync and frame rate.
## Display settings are persisted by SaveManager.
## Resolution and window mode changes require confirmation before saving.

signal display_preview_started(seconds: int)
signal display_preview_countdown(seconds_remaining: int)
signal display_preview_finished(kept: bool)

const PREVIEW_DURATION_SECONDS := 10

const WINDOWED := "windowed"
const BORDERLESS_FULLSCREEN := "borderless_fullscreen"

const FPS_LIMITS := [0, 30, 60, 120, 144, 240]

var _preview_timer: Timer
var _preview_active := false
var _preview_seconds_remaining := 0

var _previous_resolution := ""
var _previous_window_mode := ""

var _preview_resolution := ""
var _preview_window_mode := ""


func _ready() -> void:
	_preview_timer = Timer.new()
	_preview_timer.wait_time = 1.0
	_preview_timer.one_shot = false
	_preview_timer.timeout.connect(_on_preview_timer_timeout)
	add_child(_preview_timer)

	_apply_window_settings(
		str(SaveManager.data.resolution),
		str(SaveManager.data.window_mode)
	)

	_apply_vsync(bool(SaveManager.data.vsync))
	_apply_fps_limit(int(SaveManager.data.fps_limit))


## Temporarily applies display settings and starts the confirmation timer.
## Settings are only persisted if the preview is confirmed.
func preview_display_settings(
	resolution: String,
	window_mode: String
) -> void:
	if _preview_active:
		cancel_display_preview()

	_previous_resolution = str(SaveManager.data.resolution)
	_previous_window_mode = str(SaveManager.data.window_mode)

	_preview_active = true
	_preview_seconds_remaining = PREVIEW_DURATION_SECONDS

	_preview_resolution = resolution
	_preview_window_mode = window_mode

	# Wait until the window has finished changing size and mode.
	await _apply_window_settings(resolution, window_mode)
	await get_tree().process_frame

	# Start the countdown only after the new display state is ready.
	if not _preview_active:
		return

	_preview_timer.start()
	display_preview_started.emit(_preview_seconds_remaining)


## Keeps the currently previewed display settings and saves them.
func confirm_display_preview() -> void:
	if not _preview_active:
		return

	_preview_timer.stop()

	SaveManager.data.resolution = _get_preview_resolution()
	SaveManager.data.window_mode = _get_preview_window_mode()
	SaveManager.persist()

	_preview_active = false
	display_preview_finished.emit(true)


## Applies the currently saved display settings without starting a preview.
func apply_saved_display_settings() -> void:
	_apply_window_settings(
		str(SaveManager.data.resolution),
		str(SaveManager.data.window_mode)
	)

## Restores the display settings that were active before the preview.
func cancel_display_preview() -> void:
	if not _preview_active:
		return

	_preview_timer.stop()

	_apply_window_settings(
		_previous_resolution,
		_previous_window_mode
	)

	_preview_active = false
	display_preview_finished.emit(false)


func _on_preview_timer_timeout() -> void:
	_preview_seconds_remaining -= 1

	if _preview_seconds_remaining <= 0:
		cancel_display_preview()
		return

	display_preview_countdown.emit(_preview_seconds_remaining)


## Applies VSync immediately and persists the setting.
func set_vsync_enabled(enabled: bool) -> void:
	_apply_vsync(enabled)

	SaveManager.data.vsync = enabled
	SaveManager.persist()


## Applies the FPS limit immediately and persists the setting.
## A value of 0 means unlimited.
func set_fps_limit(limit: int) -> void:
	if not FPS_LIMITS.has(limit):
		return

	_apply_fps_limit(limit)

	SaveManager.data.fps_limit = limit
	SaveManager.persist()


func _apply_vsync(enabled: bool) -> void:
	var mode := (
		DisplayServer.VSYNC_ENABLED
		if enabled
		else DisplayServer.VSYNC_DISABLED
	)
	DisplayServer.window_set_vsync_mode(mode)


func _apply_fps_limit(limit: int) -> void:
	Engine.max_fps = limit


## Applies a window mode and resolution without persisting them.
func _apply_window_settings(
	resolution: String,
	window_mode: String
) -> void:
	if window_mode == BORDERLESS_FULLSCREEN:
		DisplayServer.window_set_mode(
			DisplayServer.WINDOW_MODE_FULLSCREEN
		)
		await get_tree().process_frame
		return

	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_WINDOWED
	)

	var target := _resolution_vector(resolution)
	if target.x > 0:
		DisplayServer.window_set_size(target)
		_center_window()
		await _refresh_render_surface(target)


func _get_preview_resolution() -> String:
	return str(_preview_resolution)


func _get_preview_window_mode() -> String:
	return str(_preview_window_mode)


func _resolution_vector(resolution: String) -> Vector2i:
	var parts := resolution.split("x")

	if parts.size() == 2:
		var width := int(parts[0])
		var height := int(parts[1])

		if width > 0 and height > 0:
			return Vector2i(width, height)

	return Vector2i.ZERO


## Centres the window on the currently selected screen.
func _center_window() -> void:
	var screen := DisplayServer.window_get_current_screen()
	var screen_size := DisplayServer.screen_get_size(screen)
	var window_size := DisplayServer.window_get_size()

	DisplayServer.window_set_position(
		DisplayServer.screen_get_position(screen)
		+ (screen_size - window_size) / 2
	)


## Forces the render surface to update after a window resize.
## Some platforms or drivers do not correctly resize the render surface
## after changing the window size or mode.
## See: https://github.com/godotengine/godot/issues/105747
func _refresh_render_surface(target: Vector2i) -> void:
	await get_tree().process_frame

	# Fullscreen mode already refreshes the render surface.
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN:
		return

	if target.x <= 4 or target.y <= 4:
		target = DisplayServer.window_get_size()

	DisplayServer.window_set_size(target + Vector2i(2, 2))

	await get_tree().process_frame

	DisplayServer.window_set_size(target)
	_center_window()
