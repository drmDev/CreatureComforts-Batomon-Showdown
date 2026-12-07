extends RefCounted
## Shop-phase orchestration: snapshot capture, change diffing, advice evaluation,
## and the shop HUD/panel updates.
##
## Extracted from mod_main.gd. Owns the shop snapshot pipeline and the
## shop-only presentation controllers (advice, trinket reminders, positional
## trinkets). mod_main only decides when the shop phase is current and passes
## the phase-change flag in.

const NodeUtils = preload("node_utils.gd")
const RunData = preload("run_data.gd")
const ShopSnapshot = preload("shop_snapshot.gd")
const ShopChanges = preload("shop_changes.gd")
const AdviceController = preload("../advice/advice_controller.gd")
const TrinketRemindersController = preload("../hud/trinket_reminders_controller.gd")
const PositionalTrinketsController = preload("../hud/positional_trinkets_controller.gd")
const ItemsUsedController = preload("../hud/items_used_controller.gd")
const RatacombStonerController = preload("../hud/ratacomb_stoner_controller.gd")
const ModConfig = preload("mod_config.gd")
const PurchaseRemindersController = preload("../hud/purchase_reminders_controller.gd")

var _context = null
var _ui = null
var _shop_overlay_gate = null
var _dev_tools = null
var _battle = null
var _has_replay: Callable

var _snapshot_builder = null
var _changes_comparer = null
var _last_snapshot = null
var _last_run_id := ""

var _advice = null
var _trinket_reminders = null
var _positional_trinkets = null
var _item_usage = null
var _ratacomb = null
var _purchase_reminders = null


func setup(context, ui, shop_overlay_gate, dev_tools, battle, has_replay: Callable = Callable()) -> void:
	_context = context
	_ui = ui
	_shop_overlay_gate = shop_overlay_gate
	_dev_tools = dev_tools
	_battle = battle
	_has_replay = has_replay

	_snapshot_builder = ShopSnapshot.new()
	_changes_comparer = ShopChanges.new()

	_advice = AdviceController.new()
	_advice.setup(_context)
	_advice.set_reminder_label(_ui.reminder_label)

	_ratacomb = RatacombStonerController.new()
	_ratacomb.setup(_context, _ui.reminder_label)

	# The two controllers stay independent; they feed tabs of the shared panel.
	_trinket_reminders = TrinketRemindersController.new()
	_trinket_reminders.setup(_ui.trinkets_panel.alerts_view, _context)

	_positional_trinkets = PositionalTrinketsController.new()
	_positional_trinkets.setup(_ui.trinkets_panel.bonuses_view, _context)

	_item_usage = ItemsUsedController.new()
	_item_usage.setup(_ui.items_used_panel, _context)

	_purchase_reminders = PurchaseRemindersController.new()
	_purchase_reminders.setup(_context, _ui.purchase_reminder_hint)


## Handle one shop poll. Returns true when the shop phase was processed (so the
## caller can record the phase); false when the run/manager is not ready yet.
func handle(state, phase_changed: bool) -> bool:
	var run = RunData.get_run_data()
	var manager = state.get("manager") if NodeUtils.has_property(state, "manager") else null
	if run == null or manager == null:
		return false

	var run_id := RunData.identity(run)
	var run_changed := not _last_run_id.is_empty() and _last_run_id != run_id
	_last_run_id = run_id

	var current_snapshot = _snapshot_builder.capture(run, manager, NodeUtils.has_property, _context.formatter.resolve_type_name)

	var trainer_changed := false
	if _last_snapshot != null:
		trainer_changed = _last_snapshot.trainer_id != current_snapshot.trainer_id

	if phase_changed:
		_battle.reset_log_guard()
		_ui.hide_battle_elapsed()
		if _shop_overlay_gate != null:
			_shop_overlay_gate.reset_for_shop()
		_log_phase_entry(run, manager)
		_dev_tools.on_shop_entered(state)
		if _context.logger.debug_logging:
			var held = run.get("trinket_ids") if NodeUtils.has_property(run, "trinket_ids") else []
			_dev_tools.log_trinket_icons(held if held != null else [])
		if _context.logger.deep_inspection:
			_context.logger.log_lines(_context.formatter.format_deep_inspect_shop(manager))
		# Trinket gains are battle-scoped (tracked during the battle state only), so no
		# shop-to-shop inventory diff happens here. The gains panel is shop-gated and already
		# holds this battle's gains; it simply becomes visible now that the shop is interactive.
		reset_transient(true, false)  # Reset suppression for new shop visit
		_ui.reset_shop_popups_for_shop()
	elif _last_snapshot != null and _context.logger.deep_inspection:
		# Full snapshot diffs are troubleshooting detail, not regular event logging.
		var comparison = _changes_comparer.compare(_last_snapshot, current_snapshot)
		if comparison.has_changes():
			_context.logger.log_lines(_context.formatter.format_snapshot_changes(comparison, run, manager, _context.logger.debug_logging))

	if run_changed or trainer_changed:
		_advice.on_trainer_changed()
		_battle.on_run_changed()  # Clear run-scoped state (gains panel, tracking)
		_trinket_reminders.on_trainer_changed()
		_ui.trinkets_panel.reset_alert_baseline()
		_positional_trinkets.on_trainer_changed()
		_ratacomb.clear()

	_advice.evaluate(current_snapshot, _shop_overlay_gate)
	_ratacomb.update(run, manager, _shop_overlay_gate)

	var current_day := int(run.get("current_round")) if NodeUtils.has_property(run, "current_round") else 1
	_trinket_reminders.update(run, _shop_overlay_gate)
	_positional_trinkets.update(run)
	_item_usage.update(run, manager)
	# Content changes already re-show the panel; this also undoes the defensive
	# phase hide when the content itself did not change.
	_ui.trinkets_panel.refresh_for_shop()
	if phase_changed:
		_ui.trinkets_panel.expand_alerts_if_present()
	# After the expand check, so buying a trinket mid-shop is not news next visit.
	_ui.trinkets_panel.acknowledge_alerts()

	var held_trinkets = run.get("trinket_ids") if NodeUtils.has_property(run, "trinket_ids") else []
	var view = state.get("view") if NodeUtils.has_property(state, "view") else null
	_ui.update_rank_odds(view, int(run.get("shop_rank")) if NodeUtils.has_property(run, "shop_rank") else 1, held_trinkets if held_trinkets != null else [])
	var total_hp := int(run.get("player_hp")) if NodeUtils.has_property(run, "player_hp") else 0
	_ui.update_base_hp(view, current_day, total_hp)
	var gate_allowed: bool = _shop_overlay_gate == null or _shop_overlay_gate.is_allowed()
	_ui.update_sell_values(view, gate_allowed)
	var blocked: bool = _ratacomb.current_stage() == RatacombStonerController.STAGE_BLOCKED
	_ui.update_blocked_indicators(view, blocked and gate_allowed)
	_ui.update_watchlist_button(view)
	_purchase_reminders.update(run, view)
	if _has_replay.is_valid():
		_ui.update_replay_button(view, bool(_has_replay.call()))

	_last_snapshot = current_snapshot
	return true


## Clear the advice reminder label and/or rule suppression when leaving a phase.
func reset_transient(clear_suppression: bool, clear_reminders: bool) -> void:
	_advice.reset_transient(clear_suppression, clear_reminders)
	if clear_reminders and _ratacomb != null:
		_ratacomb.clear()


## Forward a live settings change to the shop-only controllers.
func on_feature_toggled(key: String, value: bool) -> void:
	if key == ModConfig.KEY_DAY_REMINDERS:
		_advice.on_feature_toggled(key, value)
	elif key == ModConfig.KEY_PURCHASE_REMINDERS:
		_purchase_reminders.on_feature_toggled(key, value)


func _log_phase_entry(run, manager) -> void:
	_context.logger.log_event(_context.formatter.format_phase_entry("SHOP", run))
	if _context.logger.deep_inspection:
		_context.logger.log_lines(_context.formatter.format_phase_snapshot("SHOP", run, manager))
