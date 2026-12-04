extends GutTest
## v0.4.99：加伤弹改为每层+50%逐层相加；倍伤弹仍逐层相乘；同步吃拍流派。


func before_each() -> void:
	DataRegistry.reload()
	BulletEffectRegistry.ensure_defaults()
	CampaignRules.reload()
	CombatState.boot_campaign = false
	CombatState.boot_sandbox = false


func test_version_is_at_least_0_4_99() -> void:
	assert_true(GameVersion.STRING.naturalnocasecmp_to("0.4.99") >= 0)
	assert_true("0.4.99" in FileAccess.get_file_as_string("res://data/changelog.json"))


func test_jia_shang_stacking_is_additive() -> void:
	var ammo: Dictionary = DataRegistry.get_ammo(CombatConstants.QISHI_AMMO_ID)
	var special := str(ammo.get("special", ""))
	assert_true("多层逐层相加" in special, special)
	assert_false("多层逐层相乘" in special)
	var ms: Dictionary = DataRegistry.muzzle_status_of(CombatConstants.QISHI_AMMO_ID)
	assert_eq(str(ms.get("stack_mode", "")), "add")
	assert_almost_eq(float(ms.get("effect_per_stack", 0)), 0.5, 0.001)
	assert_true("多层逐层相加" in str(ms.get("effect_description", "")), str(ms.get("effect_description", "")))
	# 一颗加伤弹授予两层：第一发白板 3×(1+0.5×2)=6；消耗一层后第二发 3×1.5=4.5→5。
	var dmg: Array[int] = FireResolver.compute_shot_damages(
		[CombatConstants.QISHI_AMMO_ID, CombatConstants.BAIBAN_AMMO_ID, CombatConstants.BAIBAN_AMMO_ID]
	)
	assert_eq(int(dmg[1]), 6)
	assert_eq(int(dmg[2]), 5)


func test_jia_shang_three_layers_add_not_multiply() -> void:
	var d: Array[float] = FireResolver.compute_volley_damages(
		[CombatConstants.QISHI_AMMO_ID, CombatConstants.QISHI_AMMO_ID, CombatConstants.BAIBAN_AMMO_ID]
	)
	# 两颗加伤弹分别授予 2 层和 1 层，同效果层数先相加共 3 层：3×(1+0.5×3)=7.5，不是 3×1.5³=10.125。
	assert_almost_eq(d[2], 7.5, 0.0001)


func test_xuli_and_empty_beat_remain_multiplicative() -> void:
	var xuli: Dictionary = DataRegistry.muzzle_status_of(CombatConstants.XULI_AMMO_ID)
	assert_eq(str(xuli.get("effect_kind", "")), "damage_mult")
	assert_almost_eq(FireResolver.apply_flames(3.0, [
		{"id": "xuli", "effect_kind": "damage_mult", "effect_per_stack": 1.5, "remaining": 2}
	]), 3.0 * 2.25, 0.0001)
	assert_eq(str(DataRegistry.get_ammo(59).get("name")), "空拍")
	var kong: Dictionary = DataRegistry.muzzle_status_of(59)
	# 空拍仍是 damage_pct 默认相乘：两层 ×2×2=×4。
	assert_eq(str(kong.get("stack_mode", "")), "")
	assert_almost_eq(FireResolver.apply_flames(3.0, [
		{"id": "empty_beat", "effect_kind": "damage_pct", "effect_per_stack": 1.0, "remaining": 2}
	]), 12.0, 0.0001)


func test_chi_pai_school_synced() -> void:
	var row: Dictionary = DataRegistry.get_ammo(66)
	assert_eq(str(row.get("name")), "吃拍")
	assert_eq(str(row.get("school")), "节奏")
	assert_true(row.get("tags").has("节奏"), str(row.get("tags")))
	assert_true(row.get("tags").has("中间"), str(row.get("tags")))


func test_jia_shang_status_text_is_additive() -> void:
	var ms: Dictionary = DataRegistry.muzzle_status_of(CombatConstants.QISHI_AMMO_ID).duplicate(true)
	ms["remaining"] = 2
	assert_eq(DataRegistry.format_muzzle_status_effect(ms), "每层伤害+50%；当前×2")


func test_editor_marks_jia_shang_and_chi_pai_in_game() -> void:
	var raw := FileAccess.get_file_as_string("res://companion/bullet-editor/data.json")
	var data: Dictionary = JSON.parse_string(raw)
	var by_id := {}
	for b in data.get("bullets", []):
		by_id[str(b.get("id"))] = b
	assert_true(bool(by_id["b20261113-133057-zror"].get("in_game")))
	assert_true(bool(by_id["b20261125-102405-11rn"].get("in_game")))
	# v0.4.100：空伤已入役（见 test_rr_v04100）。
	assert_true(bool(by_id["b20261127-202509-wyf9"].get("in_game")))
