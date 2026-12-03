extends "test_runner.gd"
## Tests for the replay overlay's Close button placement.
##
## The button is built by _build_layer(), which works without a live viewport.
## The vertical offset math is exposed as close_top_offset() so it can be tested
## directly; _position_close_button() applies it when a viewport exists.

const BattleReplayController = preload("../hud/battle_replay_controller.gd")


func _build_controller():
	var controller = BattleReplayController.new()
	controller._build_layer()
	return controller


func test_close_button_anchors_to_top_right() -> void:
	var controller = _build_controller()
	var close = controller._close_button
	assert_eq(close.anchor_left, 1.0)
	assert_eq(close.anchor_right, 1.0)
	assert_eq(close.anchor_top, 0.0)
	assert_eq(close.anchor_bottom, 0.0)
	controller.free()


func test_close_button_right_gap_uses_margin() -> void:
	var controller = _build_controller()
	var close = controller._close_button
	assert_eq(close.offset_right, -float(BattleReplayController.CLOSE_MARGIN))
	assert_eq(close.offset_left, -float(BattleReplayController.CLOSE_WIDTH) - float(BattleReplayController.CLOSE_MARGIN))
	controller.free()


func test_close_top_offset_uses_top_margin() -> void:
	var height := 600.0
	var expected := roundf(height * BattleReplayController.CLOSE_TOP_RATIO) + float(BattleReplayController.CLOSE_TOP_MARGIN)
	assert_eq(BattleReplayController.close_top_offset(height), expected)


func test_close_top_offset_is_independent_of_right_margin() -> void:
	# The two margins differ, so a top offset that used CLOSE_MARGIN would not
	# match the expected value.
	assert_ne(BattleReplayController.CLOSE_TOP_MARGIN, BattleReplayController.CLOSE_MARGIN)
	assert_eq(BattleReplayController.close_top_offset(0.0), float(BattleReplayController.CLOSE_TOP_MARGIN))


func test_close_top_offset_scales_with_viewport_height() -> void:
	var short := BattleReplayController.close_top_offset(400.0)
	var tall := BattleReplayController.close_top_offset(1200.0)
	var expected := roundf(1200.0 * BattleReplayController.CLOSE_TOP_RATIO) - roundf(400.0 * BattleReplayController.CLOSE_TOP_RATIO)
	assert_eq(tall - short, expected)


func test_close_button_lives_on_the_screen_aligned_ui_layer() -> void:
	var controller = _build_controller()
	assert_eq(controller._ui_layer.layer, BattleReplayController.CLOSE_LAYER)
	assert_false(controller._ui_layer.follow_viewport_enabled, "the close button layer is screen-aligned")
	assert_eq(controller._close_button.get_parent(), controller._ui_layer)
	controller.free()
