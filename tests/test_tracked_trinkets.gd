extends "test_runner.gd"
## Unit tests for core/tracked_trinkets.gd.

const TrackedTrinkets = preload("../core/tracked_trinkets.gd")


func _resolver(tid) -> String:
	return "N:" + str(tid)


func test_empty_held_list_returns_no_entries() -> void:
	assert_empty(TrackedTrinkets.build_entries([], _resolver))


func test_untracked_ids_are_ignored() -> void:
	assert_empty(TrackedTrinkets.build_entries(["junk", "zenith_stone"], _resolver))


func test_counts_duplicates() -> void:
	var entries := TrackedTrinkets.build_entries(["mini_duplicator", "mini_duplicator"], _resolver)
	assert_eq(entries.size(), 1)
	assert_eq(entries[0]["count"], 2)
	assert_eq(entries[0]["name"], "N:mini_duplicator")


func test_entries_follow_catalog_order() -> void:
	var entries := TrackedTrinkets.build_entries(["greedy_gloves", "mini_duplicator"], _resolver)
	assert_eq(entries.size(), 2)
	assert_eq(entries[0]["name"], "N:mini_duplicator")
	assert_eq(entries[1]["name"], "N:greedy_gloves")


func test_description_is_included() -> void:
	var entries := TrackedTrinkets.build_entries(["treasure_map"], _resolver)
	assert_eq(entries[0]["desc"], TrackedTrinkets.TRACKED_DESCRIPTIONS["treasure_map"])


func test_entries_carry_the_trinket_id() -> void:
	var entries := TrackedTrinkets.build_entries(["treasure_map"], _resolver)
	assert_eq(entries[0]["id"], "treasure_map")


func test_passive_ids_are_power_band_and_candy_jar() -> void:
	assert_true(TrackedTrinkets.is_passive("power_band"))
	assert_true(TrackedTrinkets.is_passive("candy_jar"))
	assert_false(TrackedTrinkets.is_passive("treasure_map"))


func test_has_attention_entry_ignores_passive_only_lists() -> void:
	assert_false(TrackedTrinkets.has_attention_entry([{"id": "power_band", "count": 1}, {"id": "candy_jar", "count": 1}]))
	assert_true(TrackedTrinkets.has_attention_entry([{"id": "power_band", "count": 1}, {"id": "treasure_map", "count": 1}]))
	assert_false(TrackedTrinkets.has_attention_entry([]))


func test_has_new_attention_needs_a_higher_non_passive_count() -> void:
	var map := {"id": "treasure_map", "count": 1}
	var band := {"id": "power_band", "count": 1}
	assert_true(TrackedTrinkets.has_new_attention([map], {}), "unseen alert is news")
	assert_false(TrackedTrinkets.has_new_attention([map], {"treasure_map": 1}), "already seen")
	assert_true(TrackedTrinkets.has_new_attention([{"id": "treasure_map", "count": 2}], {"treasure_map": 1}), "extra copy is news")
	assert_false(TrackedTrinkets.has_new_attention([band], {}), "a new passive trinket is never news")
	assert_false(TrackedTrinkets.has_new_attention([], {"treasure_map": 1}), "consumed alerts are not news")
