extends GutTest
## v0.4.100：战斗可暂停；空伤入役（空槽触发的+3火焰，实弹不加不耗）。


const WHITE := CombatConstants.WHITE_AMMO_ID
const QISHI := CombatConstants.QISHI_AMMO_ID
const XULI := CombatConstants.XULI_AMMO_ID
const KONG := CombatConstants.KONGSHANG_AMMO_ID
const EMPTY := Magazine.EMPTY
const W := FireResolver.ID_WRATH


func before_each() -> void:
	DataRegistry.reload()
	BulletEffectRegistry.ensure_defaults()
	CampaignRules.reload()
	CombatState.boot_campaign = false
	CombatState.boot_sandbox = false


func after_each() -> void:
	if get_tree() != null and get_tree().paused:
		get_tree().paused = false
	CombatState.boot_campaign = false
	CombatState.boot_sandbox = false


func test_version_is_0_4_100() -> void:
	assert_eq(GameVersion.STRING, "0.4.100")
	var text := FileAccess.get_file_as_string("res://data/changelog.json")
	assert_true('"version": "0.4.100"' in text)
	assert_true("暂停" in text)
	assert_true("空伤" in text)


func test_kongshang_is_registered_from_editor() -> void:
	var ammo: Dictionary = DataRegistry.get_ammo(KONG)
	assert_eq(str(ammo.get("name")), "空伤")
	assert_eq(str(ammo.get("school")), "节奏")
	assert_eq(FireResolver.type_tag(KONG), "开始")
	assert_eq(int(ammo.get("base_damage", -1)), 0)
	assert_true(bool(ammo.get("enabled_in_combat", false)))
	assert_true(DataRegistry.is_ammo_reward_eligible(KONG))
	var ms: Dictionary = DataRegistry.muzzle_status_of(KONG)
	assert_eq(str(ms.get("id")), "kongshang")
	assert_eq(str(ms.get("effect_kind")), "empty_flat")
	assert_eq(int(ms.get("amount", 0)), 3)
	assert_true("只有空槽被击发" in str(ammo.get("special", "")))
	assert_eq(str(ammo.get("game_description")), "空槽被击发时+3")


func test_kongshang_only_buffs_and_consumes_on_empty_chambers() -> void:
	var details := FireResolver.compute_volley_details([KONG, WHITE, EMPTY, EMPTY])
	var dmg: Array = details["damages"]
	assert_almost_eq(float(dmg[0]), 0.0, 0.001, "空伤本身是 0 伤开始弹")
	assert_almost_eq(float(dmg[1]), 3.0, 0.001, "实弹不加空伤的+3")
	assert_almost_eq(float(dmg[2]), 3.0, 0.001)
	assert_almost_eq(float(dmg[3]), 3.0, 0.001)
	assert_eq(int(details["after"][0][0]["remaining"]), 2, "按本轮两个空槽授予 2 层")
	assert_eq(int(details["after"][1][0]["remaining"]), 2, "实弹不消耗空伤层")
	assert_eq(int(details["after"][2][0]["remaining"]), 1)
	assert_eq(details["after"][3].size(), 0)


func test_kongshang_grant_count_matches_empty_slots() -> void:
	var d3 := FireResolver.compute_volley_details([KONG, EMPTY, EMPTY, EMPTY, WHITE])
	assert_eq(int(d3["after"][0][0]["remaining"]), 3)
	assert_almost_eq(float(d3["damages"][4]), 3.0, 0.001)
	var d0 := FireResolver.compute_volley_details([KONG, WHITE, WHITE])
	assert_eq(d0["after"][0].size(), 0, "没有空槽则不授予")


func test_other_flames_still_ignore_empty_chambers() -> void:
	# 倍伤穿过空仓，白板仍 4.5；空仓伤害仍 0，且不消耗倍伤。
	var details := FireResolver.compute_volley_details([XULI, EMPTY, WHITE])
	assert_almost_eq(float(details["damages"][1]), 0.0, 0.001)
	assert_almost_eq(float(details["damages"][2]), 4.5, 0.001)
	assert_eq(int(details["after"][1][0]["remaining"]), 1)
	# 加伤弹仍逐层相加，不受空伤影响。
	var q: Array[float] = FireResolver.compute_volley_damages([QISHI, QISHI, WHITE])
	assert_almost_eq(q[2], 7.5, 0.0001)


func test_kongshang_fires_each_empty_as_plus_three() -> void:
	var cs := _ready_fight(41001)
	cs.magazine.set_slot(0, KONG)
	# 其余五仓保持空。同步连射会把空伤和五个空槽一次打完。
	var recs: Array = cs.fire_tap(true)
	assert_eq(recs.size(), 6)
	assert_eq(int(recs[0].get("ammo_id", 0)), KONG)
	for i in range(1, 6):
		assert_eq(int(recs[i].get("ammo_id", 0)), EMPTY, "第 %d 发应是空槽" % i)
		assert_eq(int(recs[i].get("planned_damage", -1)), 3)
	assert_eq(FireResolver.kongshang_layer_count(cs.volley_muzzle_buffs()), 0)
	assert_false(cs.has_armed_empty_shot())
	cs.player_fire_gate_remaining = 0.0
	assert_false(cs.can_fire(), "层数耗尽后不能继续打空槽")


func test_kongshang_live_between_empties_is_unbuffed() -> void:
	var cs := _ready_fight(41002)
	cs.magazine.set_slot(0, KONG)
	cs.magazine.set_slot(2, WHITE)
	var recs: Array = cs.fire_tap(false)
	assert_eq(recs.size(), 1)
	assert_eq(int(recs[0].get("ammo_id", 0)), KONG)
	assert_eq(FireResolver.kongshang_layer_count(cs.volley_muzzle_buffs()), 4)
	assert_true(cs.has_armed_empty_shot())
	cs.player_fire_gate_remaining = 0.0
	var empty1: Array = cs.take_volley_shot()
	assert_eq(empty1.size(), 1)
	assert_eq(int(empty1[0].get("ammo_id", 0)), EMPTY)
	assert_eq(int(empty1[0].get("planned_damage", -1)), 3)
	assert_eq(FireResolver.kongshang_layer_count(cs.volley_muzzle_buffs()), 3)
	cs.player_fire_gate_remaining = 0.0
	var live: Array = cs.take_volley_shot()
	assert_eq(live.size(), 1)
	assert_eq(int(live[0].get("ammo_id", 0)), WHITE)
	assert_eq(int(live[0].get("planned_damage", -1)), 3, "实弹不加空伤")
	assert_eq(FireResolver.kongshang_layer_count(cs.volley_muzzle_buffs()), 3, "实弹不消耗空伤")


func test_player_can_pause_and_resume_in_rush() -> void:
	var ui = add_child_autofree(load("res://scenes/combat.tscn").instantiate())
	await wait_process_frames(3)
	assert_not_null(ui.btn_pause)
	assert_eq(ui.btn_pause.text, "暂停")
	assert_true(ui.can_player_pause())
	assert_false(ui.is_player_paused())
	var elapsed0: float = ui.state.elapsed_sec
	ui.set_player_paused(true)
	assert_true(ui.is_player_paused())
	assert_true(ui.is_combat_frozen())
	assert_true(ui.player_pause_resume_button().visible)
	assert_eq(ui.btn_pause.text, "继续")
	await wait_seconds(0.45)
	assert_almost_eq(ui.state.elapsed_sec, elapsed0, 0.001, "暂停时战斗计时停住")
	ui.player_pause_resume_button().pressed.emit()
	assert_false(ui.is_player_paused())
	assert_false(ui.is_combat_frozen())
	assert_eq(ui.btn_pause.text, "暂停")
	await wait_seconds(0.25)
	assert_gt(ui.state.elapsed_sec, elapsed0)


func test_escape_toggles_player_pause() -> void:
	var ui = add_child_autofree(load("res://scenes/combat.tscn").instantiate())
	await wait_process_frames(3)
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	ui._on_player_pause_unhandled(ev)
	assert_true(ui.is_player_paused())
	var ev2 := InputEventKey.new()
	ev2.keycode = KEY_ESCAPE
	ev2.pressed = true
	ui._on_player_pause_unhandled(ev2)
	assert_false(ui.is_player_paused())


func test_campaign_and_sandbox_can_pause() -> void:
	CombatState.boot_campaign = true
	var ui = add_child_autofree(load("res://scenes/combat.tscn").instantiate())
	await wait_process_frames(4)
	CombatState.boot_campaign = false
	var cs: CombatState = ui.state
	cs.campaign_instant_transitions = true
	if cs.campaign_offer_pending:
		cs.campaign_pick_opening(0)
		if ui._reward_open:
			# opening 三选一：先选完才能暂停
			assert_false(ui.can_player_pause())
			ui.set_player_paused(true)
			assert_false(ui.is_player_paused())
			ui._on_reward_pick(0)
		await wait_process_frames(2)
	assert_true(ui.can_player_pause())
	ui.set_player_paused(true)
	assert_true(ui.is_player_paused())
	assert_true(ui.is_combat_frozen())
	ui.set_player_paused(false)
	assert_false(ui.is_player_paused())

	CombatState.boot_sandbox = true
	var sb = add_child_autofree(load("res://scenes/combat.tscn").instantiate())
	await wait_process_frames(3)
	CombatState.boot_sandbox = false
	assert_true(sb.can_player_pause())
	sb.set_player_paused(true)
	assert_true(sb.is_player_paused())
	sb.set_player_paused(false)


func test_pause_does_not_steal_reward_or_shop() -> void:
	var ui = add_child_autofree(load("res://scenes/combat.tscn").instantiate())
	await wait_process_frames(3)
	ui.state.pending_levelups = 1
	ui.state.reward_pending = true
	ui.state.reward_choices = [WHITE, 41, 52] as Array[int]
	ui._open_reward_panel_now()
	await wait_process_frames(2)
	assert_true(ui._reward_open)
	assert_true(ui.is_combat_frozen())
	ui.set_player_paused(true)
	assert_false(ui.is_player_paused(), "选奖励时不能打开玩家暂停")
	assert_true(ui._reward_open)
	assert_true(ui.is_combat_frozen())
	ui._on_reward_skip()
	await wait_process_frames(1)
	assert_false(ui.is_combat_frozen())

	ui._open_rush_shop()
	assert_true(get_tree().paused)
	ui.set_player_paused(true)
	assert_false(ui.is_player_paused())
	assert_true(get_tree().paused)
	ui._on_rush_shop_leave()
	assert_false(get_tree().paused)


func _ready_fight(seed_v: int) -> CombatState:
	var cs := CombatState.new(seed_v)
	cs.start_rush(seed_v, W)
	cs.pace_after_fire = false
	cs.defer_impacts = false
	cs.auto_enemy_advance = false
	while not cs.enemies.is_empty():
		cs.enemies.pop_back()
	cs.dev_spawn_enemy(1, 5)
	cs.enemies[0].hp = 999
	cs.enemies[0].max_hp = 999
	cs.enemies[0].atk = 0
	cs.magazine.clear()
	cs.magazine.start_index = 0
	cs._set_phase(CombatState.Phase.AWAIT_ACTION)
	return cs
