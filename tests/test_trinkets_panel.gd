extends "test_runner.gd"
## Unit tests for the unified Trinkets panel: tab selection, activity dots,
## auto-expand on shop entry, and the single panel setting.

const TrinketsPanel = preload("../hud/trinkets_panel.gd")
const ModConfig = preload("../core/mod_config.gd")

const TEST_PANEL_STORE := "user://creature_comforts_test/trinkets_panel.cfg"


func _remove_store() -> void:
	if FileAccess.file_exists(TEST_PANEL_STORE):
		DirAccess.remove_absolute(TEST_PANEL_STORE)


func _reminder(name: String) -> Dictionary:
	return {"name": name, "desc": "text", "count": 1}


func _gain(id: String, name: String) -> Dictionary:
	return {"id": id, "name": name, "count": 1}


func test_tabs_and_default_selection() -> void:
	var panel = TrinketsPanel.new()
	assert_eq(TrinketsPanel.TABS.size(), 3)
	assert_eq(TrinketsPanel.TAB_LABELS[TrinketsPanel.TAB_ALERTS], "Alerts")
	assert_eq(TrinketsPanel.TAB_LABELS[TrinketsPanel.TAB_GAINED], "Gained")
	assert_eq(TrinketsPanel.TAB_LABELS[TrinketsPanel.TAB_BONUSES], "Bonuses")
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_ALERTS)
	panel.free()


func test_unknown_tab_is_ignored() -> void:
	var panel = TrinketsPanel.new()
	panel.select_tab("not_a_tab")
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_ALERTS)
	panel.select_tab(TrinketsPanel.TAB_BONUSES)
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_BONUSES)
	panel.free()


func test_selected_tab_is_persisted_and_restored() -> void:
	_remove_store()
	var config = ModConfig.new()
	config.use_store(TEST_PANEL_STORE)
	var panel = TrinketsPanel.new()
	panel.setup(config)
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_ALERTS)
	panel.select_tab(TrinketsPanel.TAB_BONUSES)
	panel.free()

	var restored = TrinketsPanel.new()
	restored.setup(config)
	assert_eq(restored.selected_tab(), TrinketsPanel.TAB_BONUSES, "tab survives a restart")
	restored.free()
	_remove_store()


func test_alerts_dot_follows_live_reminders() -> void:
	var panel = TrinketsPanel.new()
	assert_false(panel.alerts_indicator_visible())
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	assert_true(panel.alerts_indicator_visible())
	# Viewing the tab never clears it; only the reminders ending does.
	panel.select_tab(TrinketsPanel.TAB_ALERTS)
	assert_true(panel.alerts_indicator_visible())
	panel.alerts_view.hide_panel()
	assert_false(panel.alerts_indicator_visible())
	panel.free()


func test_gained_dot_clears_when_tab_opened() -> void:
	var panel = TrinketsPanel.new()
	panel.gained_view.show_gains([_gain("map", "Treasure Map")])
	assert_true(panel.gained_indicator_visible())
	panel.select_tab(TrinketsPanel.TAB_GAINED)
	assert_false(panel.gained_indicator_visible())
	panel.free()


func test_gained_dot_does_not_reflag_viewed_rewards() -> void:
	var panel = TrinketsPanel.new()
	var gains := [_gain("map", "Treasure Map")]
	panel.gained_view.show_gains(gains)
	panel.select_tab(TrinketsPanel.TAB_GAINED)
	panel.select_tab(TrinketsPanel.TAB_ALERTS)
	panel.gained_view.show_gains(gains)
	assert_false(panel.gained_indicator_visible(), "same rewards are not re-flagged")
	panel.gained_view.show_gains([_gain("disc", "Upgrade Disc"), _gain("map", "Treasure Map")])
	assert_true(panel.gained_indicator_visible(), "new rewards flag again")
	panel.free()


func test_gained_dot_clears_when_gains_are_dropped() -> void:
	var panel = TrinketsPanel.new()
	panel.gained_view.show_gains([_gain("map", "Treasure Map")])
	assert_true(panel.gained_indicator_visible())
	panel.gained_view.hide_panel()
	assert_false(panel.gained_indicator_visible())
	panel.free()


func test_header_dot_needs_alerts_or_gained() -> void:
	var panel = TrinketsPanel.new()
	assert_false(panel.header_indicator_visible())
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	assert_true(panel.header_indicator_visible())
	panel.alerts_view.hide_panel()
	assert_false(panel.header_indicator_visible())
	panel.gained_view.show_gains([_gain("map", "Treasure Map")])
	assert_true(panel.header_indicator_visible())
	panel.free()


func test_bonuses_never_flag_activity() -> void:
	var panel = TrinketsPanel.new()
	panel.bonuses_view.show_summary({
		"positional": {"has_any": true, "left": {}},
		"economical": {"has_any": false},
	})
	assert_false(panel.alerts_indicator_visible())
	assert_false(panel.gained_indicator_visible())
	assert_false(panel.header_indicator_visible())
	panel.free()


func test_disabled_panel_stays_hidden_but_keeps_content() -> void:
	var panel = TrinketsPanel.new()
	panel.set_enabled(false)
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	assert_false(panel.visible, "disabled panel never shows")
	panel.set_enabled(true)
	assert_true(panel.visible, "content is still held")
	panel.free()


func test_panel_stays_visible_when_all_tabs_are_empty() -> void:
	var panel = TrinketsPanel.new()
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	assert_true(panel.visible)
	panel.alerts_view.hide_panel()
	assert_true(panel.visible, "an empty panel stays available, collapsed")
	panel.free()


func test_refresh_for_shop_shows_empty_panel() -> void:
	var panel = TrinketsPanel.new()
	panel.hide_panel()
	panel.refresh_for_shop()
	assert_true(panel.visible, "the shop poll re-shows the panel even with no content")
	panel.free()


func test_expand_alerts_if_present_expands_collapsed_panel_on_alerts() -> void:
	var panel = TrinketsPanel.new()
	panel.set_minimized(true, false)
	panel.select_tab(TrinketsPanel.TAB_BONUSES)
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	panel.expand_alerts_if_present()
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_ALERTS)
	assert_false(panel.minimized)
	panel.free()


func test_expand_alerts_if_present_expands_when_already_on_alerts() -> void:
	var panel = TrinketsPanel.new()
	panel.set_minimized(true, false)
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	panel.expand_alerts_if_present()
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_ALERTS)
	assert_false(panel.minimized)
	panel.free()


func test_expand_alerts_if_present_ignores_empty_alerts() -> void:
	var panel = TrinketsPanel.new()
	panel.set_minimized(true, false)
	panel.select_tab(TrinketsPanel.TAB_BONUSES)
	panel.expand_alerts_if_present()
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_BONUSES)
	assert_true(panel.minimized)
	panel.free()


func test_expand_alerts_if_present_leaves_expanded_panel_alone() -> void:
	var panel = TrinketsPanel.new()
	panel.select_tab(TrinketsPanel.TAB_BONUSES)
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	panel.expand_alerts_if_present()
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_BONUSES, "an already-expanded panel keeps its tab")
	assert_false(panel.minimized)
	panel.free()


func test_expand_alerts_if_present_respects_disabled() -> void:
	var panel = TrinketsPanel.new()
	panel.set_minimized(true, false)
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	panel.set_enabled(false)
	panel.expand_alerts_if_present()
	assert_true(panel.minimized)
	assert_false(panel.visible)
	panel.free()


func test_expand_alerts_if_present_does_not_persist_tab() -> void:
	_remove_store()
	var config = ModConfig.new()
	config.use_store(TEST_PANEL_STORE)
	var panel = TrinketsPanel.new()
	panel.setup(config)
	panel.select_tab(TrinketsPanel.TAB_BONUSES)
	panel.set_minimized(true, false)
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	panel.expand_alerts_if_present()
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_ALERTS)
	assert_eq(config.trinkets_tab(), TrinketsPanel.TAB_BONUSES, "auto-open does not overwrite the saved tab")
	panel.free()
	_remove_store()


func test_refresh_for_shop_does_not_expand_or_change_tab() -> void:
	var panel = TrinketsPanel.new()
	panel.set_minimized(true, false)
	panel.select_tab(TrinketsPanel.TAB_BONUSES)
	panel.alerts_view.show_reminders([_reminder("Treasure Map")])
	panel.refresh_for_shop()
	assert_true(panel.minimized, "the shop poll must not expand the panel")
	assert_eq(panel.selected_tab(), TrinketsPanel.TAB_BONUSES, "the shop poll must not change the tab")
	assert_true(panel.visible)
	panel.free()


func test_expand_skips_alerts_already_acknowledged() -> void:
	var panel = TrinketsPanel.new()
	panel.set_minimized(true, false)
	panel.alerts_view.show_reminders([_gain("treasure_map", "Treasure Map")])
	panel.acknowledge_alerts()
	panel.expand_alerts_if_present()
	assert_true(panel.minimized, "seen alerts do not re-expand the panel")
	panel.free()


func test_expand_on_alert_gained_after_acknowledge() -> void:
	var panel = TrinketsPanel.new()
	panel.set_minimized(true, false)
	panel.alerts_view.show_reminders([_gain("treasure_map", "Treasure Map")])
	panel.acknowledge_alerts()
	panel.alerts_view.show_reminders([_gain("treasure_map", "Treasure Map"), _gain("upgrade_disc", "Upgrade Disc")])
	panel.expand_alerts_if_present()
	assert_false(panel.minimized, "a newly gained alert expands the panel")
	panel.free()


func test_expand_ignores_passive_trinkets() -> void:
	var panel = TrinketsPanel.new()
	panel.set_minimized(true, false)
	panel.alerts_view.show_reminders([_gain("power_band", "Power Band"), _gain("candy_jar", "Candy Jar")])
	panel.expand_alerts_if_present()
	assert_true(panel.minimized, "Power Band and Candy Jar never expand the panel")
	panel.alerts_view.show_reminders([_gain("power_band", "Power Band"), _gain("treasure_map", "Treasure Map")])
	panel.expand_alerts_if_present()
	assert_false(panel.minimized, "a non-passive alert alongside them still does")
	panel.free()


func test_reset_alert_baseline_makes_held_alerts_news_again() -> void:
	var panel = TrinketsPanel.new()
	panel.set_minimized(true, false)
	panel.alerts_view.show_reminders([_gain("treasure_map", "Treasure Map")])
	panel.acknowledge_alerts()
	panel.reset_alert_baseline()
	panel.expand_alerts_if_present()
	assert_false(panel.minimized)
	panel.free()
