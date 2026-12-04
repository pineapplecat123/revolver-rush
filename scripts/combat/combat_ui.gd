extends Control
## rush! 战斗 UI（竖屏三等分）：上=战斗区，中=转轮+弹药袋，下=操作区（随时手动装弹 / 随时单发射击）。
## 转轮：大盘(_disk)带着六小圆整盘转；红击发圈与装弹标挂在 MagWheel 上不转。
## 击发点=正上固定；上弹口=左上固定；手动装弹装左上→转60°（半匣可继续补，不倾倒）；点射一次打 1 发；敌人每帧连续向左滑行（v0.3.3）。
## rush!：每 5 波奖励后进商店（复用 ShopState）；受击飘字带弧线轨迹。无战斗日志。

const ShopState = preload("res://scripts/shop/shop_state.gd")
const ShopConstants = preload("res://scripts/shop/shop_constants.gd")
const BagPhysicsBox = preload("res://scripts/combat/bag_physics_box.gd")
const ExplosionVfxScript = preload("res://scripts/combat/explosion_vfx.gd")
const PixelFxSpawnScript = preload("res://scripts/combat/pixelfx_spawn.gd")
const BurnVfxScript = preload("res://scripts/combat/burn_vfx.gd")
const GoldCoinVfxScript = preload("res://scripts/combat/gold_coin_vfx.gd")
const XpOrbVfxScript = preload("res://scripts/combat/xp_orb_vfx.gd")
const CampaignBackdropScript = preload("res://scripts/combat/campaign_backdrop.gd")
const ShopHouseScript = preload("res://scripts/combat/shop_house.gd")
const GumballMachineScript = preload("res://scripts/combat/gumball_machine.gd")
const TrashCanScript = preload("res://scripts/combat/trash_can.gd")
const GumballCloseupScript = preload("res://scripts/combat/gumball_closeup.gd")

## 竖屏 720 宽：10 格 × 68 = 680
const CELL_W := 68
const CELL_H := 150
const UNIT_W := 56.0
const UNIT_H := 96.0
const GROUND_LINE_H := 4.0
const WHEEL_SIZE := 220.0
const CHAMBER_SIZE := 58.0
const WHEEL_RADIUS := 78.0
const DISK_BG_SIZE := 210.0
## v0.4.47 击发指示圈：浅白，位置仍在正上固定。
const FIRE_RING_COLOR := Color(0.90, 0.93, 0.98, 1.0)
const FIRE_RING_GLOW_COLOR := Color(0.82, 0.88, 1.0, 0.42)
## 转轮整体动画速度倍率（v0.3.3：×1.5，即下列转轮时长 ÷1.5）。
const WHEEL_SPEED_MULT := 1.5
const FIRE_SHOT_DELAY := 0.4 / WHEEL_SPEED_MULT
const FIRE_FLASH_HOLD := 0.2 / WHEEL_SPEED_MULT
const POST_FIRE_STATUS_DELAY := 0.45
## v0.3.5 连点射击：转盘快速补间（可被下一次点击打断），额外轮弹道错开。
const FIRE_ROT_SEC := 0.06
## v0.4.26：实弹出膛后在红圈下停一下再转走（看清打的是哪一仓）。连射 / 倾泻。
const VOLLEY_FIRE_HOLD_SEC := 0.05
const EXTRA_SHOT_STAGGER_SEC := 0.05
## v0.4.20 墓碑：袋里幽灵先飞到转轮（手枪）再一起射出，这段聚拢时长（短，不卡操作）
const GHOST_GATHER_SEC := 0.16
const STEP_ROT_DURATION := 0.18 / WHEEL_SPEED_MULT
const ROLL_ANIM_BASE := 0.45 / WHEEL_SPEED_MULT
const ROLL_ANIM_PER_STEP := 0.06 / WHEEL_SPEED_MULT
const ROLL_ANIM_MAX := 1.05 / WHEEL_SPEED_MULT
const ROLL_VISUAL_EXTRA_TURNS := 1
const LOAD_INSERT_PAUSE := 0.14 / WHEEL_SPEED_MULT
## 战斗节奏全局倍率：装弹间隔 / 射击间隔与拖尾飞行 / 转轮旋转 统一除以该值（越大越快）
const COMBAT_SPEED_MIN := 0.5
const COMBAT_SPEED_MAX := 2.0
const COMBAT_SPEED_STEP := 0.25
const COMBAT_SPEED_DEFAULT := 1.0
const BAG_GRID_COLS := 3
const BAG_CELL_MIN := Vector2(56, 56)
## 竖屏操作区：两颗大按钮（手动装弹 / 射击）
const ACTION_BTN_FONT := 40
## 竖屏弹窗最大宽（720 基准视口留边）
const MODAL_MAX_W := 690.0
const BULLET_HOLD_MOVE_PX := 10.0  # Logical viewport pixels; jitter is not a drag.
var _bullet_hold_kind: String = ""
var _bullet_hold_ammo: int = -1
var _bullet_hold_key: int = -1
var _bullet_hold_pointer: int = -2  # -1 mouse; >=0 touch index; -2 none
var _bullet_hold_origin := Vector2.ZERO
var _bullet_hold_elapsed: float = 0.0
var _bullet_drag_pointer: int = -2

const LONG_PRESS_SEC := 0.45
const DETAIL_PANEL_W := 360.0
const DETAIL_PANEL_H := 320.0
const DMG_FLOAT_DURATION := 0.85
const DMG_FLOAT_RISE := 78.0
const DMG_FLOAT_FONT_MIN := 52
const DMG_FLOAT_FONT_MAX := 144
const SHAKE_MIN_PX := 8.0
const SHAKE_MAX_PX := 42.0
const SHAKE_DURATION := 0.28
## 射击轨迹：弹头形尖头 + 宿主本地渐隐长尾（连续条，头尾衔接成整体）
## 尾长相对 v0.2.55（960）再 ×2；飞行时长 ×2（速度约减半）；开炮瞬间按已飞距离裁切
const SHOT_TRAIL_LEN := 1920.0
const SHOT_TRAIL_THICK := 5.8
const SHOT_OUTLINE_PAD := 2.6
const SHOT_GLOW_PAD := 7.0
const SHOT_HEAD_SIZE := 18.0
const SHOT_HEAD_GLOW := 28.0
## v0.4.27 一体弹道：亮弹头段长度、前探、光晕加宽（很淡）
const SHOT_TIP_LEN := 10.0
const SHOT_TIP_LEAD := 0.0
const SHOT_STREAK_HALO := 5.0
## 火药屑：每发粒子数 / 全场同时最多几条
const POWDER_PARTICLES := 56
const POWDER_EMBERS := 16
const SIN_STREAK_EXTRA := 9.0
const POWDER_MAX_EMITTERS := 10
const SHOT_TRAVEL_SEC := 0.14
const SHOT_TRAVEL_SEC_PER_CELL := 0.032
const BLOOD_BURST_MIN := 8
const BLOOD_BURST_MAX := 20
## 致死血浆爆开（仍受全局并发上限约束，避免射击卡死）
const BLOOD_DEATH_BURST_MIN := 32
const BLOOD_DEATH_BURST_MAX := 56
## 同时存活的血滴上限；超出则削减本波生成量
## 峰值按「残留命中血 + 致死爆发」留余量（约 20+56），避免死亡爆被削峰
const BLOOD_ACTIVE_MAX := 96
const BLOOD_GRAVITY := 1350.0
const BLOOD_STAIN_FADE_SEC := 2.4
## 拖尾历史段数。v0.4.22 加长一倍（4→8），血尾大约长一倍。
const BLOOD_TRAIL_HISTORY := 8
## 拖尾头部粗细下限；实际按血滴尺寸匹配，尾部渐细（见 _blood_trail_push）
const BLOOD_TRAIL_SEG_W_MIN := 4.0
## 回收池上限：≥ ACTIVE_MAX*(1+TRAIL_HISTORY)=864，留余量避免冷分配
const BLOOD_POOL_MAX := 960
## 战斗 VFX（飙血/枪线）低于遮罩与奖励/商店等模态，避免盖住选奖
const Z_BLOOD_STAIN := 12
const Z_BLOOD_TRAIL := 40
const Z_BLOOD_DROP := 41
const Z_SHOT_VFX := 42
## pixelfx（BAKED）：只换枪口闪光和子弹命中。血/碎块/弹道不动。
const PIXELFX_SCALE := 1.75
const PIXELFX_MUZZLE_ID := "projectiles/muzzle-pistol"
const PIXELFX_HIT_ID := "impacts/bullet-impact"
## 特效原点在「地面」，闪光/命中点在它上方这么多像素（特效自己的 meta.options.height）。
const PIXELFX_MUZZLE_HEIGHT := 26.0
const PIXELFX_HIT_HEIGHT := 24.0
const Z_DMG_FLOAT := 43
const Z_PICKUP := 58
const Z_SCREEN_FX := 64
const Z_EXPLOSION := 72
const Z_MODAL_DIMMER := 80
const Z_MODAL_PANEL := 90
const Z_WAVE_BANNER := 100
## Top menu / 阶段 / HP must stay readable in front of the large muzzle flame,
## but still sit under modal dimmers (80) and reward panels (90).
const Z_TOP_HUD := 70
## 清场后等飙血播一会儿再弹三选一（墙钟秒，不受战斗速度滑条影响）
const REWARD_SHOW_DELAY_SEC := 0.0  ## v0.3.9：升级立即暂停弹出（飞行中的子弹/飚血一起冻结，选完接着播）
const WAVE_BANNER_FADE_IN := 0.28
const WAVE_BANNER_HOLD := 0.70
const WAVE_BANNER_FADE_OUT := 0.40
const WAVE_BANNER_FONT_SIZE := 128
const Z_WAVE_BANNER_DIMMER := 99

const COL_PHASE := Color(0.86, 0.90, 0.93)
const COL_HP_OK := Color(0.62, 0.82, 0.70)
const COL_HP_LOW := Color(0.86, 0.52, 0.50)
const COL_BAG := Color(0.70, 0.82, 0.90)
const COL_DISCARD := Color(0.74, 0.72, 0.82)
const COL_GOLD := Color(0.78, 0.72, 0.52)
const COL_TURN := Color(0.70, 0.74, 0.78)
const COL_REWARD_TITLE := Color(0.90, 0.93, 0.96)
const COL_REWARD_HINT := Color(0.70, 0.75, 0.80)
const COL_REWARD_BTN := Color(0.90, 0.93, 0.96)

var state: CombatState
var _chamber_panels: Array[Panel] = []
var _disk: Control = null
var _disk_bg: Panel = null
var _dev_open: bool = false
var _detail_open: bool = false
var _detail_ammo_id: int = -1
var _hover_ammo_id: int = -1
var _long_press_ammo_id: int = -1
var _long_press_timer: Timer = null
var _detail_from_hover: bool = false
var _detail_from_long_press: bool = false
var _ammo_detail_title: Label = null
var _bag_inv_fingerprint: String = ""
var _bag_physics: BagPhysicsBox = null
## feat/gameplay-redo：手区 + 拖拽装弹/调序
var _hand_slot_panels: Array = []  # HandBulletView
var _drag_kind: String = ""  # "hand" | "chamber"
var _drag_index: int = -1
var _drag_ghost: Control = null
var _drag_active: bool = false
var _drag_snap_chamber: int = -1
var _drag_snap_hand: bool = false
## 手区散落：按 hand_uid 记住位置。倒出（dirty）或手区尺寸变了才整手重撒。
var _hand_scatter_sig: String = ""
var _hand_scatter_multi: String = ""
var _hand_scatter_positions: Array = []  # Vector2 top-left，与当前手序对齐
var _hand_pos_by_uid: Dictionary = {}
var _hand_scatter_dirty: bool = true
var _hand_from_pour: bool = false  # 倒出落地后保持落点，不要整手重排
var _dump_pouring: bool = false
var _hand_layout_area: Vector2 = Vector2.ZERO
var _hand_ball_px: float = 48.0
var _fit_settle_queued: bool = false
const HAND_BALL_SIZE := 48.0
const DRAG_SNAP_PX := 42.0
## Below this viewport the fixed mins (wheel, board, buttons) would clip. Layout at this size and scale down.
const UI_FIT_MIN := Vector2(704, 980)
var _sin_panel: PanelContainer = null
var _sin_pick_open: bool = false
var _bag_refreshing: bool = false
var _firing: bool = false
var _rolling: bool = false
var _loading: bool = false
var _wheel_animating: bool = false
## 盘面视觉步数（整数格的浮点，供 Tween；每步 = 60°）
var _wheel_visual_steps: float = 0.0
var _fire_flash_tween: Tween
## 击发黄闪所在仓；仅闪光期间有效，转盘前必须清掉（勿随盘转动）。
var _fire_flash_slot: int = -1
var _disk_tween: Tween
var _fire_disk_tweening: bool = false
var _fire_disk_target: float = 0.0
var _in_flight_shots: int = 0
var _fire_ring: Panel = null
var _fire_ring_glow: Panel = null
var _fire_ring_shimmer: Tween = null
var _load_marker: Label = null
var _muzzle_label: Label = null  ## 「枪口：」框外标签
const MUZZLE_SLOT_W := 300.0
var _muzzle_slot: Control = null  ## 固定占位，防枪口状态撑开 MagCol
var _combat_speed: float = COMBAT_SPEED_DEFAULT
var _speed_row: HBoxContainer = null
## v0.4.44 沙盒：顶部三分之一控制台（袋/手加减）+ 伤害统计 HUD
const SB_TOUCH_H := 60.0  ## 可点控件最小高（逻辑像素，视口 720 宽）
const SB_AMMO_BTN_H := 96.0  ## 袋/手加减按钮：加大方便点按
const SB_AMMO_BTN_MIN_W := 100.0
const SB_AMMO_BTN_FONT := 30
const SB_STEP_BTN_W := 56.0
const SB_STEP_VAL_W := 64.0
const SB_FONT := 24
const SB_FONT_SMALL := 21
const SB_GAP := 8
const SB_TAP_MAX_PX := 14.0  ## 超过此位移视为滚动，松手不再加减弹药
const SB_STATS_H := 118.0
const SB_CONSOLE_FRAC := 0.33  ## 控制台约占屏高三分之一
var _sandbox_tab: int = 0  ## 兼容旧调用，已无页签
var _sb_count_nodes: Dictionary = {}  ## ammo_id -> {bag, hand, bag_plus, bag_minus, hand_plus, hand_minus}
var _ghost_gather_from: Array = []  ## v0.4.20 开火前袋内幽灵屏幕位置
var _sb_stats_panel: PanelContainer = null
var _sb_stats_main: Label = null
var _sb_stats_sub: Label = null
var _sb_stats_mod: Label = null
var _sb_fire_split: VBoxContainer = null
var _sb_btn_manual_fire: Button = null
var _sb_btn_auto_fire: Button = null
var _sb_bag_view_epoch: int = -1
var _sb_preset_status: Label = null
var _sb_btn_save_preset: Button = null
var _sb_btn_restore_preset: Button = null
var _sb_btn_walk_preview: Button = null
var _speed_slider: HSlider = null
var _speed_value_label: Label = null
var _muzzle_panel: PanelContainer = null  ## 透明命中层（悬停/长按）
var _muzzle_chips: HBoxContainer = null
var _muzzle_chip_nodes: Array = []  ## [{label, bar}] 与 muzzle_status_entries 同序
var _muzzle_chip_sig: String = ""
var _muzzle_tip_panel: PanelContainer = null
var _muzzle_tip_body: RichTextLabel = null
var _muzzle_tip_open: bool = false
var _muzzle_tip_from_hover: bool = false
var _muzzle_tip_from_long_press: bool = false
var _long_press_kind: String = ""  ## "ammo" | "muzzle"
## 每格独立抖动 tween（key=cell）；不再整块棋盘抖
var _cell_shake_tweens: Dictionary = {}
## v0.4.21 骨骼动画玩家（纯表现）：挂在玩家格 UnitBody 上，替代蓝色方块
var _skel_player: SkeletonPlayer = null
var _muzzle_status_hud = null
var _volley_buff_host: HBoxContainer = null  ## 「枪口：」后的齐射加强图标槽
const MuzzleStatusHudScript := preload("res://scripts/combat/muzzle_status_hud.gd")
## 小动物怪（纯表现）：EnemyInstance.get_instance_id() → SkeletonEnemy
var _skel_enemies: Dictionary = {}
## v0.4.34 燃烧特效池（挂骨骼/UnitBody，回收复用）
var _burn_vfx_by_eid: Dictionary = {}
var _burn_vfx_pool: Array = []

## 开火结算时暂存飘字/抖动，等射线飞到再播
var _defer_hit_vfx: bool = false
var _pending_hit_vfx: Array = []
## 本发朝子弹来源的单位向量（= -飞行方向）；仅在 _blood_shot_dir_active 时用于偏轴喷溅
var _blood_spray_dir: Vector2 = Vector2.ZERO
## 枪线飞行/命中结算窗口：有子弹来源才偏轴喷；否则四面八方
var _blood_shot_dir_active: bool = false
## 当前未落地血滴数（含死亡血浆）
var _blood_active_drops: int = 0
## ColorRect 回收池（血滴/拖尾段）
var _blood_pool: Array = []
var _reward_open: bool = false
## 胜利后延迟弹出奖励：token 用于取消过期 await
var _reward_delaying: bool = false
var _reward_italic_font: Font = null
var _reward_delay_token: int = 0
var _wave_banner_label: Label = null
var _wave_banner_dimmer: ColorRect = null
var _wave_bannering: bool = false  ## v0.3.8 无波次：恒 false（保留字段供旧门控）
var _xp_bar_root: Control = null
var _xp_bar_fill: ColorRect = null
var _xp_bar_label: Label = null
var _ammo_detail_panel: PanelContainer = null
var _ammo_detail_body: RichTextLabel = null
var _shop: ShopState = ShopState.new()
var _shop_open: bool = false
var _player_paused: bool = false
var _pause_panel: PanelContainer = null
var _pause_resume_btn: Button = null
var _pause_blocker: Control = null
var _pause_input_hook: Node = null
var _shop_temps: Array = []
var _shop_disc_temps: Array = []  ## v0.4.29 店里弃牌堆的临时寿命（与 _shop.discard 同序）
var _campaign_backdrop: CampaignBackdrop = null
var _shop_house: ShopHouse = null
var _gumball_machine: GumballMachine = null
var _trash_can: TrashCan = null
var _alley_panel: PanelContainer = null
var _modal_canvas: CanvasLayer
var _modal_root: Control
var _alley_title: Label = null
var _alley_gold: Label = null
var _alley_hint: Label = null
var _alley_result: Label = null
var _alley_use_btn: Button = null
var _alley_leave_btn: Button = null
var _gumball_closeup: GumballCloseup = null
var _cat_hidden_in_house: bool = false
var _volley_ui_running: bool = false
## v0.4.24：连射步进中（用慢一点、看得清的转一格动画）；上一发转盘动画时长（未乘速度）。
var _volley_stepping: bool = false
## v0.4.26 击发核对：每发实弹出膛那一帧，记录红圈下（按盘面真实角度算）的仓、逻辑击发仓、该仓显示的弹。
var shot_audit: Array = []
## 已在逻辑里打掉、但画面上还没出膛的仓：slot → ammo_id（出膛转走前仍显示原弹）
var _display_hold: Dictionary = {}
## v0.4.26 地图商店独立覆盖块：每帧按连续格坐标定位（旧版借用格子 UnitBody，_refresh_board 会把它弹回格心 → 一顿一顿）
var _shop_overlay: Panel = null
## v0.4.26 小动物朝向：记上一帧连续 x，判断行进方向
var _enemy_last_x: Dictionary = {}
var _last_fire_rot_sec: float = 0.0
var _player_rings: EnemyStatusRings = null
var _pickup_layer: Control = null
var _punch_left: float = 0.0
var _punch_power: float = 0.0
var _shop_panel: PanelContainer = null
var _shop_title: Label = null
var _shop_gold_label: Label = null
var _shop_hint: Label = null
var _shop_stock: VBoxContainer = null
var _shop_bag_list: VBoxContainer = null
var _shop_msg: Label = null
var _btn_shop_reroll: Button = null
var _btn_shop_leave: Button = null

@onready var phase_label: Label = %PhaseLabel
@onready var hp_label: Label = %HpLabel
@onready var bag_label: Label = %BagLabel
@onready var discard_label: Label = %DiscardLabel
@onready var gold_label: Label = %GoldLabel
@onready var turn_label: Label = %TurnLabel
@onready var board_row: HBoxContainer = %BoardRow
@onready var mag_title: Label = %MagTitle
@onready var mag_wheel: Control = %MagWheel
@onready var fire_marker: Label = %FireMarker
@onready var btn_manual_load: Button = %BtnManualLoad
@onready var btn_auto_load: Button = %BtnAutoLoad
@onready var btn_fire: Button = %BtnFire
@onready var hand_panel: PanelContainer = %HandPanel
@onready var hand_header_label: Label = %HandHeaderLabel
@onready var hand_slots: Control = %HandSlots
@onready var btn_dev: Button = %BtnDev
@onready var btn_pause: Button = %BtnPause
@onready var btn_menu: Button = %BtnMenu
@onready var btn_export_log: Button = %BtnExportLog
@onready var result_label: Label = %ResultLabel
@onready var btn_next_wave: Button = %BtnNextWave
@onready var bag_panel: PanelContainer = %BagPanel
@onready var bag_list: VBoxContainer = %BagList
@onready var bag_header_label: Label = %BagHeaderLabel
@onready var dev_panel: PanelContainer = %DevPanel
@onready var reward_panel: PanelContainer = %RewardPanel
@onready var reward_title: Label = %RewardTitle
@onready var reward_gold_label: Label = %RewardGoldLabel
@onready var reward_hint: Label = %RewardHint
@onready var reward_choices: HBoxContainer = %RewardChoices
@onready var btn_reward_skip: Button = %BtnRewardSkip
@onready var btn_reward_next: Button = %BtnRewardNext
@onready var dimmer: ColorRect = %Dimmer
@onready var version_label: Label = %VersionLabel


func _ready() -> void:
	RrAa.apply_to_viewport(get_viewport())
	state = CombatState.new()
	state.free_walk = true  # v0.4.28 实战：视野外刷怪走进来、个体速度差、可重叠
	state.phase_changed.connect(func(_p): _refresh())
	state.state_changed.connect(_refresh)
	state.enemy_damaged.connect(_on_enemy_damaged)
	state.explosive_detonated.connect(_on_explosive_detonated)
	state.player_damaged.connect(_on_player_damaged)
	state.gold_gained.connect(_on_gold_gained)
	state.gold_drop_spawned.connect(_on_gold_drop_spawned)
	state.xp_orb_spawned.connect(_on_xp_orb_spawned)
	btn_manual_load.pressed.connect(_on_manual_load)
	btn_auto_load.pressed.connect(_on_auto_load)
	btn_fire.pressed.connect(_on_fire)
	btn_dev.pressed.connect(_toggle_dev)
	btn_next_wave.pressed.connect(_on_next_wave)
	btn_menu.pressed.connect(_on_menu_pressed)
	if btn_pause != null:
		btn_pause.pressed.connect(_on_pause_pressed)
	if btn_export_log != null:
		btn_export_log.pressed.connect(_on_export_log_pressed)
	btn_reward_skip.pressed.connect(_on_reward_skip)
	btn_reward_next.pressed.connect(_on_reward_continue)
	dimmer.gui_input.connect(_on_dimmer_input)
	version_label.text = "v%s" % GameVersion.STRING
	mag_title.text = "转轮"
	var hint_lab: Label = get_node_or_null("%HintLabel") as Label
	if hint_lab != null:
		hint_lab.text = "倒出：补到手中6发；余弹先倒完，袋空补袋后继续倒。射击前未装弹回袋。"
	_style_overlay_panels()
	_style_corner_buttons()
	_ensure_campaign_backdrop()
	_ensure_shop_house()
	_ensure_alley_props()
	_ensure_long_press_timer()
	_ensure_enemy_auto_timer()
	_build_board_cells()
	_ensure_skeleton_player()
	_bind_enemy_animal_signals()
	_build_wheel_chambers()
	_build_ammo_detail_panel()
	_build_rush_shop_panel()
	_build_sin_pick_panel()
	_wire_dev_buttons()
	bag_panel.visible = true
	dev_panel.visible = false
	reward_panel.visible = false
	dimmer.visible = false
	_ensure_modal_canvas()
	_ensure_pause_overlay()
	for panel in [dimmer, reward_panel, dev_panel, _shop_panel, _sin_panel]:
		if panel != null:
			panel.reparent(_modal_root, false)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	dimmer.z_index = Z_MODAL_DIMMER
	if reward_panel != null:
		reward_panel.z_index = Z_MODAL_PANEL + 10
	var _dev_ci := get_node_or_null("%DevPanel") as CanvasItem
	if _dev_ci != null:
		_dev_ci.z_index = Z_MODAL_PANEL
	_ensure_top_labels_uncropped()
	_ensure_top_hud_reads_over_muzzle_flame()
	_ensure_combat_layout()
	if not resized.is_connected(_on_combat_resized):
		resized.connect(_on_combat_resized)
	call_deferred("_fit_combat_viewport")
	_ensure_muzzle_hud()
	_ensure_muzzle_status_hud()
	_ensure_speed_hud()
	_fit_modals_portrait()
	btn_menu.text = "返回主菜单"
	state.pace_after_fire = true
	state.defer_impacts = true
	call_deferred("_prewarm_pixelfx")
	var want_sandbox: bool = CombatState.boot_sandbox
	var want_campaign: bool = CombatState.boot_campaign
	CombatState.boot_sandbox = false
	CombatState.boot_campaign = false
	if want_campaign:
		btn_next_wave.text = "重新开始闯关"
		state.start_campaign(0)
		state.pace_after_fire = true
		state.defer_impacts = true
		_refresh()
	elif want_sandbox:
		btn_next_wave.text = "重新开始沙盒"
		btn_dev.text = "沙盒"
		var title_n := get_node_or_null("DevPanel/DevMargin/DevVBox/DevHeader/DevTitle") as Label
		if title_n != null:
			title_n.text = "沙盒控制台"
		state.start_sandbox(0, FireResolver.ID_WRATH)
		btn_dev.custom_minimum_size = Vector2(maxf(btn_dev.custom_minimum_size.x, 120.0), SB_TOUCH_H)
		btn_dev.add_theme_font_size_override("font_size", SB_FONT)
		_fit_sandbox_panel()
		_ensure_sandbox_stats_hud()
		_rebuild_dev_tool_body()
		_refresh()
		_toggle_dev()  # 开局直接打开沙盒面板
		call_deferred("_fit_sandbox_panel")  # 首帧布局后按 TopPanel 实际高度再贴一次
	else:
		btn_next_wave.text = "重新开始 rush!"
		# 开局直接进战斗。
		state.start_rush(0, FireResolver.ID_WRATH)
		state.pace_after_fire = true
		state.defer_impacts = true
		_refresh()


func _style_overlay_panels() -> void:
	for panel in [bag_panel, hand_panel, dev_panel]:
		if panel == null:
			continue
		UiStyle.apply_panel(panel, UiStyle.PANEL, 1.0, 6)
	if reward_panel != null:
		UiStyle.apply_panel(reward_panel, UiStyle.PANEL_MODAL, 1.0, 8)
	# 袋区不要矩形框、底板或标题栏，只留皮袋画在场景底上。
	_clear_bag_area_chrome()
	# 上方面板全透明，露出静止巷景；中下为半透明平底，不再用厚描边。
	var top := get_node_or_null("Margin/RootVBox/TopPanel") as PanelContainer
	if top != null:
		UiStyle.apply_panel(top, UiStyle.PANEL_GHOST, 0.0, 0)
		var empty := StyleBoxEmpty.new()
		empty.content_margin_left = 8
		empty.content_margin_right = 8
		empty.content_margin_top = 6
		empty.content_margin_bottom = 6
		top.add_theme_stylebox_override("panel", empty)
	var mid := get_node_or_null("Margin/RootVBox/MidPanel") as PanelContainer
	if mid != null:
		UiStyle.apply_panel(mid, Color(0.06, 0.07, 0.09, 0.78), 0.6, 6)
	var bot := get_node_or_null("Margin/RootVBox/BottomPanel") as PanelContainer
	if bot != null:
		UiStyle.apply_panel(bot, Color(0.05, 0.06, 0.08, 0.82), 0.6, 6)
	var bg := get_node_or_null("Bg") as ColorRect
	if bg != null:
		bg.color = Color(0.05, 0.06, 0.08, 1.0)
	if dimmer != null:
		dimmer.color = UiStyle.DIMMER



func _clear_bag_area_chrome() -> void:
	if bag_panel == null:
		return
	bag_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	bag_panel.clip_contents = false
	var bag_scroll := get_node_or_null("Margin/RootVBox/MidPanel/MidSection/RightCol/BagPanel/BagMargin/BagVBox/BagScroll") as Control
	if bag_scroll != null:
		bag_scroll.clip_contents = false
	if bag_list != null:
		bag_list.clip_contents = false
	var bag_margin: Control = bag_panel.get_node_or_null("BagMargin") as Control
	if bag_margin != null:
		bag_margin.clip_contents = false
	var bag_vbox: Control = bag_panel.get_node_or_null("BagMargin/BagVBox") as Control
	if bag_vbox != null:
		bag_vbox.clip_contents = false
	if bag_header_label != null:
		bag_header_label.visible = false
	var header: Control = get_node_or_null("%BagHeader") as Control
	if header != null:
		header.visible = false
	if bag_list != null:
		var stats: Label = bag_list.get_node_or_null("BagStatsLabel") as Label
		if stats != null:
			stats.visible = false


func _style_corner_buttons() -> void:
	for btn in [btn_menu, btn_export_log, btn_dev, btn_pause]:
		if btn != null:
			UiStyle.apply_text_button(btn)


func _ensure_top_labels_uncropped() -> void:
	# Noto SC 字形常高出 Label 度量：只加高/加行距，绝不覆盖 font。
	# 旧逻辑用 FontVariation + ThemeDB.fallback_font（无中文）→ 顶栏/弹夹/弹药盒标题全面 hex tofu；
	# 同屏「共15·袋15」未覆盖字体所以正常。保留项目 Theme 的 NotoSansSC-UI。
	# 祖先链关闭裁切；溢出只向下长，避免 grow BOTH 把顶栏顶出视口（y 变负）
	for n: Node in [
		self,
		get_node_or_null("Margin"),
		get_node_or_null("Margin/RootVBox"),
		get_node_or_null("Margin/RootVBox/TopPanel"),
		get_node_or_null("Margin/RootVBox/TopPanel/TopSection"),
		get_node_or_null("Margin/RootVBox/TopPanel/TopSection/TopBarPad"),
		get_node_or_null("Margin/RootVBox/MidPanel"),
		get_node_or_null("Margin/RootVBox/MidPanel/MidSection"),
	]:
		if n is Control:
			var c := n as Control
			c.clip_contents = false
	var top_bar: Control = get_node_or_null("%TopBar") as Control
	if top_bar == null:
		top_bar = get_node_or_null("Margin/RootVBox/TopPanel/TopSection/TopBarPad/TopBar") as Control
	if top_bar != null:
		top_bar.clip_contents = false
	var board_title: Label = get_node_or_null("Margin/RootVBox/TopPanel/TopSection/BoardTitle") as Label
	var labels: Array[Label] = [
		phase_label, hp_label, bag_label, discard_label, gold_label, turn_label,
		bag_header_label, board_title, mag_title
	]
	for lab in labels:
		if lab == null:
			continue
		# 不要 add_theme_font_override：必须继续用 ui_theme 的 NotoSansSC-UI
		lab.add_theme_constant_override("line_spacing", 8)
		lab.clip_text = false
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var floor_h := 30.0
		if lab == mag_title:
			floor_h = 24.0
		elif lab == board_title:
			floor_h = 24.0
		elif lab == bag_header_label:
			floor_h = 30.0
		var min_h := maxf(lab.get_minimum_size().y, floor_h)
		lab.custom_minimum_size = Vector2(lab.custom_minimum_size.x, min_h)
	_clear_bag_area_chrome()


func _ensure_top_hud_reads_over_muzzle_flame() -> void:
	## Keep the large upward muzzle flame, but draw top menu / 阶段 / HP in front of it.
	for path in [
		"Margin/RootVBox/TopPanel/TopSection/TopButtons",
		"Margin/RootVBox/TopPanel/TopSection/TopBarPad",
		"Margin/RootVBox/TopPanel/TopSection/BoardTitle",
	]:
		var c := get_node_or_null(path) as CanvasItem
		if c == null:
			continue
		c.z_as_relative = false
		c.z_index = Z_TOP_HUD
	for lab in [phase_label, hp_label, bag_label, discard_label, gold_label, turn_label]:
		if lab == null:
			continue
		# Existing theme colors stay; a dark outline keeps glyphs readable over bright fire.
		if lab.get_theme_constant("outline_size") < 4:
			lab.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.92))
			lab.add_theme_constant_override("outline_size", 4)
	var title := get_node_or_null("Margin/RootVBox/TopPanel/TopSection/BoardTitle") as Label
	if title != null and title.get_theme_constant("outline_size") < 4:
		title.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.92))
		title.add_theme_constant_override("outline_size", 4)
	var ver := get_node_or_null("%VersionLabel") as Label
	if ver != null and ver.get_theme_constant("outline_size") < 4:
		ver.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.04, 0.92))
		ver.add_theme_constant_override("outline_size", 4)


func _ensure_combat_layout() -> void:
	## 竖屏三等分（RootVBox 三块 EXPAND_FILL 等比）：上=战斗区，中=转轮+弹药袋，下=操作区（手动装弹 / 射击）。
	for path in ["Margin/RootVBox/TopPanel", "Margin/RootVBox/MidPanel", "Margin/RootVBox/BottomPanel"]:
		var sec := get_node_or_null(path) as Control
		if sec != null:
			sec.size_flags_vertical = Control.SIZE_EXPAND_FILL
			# v0.4.50：中段再加高，自由旋转的大子弹仍能 30 发装进袋、不用上下滚。
			if path.ends_with("MidPanel"):
				sec.size_flags_stretch_ratio = 1.36
			elif path.ends_with("BottomPanel"):
				sec.size_flags_stretch_ratio = 0.84
			else:
				sec.size_flags_stretch_ratio = 1.0
	if board_row != null:
		board_row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		board_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var board_title: Label = get_node_or_null("Margin/RootVBox/TopPanel/TopSection/BoardTitle") as Label
	if board_title != null:
		board_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		board_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var mag_col: VBoxContainer = get_node_or_null("Margin/RootVBox/MidPanel/MidSection/MagCol") as VBoxContainer
	if mag_col != null:
		mag_col.add_theme_constant_override("separation", 6)
		# v0.4.67：转轮整列靠上，把中段左侧下方空位留给沙盒 DPS / 伤害修正。
		mag_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mag_col.alignment = BoxContainer.ALIGNMENT_BEGIN
	var right_col: VBoxContainer = get_node_or_null("Margin/RootVBox/MidPanel/MidSection/RightCol") as VBoxContainer
	if right_col != null:
		right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if bag_panel != null:
		bag_panel.custom_minimum_size = Vector2(350, 370)
		bag_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bag_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		bag_panel.size_flags_stretch_ratio = 1.90
	if hand_panel != null:
		hand_panel.custom_minimum_size = Vector2(280, 150)
		hand_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hand_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hand_panel.size_flags_stretch_ratio = 0.75
		hand_panel.visible = true
	var bag_scroll := get_node_or_null("Margin/RootVBox/MidPanel/MidSection/RightCol/BagPanel/BagMargin/BagVBox/BagScroll") as ScrollContainer
	if bag_scroll != null:
		# 袋内球全部落在可见盒里，不再靠上下滚动露出。
		bag_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		bag_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ensure_action_buttons()


func _on_combat_resized() -> void:
	_fit_combat_viewport()


func _fit_combat_viewport(forced: Vector2 = Vector2.INF) -> void:
	## 720x1280 keeps scale 1 (shop glide and the board assume that). Smaller desktop or phone windows scale that same layout to fit.
	var margin := get_node_or_null("Margin") as Control
	if margin == null:
		return
	var avail := size
	if forced != Vector2.INF:
		avail = forced
	if avail.x < 32.0 or avail.y < 32.0:
		return
	var design := Vector2(720, 1280)
	if avail.x + 1.0 >= design.x and avail.y + 1.0 >= design.y:
		_apply_design_fit(margin)
		if not _fit_settle_queued:
			_fit_settle_queued = true
			call_deferred("_settle_design_fit")
		return
	var s: float = maxf(minf(avail.x / design.x, avail.y / design.y), 0.05)
	margin.set_anchors_preset(Control.PRESET_TOP_LEFT)
	margin.anchor_left = 0.0
	margin.anchor_top = 0.0
	margin.anchor_right = 0.0
	margin.anchor_bottom = 0.0
	margin.offset_left = 0.0
	margin.offset_top = 0.0
	margin.offset_right = design.x
	margin.offset_bottom = design.y
	margin.custom_minimum_size = Vector2.ZERO
	margin.size = design
	var lay := margin.size
	if lay.x > 8.0 and lay.y > 8.0:
		s = maxf(minf(avail.x / lay.x, avail.y / lay.y), 0.05)
	margin.pivot_offset = Vector2.ZERO
	margin.scale = Vector2(s, s)
	margin.position = (avail - lay * s) * 0.5


func _apply_design_fit(margin: Control) -> void:
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.offset_left = 0.0
	margin.offset_top = 0.0
	margin.offset_right = 0.0
	margin.offset_bottom = 0.0
	margin.scale = Vector2.ONE
	margin.pivot_offset = Vector2.ZERO
	margin.custom_minimum_size = Vector2.ZERO
	margin.position = Vector2.ZERO


func _settle_design_fit() -> void:
	_fit_settle_queued = false
	if size.x + 1.0 < 720.0 or size.y + 1.0 < 1280.0:
		_fit_combat_viewport()
		return
	var margin := get_node_or_null("Margin") as Control
	if margin == null:
		return
	_apply_design_fit(margin)


func _ensure_action_buttons() -> void:
	## 倒出 / 自动装填 / 射击。
	if btn_auto_load != null:
		btn_auto_load.visible = true
		btn_auto_load.text = "自动装填"
	for btn in [btn_manual_load, btn_auto_load, btn_fire]:
		if btn == null:
			continue
		btn.add_theme_font_size_override("font_size", ACTION_BTN_FONT)
		btn.clip_text = false
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_style_square_action_button(btn)
	btn_manual_load.text = "倒出"
	btn_fire.text = "射击"
	# 射击键偏红，便于单手快速区分
	var fire_normal := btn_fire.get_theme_stylebox("normal")
	if fire_normal is StyleBoxFlat:
		var f := (fire_normal as StyleBoxFlat).duplicate() as StyleBoxFlat
		f.bg_color = Color(0.28, 0.12, 0.12, 0.92)
		f.border_color = Color(0.62, 0.40, 0.40, 0.35)
		btn_fire.add_theme_stylebox_override("normal", f)
		var fh := f.duplicate() as StyleBoxFlat
		fh.bg_color = Color(0.34, 0.16, 0.16, 0.95)
		btn_fire.add_theme_stylebox_override("hover", fh)
		btn_fire.add_theme_stylebox_override("focus", fh)
		var fp := f.duplicate() as StyleBoxFlat
		fp.bg_color = Color(0.20, 0.09, 0.09, 0.95)
		btn_fire.add_theme_stylebox_override("pressed", fp)
	_ensure_sandbox_fire_split()


func _style_square_action_button(btn: Button) -> void:
	UiStyle.apply_text_button(btn)


func _fit_modal(panel: Control, w: float, h: float) -> void:
	## 竖屏：弹窗居中，宽不超过 MODAL_MAX_W，高不超过视口 - 留边。
	if panel == null:
		return
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(720, 1280)
	var fw: float = minf(w, minf(MODAL_MAX_W, vp.x - 24.0))
	var fh: float = minf(h, vp.y - 48.0)
	panel.custom_minimum_size = Vector2(fw, 0)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -fw * 0.5
	panel.offset_right = fw * 0.5
	panel.offset_top = -fh * 0.5
	panel.offset_bottom = fh * 0.5


func _fit_modals_portrait() -> void:
	_fit_modal(reward_panel, 690.0, 920.0)
	if state != null and state.sandbox_mode:
		_fit_sandbox_panel()
	else:
		_fit_modal(dev_panel, 690.0, 1000.0)
	_fit_modal(_shop_panel, 690.0, 1000.0)
	_fit_modal(_sin_panel, 640.0, 440.0)
	_fit_modal(_pause_panel, 420.0, 280.0)


func _ensure_muzzle_hud() -> void:
	if _muzzle_slot != null:
		return
	# 固定槽：框外「枪口：」+ 每状态一颗小芯片；高度锁死不撑 MagCol
	_muzzle_slot = Control.new()
	_muzzle_slot.name = "MuzzleStatusSlot"
	_muzzle_slot.custom_minimum_size = Vector2(330, 32)
	_muzzle_slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_muzzle_slot.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_muzzle_slot.clip_contents = true
	_muzzle_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.name = "MuzzleStatusRow"
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 4)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_muzzle_label = Label.new()
	_muzzle_label.name = "MuzzleStatusTitle"
	_muzzle_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_muzzle_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_muzzle_label.add_theme_font_size_override("font_size", 12)
	_muzzle_label.add_theme_color_override("font_color", Color(0.78, 0.76, 0.72))
	_muzzle_label.text = "枪口："
	row.add_child(_muzzle_label)
	# v0.4.41：齐射加强图标跟在「枪口：」后面，不再贴在场上枪口旁边
	_volley_buff_host = HBoxContainer.new()
	_volley_buff_host.name = "VolleyBuffHost"
	_volley_buff_host.add_theme_constant_override("separation", 5)
	_volley_buff_host.alignment = BoxContainer.ALIGNMENT_CENTER
	_volley_buff_host.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volley_buff_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layer_scroll := ScrollContainer.new()
	layer_scroll.name = "FlameLayersScroll"
	layer_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layer_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layer_scroll.add_child(_volley_buff_host)
	row.add_child(layer_scroll)
	var chip_wrap := Control.new()
	chip_wrap.name = "MuzzleChipWrap"
	chip_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chip_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chip_wrap)
	_muzzle_chips = HBoxContainer.new()
	_muzzle_chips.name = "MuzzleStatusChips"
	_muzzle_chips.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_muzzle_chips.add_theme_constant_override("separation", 3)
	_muzzle_chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_wrap.add_child(_muzzle_chips)
	_muzzle_slot.add_child(row)
	# 命中层只盖旧的罪/元素芯片区，不挡住齐射加强图标的点击
	_muzzle_panel = PanelContainer.new()
	_muzzle_panel.name = "MuzzleStatusHit"
	_muzzle_panel.z_index = 5
	_muzzle_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_muzzle_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var hit_style := StyleBoxEmpty.new()
	_muzzle_panel.add_theme_stylebox_override("panel", hit_style)
	chip_wrap.add_child(_muzzle_panel)
	var mag_col: Node = mag_title.get_parent() if mag_title != null else self
	if mag_col != null:
		mag_col.add_child(_muzzle_slot)
		if mag_title != null:
			mag_col.move_child(_muzzle_slot, mag_title.get_index() + 1)
	else:
		add_child(_muzzle_slot)
	# v0.3.8 修「转轮被状态顶歪」：芯片槽固定宽 MUZZLE_SLOT_W（＝整列宽），转轮/标题/速度条在列内水平居中；
	# 转轮位置与芯片数量/宽度完全无关（芯片超出则裁剪）。
	_muzzle_slot.custom_minimum_size = Vector2(MUZZLE_SLOT_W, 32)
	_muzzle_slot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if mag_wheel != null:
		mag_wheel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if mag_title != null:
		mag_title.size_flags_horizontal = Control.SIZE_FILL
	_muzzle_panel.mouse_entered.connect(_on_muzzle_hover_enter)
	_muzzle_panel.mouse_exited.connect(_on_muzzle_hover_exit)
	_muzzle_panel.gui_input.connect(_on_muzzle_gui_input)
	_build_muzzle_tip_panel()


func _refresh_muzzle_hud() -> void:
	if _muzzle_chips == null or state == null:
		return
	for c in _muzzle_chips.get_children():
		_muzzle_chips.remove_child(c)
		c.queue_free()
	_muzzle_chip_nodes.clear()
	var entries: Array = state.muzzle_status_entries()
	var volley_n: int = state.volley_muzzle_buffs().size()
	if entries.is_empty() and volley_n <= 0:
		var empty := Label.new()
		empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
		empty.add_theme_font_size_override("font_size", 11)
		empty.add_theme_color_override("font_color", Color(0.55, 0.53, 0.5))
		empty.text = "—"
		_muzzle_chips.add_child(empty)
	elif not entries.is_empty():
		for entry in entries:
			_muzzle_chips.add_child(_make_muzzle_chip(entry))
	_muzzle_chip_sig = _muzzle_entries_signature(entries)
	if _muzzle_slot != null:
		_muzzle_slot.visible = true
	if _muzzle_tip_open:
		_refresh_muzzle_tip_body()


func _muzzle_entries_signature(entries: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for e in entries:
		parts.append("%s%d" % [str(e.get("name", "")), int(e.get("stacks", 0))])
	return ",".join(parts)


func _update_muzzle_countdowns() -> void:
	## 每帧刷新倒计时文字与进度条；状态集合变化时整行重建。
	if state == null or _muzzle_chips == null:
		return
	var entries: Array = state.muzzle_status_entries()
	if _muzzle_entries_signature(entries) != _muzzle_chip_sig or entries.size() != _muzzle_chip_nodes.size():
		_refresh_muzzle_hud()
		return
	for i in entries.size():
		var node: Dictionary = _muzzle_chip_nodes[i]
		var e: Dictionary = entries[i]
		var lab: Label = node.get("label") as Label
		if lab != null and is_instance_valid(lab):
			lab.text = CombatState.format_muzzle_countdown(e)
		var bars: Array = node.get("bars", [])
		var layers: Array = e.get("layers", [e.get("remaining", 0.0)])
		var total: float = float(e.get("total", -1.0))
		for li in bars.size():
			var bar: ColorRect = bars[li] as ColorRect
			if bar == null or not is_instance_valid(bar) or li >= layers.size():
				continue
			var ratio: float = 1.0 if total <= 0.0 else clampf(float(layers[li]) / total, 0.0, 1.0)
			bar.anchor_right = ratio
			bar.color = _muzzle_layer_color(ratio)


const MUZZLE_LAYER_ALPHA := 0.38
const MUZZLE_LAYER_ALPHA_LOW := 0.45  ## 快到期（≤25%）那层更红更实


func _muzzle_layer_color(ratio: float) -> Color:
	## v0.3.8：每层一条半透明条叠在同一位置；叠越多越实。快到期那层偏红。
	if ratio <= 0.25:
		return Color(1.0, 0.18, 0.12, MUZZLE_LAYER_ALPHA_LOW)
	return Color(1.0, 0.78, 0.3, MUZZLE_LAYER_ALPHA)


func _muzzle_bar_color(ratio: float, infinite: bool) -> Color:
	if infinite:
		return Color(0.7, 0.5, 1.0, 0.95)
	if ratio <= 0.25:
		return Color(1.0, 0.35, 0.25, 0.95)
	return Color(1.0, 0.78, 0.3, 0.95)


func _make_muzzle_chip(entry) -> PanelContainer:
	## 单个枪口状态小框：名字 + 最短层剩余秒数（×N）+ 底部收缩进度条。
	var chip := PanelContainer.new()
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.26, 0.1, 0.06, 0.95)
	style.set_border_width_all(1)
	style.border_color = Color(1.0, 0.55, 0.22, 0.95)
	style.set_corner_radius_all(4)
	style.content_margin_left = 4
	style.content_margin_right = 4
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", style)
	var e: Dictionary = entry if entry is Dictionary else {"name": str(entry), "total": -1.0}
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 0)
	var lab := Label.new()
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.text = CombatState.format_muzzle_countdown(e)
	lab.add_theme_font_size_override("font_size", 13)
	lab.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4))
	vb.add_child(lab)
	var track := Control.new()
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.custom_minimum_size = Vector2(0, 5)
	var bg := ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(0.0, 0.0, 0.0, 0.45)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	track.add_child(bg)
	# 每层一条半透明条，全部叠在同一位置（叠加 alpha 显层数，每条长度=该层剩余）
	var total: float = float(e.get("total", -1.0))
	var layers: Array = e.get("layers", [e.get("remaining", 0.0)])
	var bars: Array = []
	for li in layers.size():
		var bar := ColorRect.new()
		bar.name = "LayerBar%d" % li
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.anchor_left = 0.0
		bar.anchor_top = 0.0
		bar.anchor_bottom = 1.0
		var ratio: float = 1.0 if total <= 0.0 else clampf(float(layers[li]) / total, 0.0, 1.0)
		bar.anchor_right = ratio
		bar.color = _muzzle_layer_color(ratio)
		bars.append(bar)
	# 长的先画、短的后画在最上：快到期的红色那层不会被其它层盖住
	for bi in range(bars.size() - 1, -1, -1):
		track.add_child(bars[bi])
	vb.add_child(track)
	chip.add_child(vb)
	_muzzle_chip_nodes.append({"label": lab, "bar": bars[0] if not bars.is_empty() else null, "bars": bars})
	return chip


func _paced(sec: float, apply_volley_cadence: bool = false) -> float:
	## 全局战斗速度：秒数 / 倍率；2× → 等待减半，0.5× → 等待加倍。
	## 加速弹只加快开火节奏（apply_volley_cadence=true 的等待/停留/转轮），不改子弹飞行速度。
	var m: float = maxf(_combat_speed, 0.01)
	if apply_volley_cadence and _volley_stepping and state != null:
		m *= state.volley_speed_mult()
	return maxf(sec / m, 0.0)


func _ensure_speed_hud() -> void:
	if _speed_row != null:
		return
	_speed_row = HBoxContainer.new()
	_speed_row.name = "CombatSpeedRow"
	_speed_row.custom_minimum_size = Vector2(220, 28)
	_speed_row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_speed_row.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "速度"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
	title.custom_minimum_size = Vector2(36, 0)
	_speed_row.add_child(title)
	_speed_slider = HSlider.new()
	_speed_slider.name = "CombatSpeedSlider"
	_speed_slider.min_value = COMBAT_SPEED_MIN
	_speed_slider.max_value = COMBAT_SPEED_MAX
	_speed_slider.step = COMBAT_SPEED_STEP
	_speed_slider.value = COMBAT_SPEED_DEFAULT
	_speed_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_speed_slider.custom_minimum_size = Vector2(100, 22)
	_speed_slider.value_changed.connect(_on_combat_speed_changed)
	_speed_row.add_child(_speed_slider)
	_speed_value_label = Label.new()
	_speed_value_label.name = "CombatSpeedValue"
	_speed_value_label.custom_minimum_size = Vector2(44, 0)
	_speed_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_speed_value_label.add_theme_font_size_override("font_size", 14)
	_speed_value_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	_speed_value_label.text = "1.0×"
	_speed_row.add_child(_speed_value_label)
	var mag_col: Node = mag_title.get_parent() if mag_title != null else self
	if mag_col != null:
		mag_col.add_child(_speed_row)
		# 放在 MagWheel 下方，玩家摸得到；固定高度不顶开其它列
		var wheel: Node = mag_col.get_node_or_null("MagWheel")
		if wheel != null:
			mag_col.move_child(_speed_row, wheel.get_index() + 1)
	else:
		add_child(_speed_row)


func _on_combat_speed_changed(v: float) -> void:
	_combat_speed = clampf(v, COMBAT_SPEED_MIN, COMBAT_SPEED_MAX)
	if _speed_value_label != null:
		_speed_value_label.text = "%s×" % String.num(_combat_speed, 2)


func _ensure_long_press_timer() -> void:
	if _long_press_timer != null:
		return
	_long_press_timer = Timer.new()
	_long_press_timer.name = "AmmoLongPressTimer"
	_long_press_timer.one_shot = true
	_long_press_timer.wait_time = LONG_PRESS_SEC
	_long_press_timer.timeout.connect(_on_long_press_timeout)
	add_child(_long_press_timer)


func _on_dimmer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		# 奖励 / 商店必须主动操作，点遮罩不关闭
		if _reward_open or _shop_open or _sin_pick_open or _player_paused:
			return
		if _detail_open and not _detail_from_hover:
			_hide_ammo_detail()
			return
		if _dev_open:
			_toggle_dev()


func _unit_rest_position() -> Vector2:
	## 单位底边贴在格内地面线段顶边。
	return Vector2((CELL_W - UNIT_W) * 0.5, float(CELL_H) - UNIT_H - GROUND_LINE_H)


func _build_board_cells() -> void:
	## 视觉：每格底一条地面线段拼成整线 + 线上站立的单位块；格位逻辑仍按 cell 索引。
	## 不用 VBox 兄弟节点画线（容器布局会抢 position → 线闪/消失）。
	for c in board_row.get_children():
		c.queue_free()
	_remove_legacy_ground_line()
	# 格间距 0，地面线段首尾相接成连续线
	board_row.add_theme_constant_override("separation", 0)
	for i in CombatConstants.BOARD_SIZE:
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(CELL_W, CELL_H)
		slot.name = "Cell%d" % i
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ground := ColorRect.new()
		ground.name = "GroundSeg"
		ground.color = Color(0.22, 0.23, 0.25, 0.0)
		ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ground.position = Vector2(0.0, float(CELL_H) - GROUND_LINE_H)
		ground.size = Vector2(CELL_W, GROUND_LINE_H)
		slot.add_child(ground)
		# 格位透明占位；单位本体是 UnitBody（用 position 贴地，抖动也改 position）
		var unit := Panel.new()
		unit.name = "UnitBody"
		unit.visible = false
		unit.mouse_filter = Control.MOUSE_FILTER_IGNORE
		unit.custom_minimum_size = Vector2(UNIT_W, UNIT_H)
		unit.size = Vector2(UNIT_W, UNIT_H)
		unit.position = _unit_rest_position()
		var vbox := VBoxContainer.new()
		vbox.name = "VBox"
		vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		vbox.add_theme_constant_override("separation", 2)
		var info := Label.new()
		info.name = "Info"
		info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		info.size_flags_vertical = Control.SIZE_EXPAND_FILL
		info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		vbox.add_child(info)
		var hp_bar := ProgressBar.new()
		hp_bar.name = "HpBar"
		hp_bar.custom_minimum_size = Vector2(0, 8)
		hp_bar.show_percentage = false
		hp_bar.max_value = 100
		hp_bar.value = 0
		hp_bar.visible = false
		vbox.add_child(hp_bar)
		unit.add_child(vbox)
		slot.add_child(unit)
		board_row.add_child(slot)


func _remove_legacy_ground_line() -> void:
	## 清掉 v0.2.34 挂在 TopSection(VBox) 上的 GroundLine，避免与容器布局打架。
	if board_row == null or board_row.get_parent() == null:
		return
	var parent: Node = board_row.get_parent()
	var line: Node = parent.get_node_or_null("GroundLine")
	if line != null:
		line.queue_free()
	if board_row.resized.is_connected(_layout_ground_line):
		board_row.resized.disconnect(_layout_ground_line)


func _ensure_ground_line() -> void:
	## 兼容旧调用：地面已改每格 GroundSeg，只需清遗留兄弟线。
	_remove_legacy_ground_line()


func _layout_ground_line() -> void:
	## 兼容旧调用：每格 GroundSeg 固定在槽底，无需按 BoardRow rect 重算。
	pass


func _build_wheel_chambers() -> void:
	_chamber_panels.clear()
	mag_wheel.custom_minimum_size = Vector2(WHEEL_SIZE, WHEEL_SIZE)
	for c in mag_wheel.get_children():
		if c != fire_marker:
			c.queue_free()
	# 可旋转大盘：带着六个小圆仓一起转；击发标是 MagWheel 子节点且不在盘上，屏幕固定。
	_disk = Control.new()
	_disk.name = "Disk"
	_disk.position = Vector2.ZERO
	_disk.size = Vector2(WHEEL_SIZE, WHEEL_SIZE)
	_disk.custom_minimum_size = Vector2(WHEEL_SIZE, WHEEL_SIZE)
	_disk.pivot_offset = Vector2(WHEEL_SIZE, WHEEL_SIZE) * 0.5
	_disk.mouse_filter = Control.MOUSE_FILTER_PASS
	mag_wheel.add_child(_disk)
	mag_wheel.move_child(_disk, 0)

	_disk_bg = Panel.new()
	_disk_bg.name = "DiskBg"
	_disk_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_pad := (WHEEL_SIZE - DISK_BG_SIZE) * 0.5
	_disk_bg.position = Vector2(bg_pad, bg_pad)
	_disk_bg.size = Vector2(DISK_BG_SIZE, DISK_BG_SIZE)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0.16, 0.17, 0.22, 1.0)
	bg_style.set_border_width_all(4)
	bg_style.border_color = Color(0.45, 0.48, 0.55)
	bg_style.set_corner_radius_all(999)
	_disk_bg.add_theme_stylebox_override("panel", bg_style)
	_disk.add_child(_disk_bg)

	var hub := Panel.new()
	hub.name = "Hub"
	hub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hub_sz := 30.0
	hub.position = Vector2(WHEEL_SIZE, WHEEL_SIZE) * 0.5 - Vector2(hub_sz, hub_sz) * 0.5
	hub.size = Vector2(hub_sz, hub_sz)
	var hub_style := StyleBoxFlat.new()
	hub_style.bg_color = Color(0.28, 0.3, 0.36)
	hub_style.set_border_width_all(2)
	hub_style.border_color = Color(0.55, 0.58, 0.65)
	hub_style.set_corner_radius_all(999)
	hub.add_theme_stylebox_override("panel", hub_style)
	_disk.add_child(hub)

	# v0.4.47: inner groove + center pin, same art as the loading-page cylinder.
	var groove := Panel.new()
	groove.name = "Groove"
	groove.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var groove_sz := 192.0
	var groove_pad := (WHEEL_SIZE - groove_sz) * 0.5
	groove.position = Vector2(groove_pad, groove_pad)
	groove.size = Vector2(groove_sz, groove_sz)
	var groove_style := StyleBoxFlat.new()
	groove_style.bg_color = Color(0, 0, 0, 0)
	groove_style.set_border_width_all(2)
	groove_style.border_color = Color(0.227, 0.239, 0.282)
	groove_style.set_corner_radius_all(999)
	groove.add_theme_stylebox_override("panel", groove_style)
	_disk.add_child(groove)

	var pin := Panel.new()
	pin.name = "HubPin"
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pin_sz := 8.0
	pin.position = Vector2(WHEEL_SIZE, WHEEL_SIZE) * 0.5 - Vector2(pin_sz, pin_sz) * 0.5
	pin.size = Vector2(pin_sz, pin_sz)
	var pin_style := StyleBoxFlat.new()
	pin_style.bg_color = Color(0.165, 0.173, 0.196)
	pin_style.set_border_width_all(1)
	pin_style.border_color = Color(0.604, 0.627, 0.667)
	pin_style.set_corner_radius_all(999)
	pin.add_theme_stylebox_override("panel", pin_style)
	pin.z_index = 1
	_disk.add_child(pin)

	var center := Vector2(WHEEL_SIZE, WHEEL_SIZE) * 0.5
	var n := float(CombatConstants.MAGAZINE_SIZE)
	for i in CombatConstants.MAGAZINE_SIZE:
		var panel := Panel.new()
		panel.name = "Chamber%d" % i
		panel.custom_minimum_size = Vector2(CHAMBER_SIZE, CHAMBER_SIZE)
		panel.size = Vector2(CHAMBER_SIZE, CHAMBER_SIZE)
		# feat/gameplay-redo：可拖拽调序 / 接收手中弹
		panel.mouse_filter = Control.MOUSE_FILTER_STOP
		panel.gui_input.connect(_on_chamber_gui_input.bind(i))
		var angle: float = -PI / 2.0 + float(i) * TAU / n
		var pos := center + Vector2(cos(angle), sin(angle)) * WHEEL_RADIUS
		panel.position = pos - Vector2(CHAMBER_SIZE, CHAMBER_SIZE) * 0.5
		panel.pivot_offset = Vector2(CHAMBER_SIZE, CHAMBER_SIZE) * 0.5
		var well := Panel.new()
		well.name = "Well"
		well.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var well_sz := 40.0
		var well_pad := (CHAMBER_SIZE - well_sz) * 0.5
		well.position = Vector2(well_pad, well_pad)
		well.size = Vector2(well_sz, well_sz)
		var well_style := StyleBoxFlat.new()
		well_style.bg_color = Color(0.078, 0.078, 0.094)
		well_style.set_corner_radius_all(999)
		well.add_theme_stylebox_override("panel", well_style)
		panel.add_child(well)
		var label := Label.new()
		label.name = "Info"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 13)
		panel.add_child(label)
		_disk.add_child(panel)
		_chamber_panels.append(panel)

	# —— 屏幕固定层（parent=MagWheel，不随 _disk 转）——
	# 击发指示圈：正上方，永远不动（v0.4.47 浅白 + 轻微闪光）
	if _fire_ring_shimmer != null and _fire_ring_shimmer.is_valid():
		_fire_ring_shimmer.kill()
	_fire_ring_shimmer = null
	if _fire_ring != null and is_instance_valid(_fire_ring):
		_fire_ring.queue_free()
	if _fire_ring_glow != null and is_instance_valid(_fire_ring_glow):
		_fire_ring_glow.queue_free()
	var ring_sz := CHAMBER_SIZE + 10.0
	var fire_center := Vector2(WHEEL_SIZE, WHEEL_SIZE) * 0.5 + Vector2(0, -WHEEL_RADIUS)
	var top_pos := fire_center - Vector2(ring_sz, ring_sz) * 0.5
	var glow_sz := ring_sz + 16.0
	_fire_ring_glow = Panel.new()
	_fire_ring_glow.name = "FireRingGlow"
	_fire_ring_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fire_ring_glow.position = fire_center - Vector2(glow_sz, glow_sz) * 0.5
	_fire_ring_glow.size = Vector2(glow_sz, glow_sz)
	_fire_ring_glow.pivot_offset = Vector2(glow_sz, glow_sz) * 0.5
	var glow_style := StyleBoxFlat.new()
	glow_style.bg_color = Color(0, 0, 0, 0)
	glow_style.set_border_width_all(8)
	glow_style.border_color = FIRE_RING_GLOW_COLOR
	glow_style.set_corner_radius_all(999)
	_fire_ring_glow.add_theme_stylebox_override("panel", glow_style)
	_fire_ring_glow.z_index = 3
	mag_wheel.add_child(_fire_ring_glow)
	_fire_ring = Panel.new()
	_fire_ring.name = "FireRing"
	_fire_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fire_ring.position = top_pos
	_fire_ring.size = Vector2(ring_sz, ring_sz)
	var ring_style := StyleBoxFlat.new()
	ring_style.bg_color = Color(0, 0, 0, 0)
	ring_style.set_border_width_all(4)
	ring_style.border_color = FIRE_RING_COLOR
	ring_style.set_corner_radius_all(999)
	_fire_ring.add_theme_stylebox_override("panel", ring_style)
	_fire_ring.z_index = 4
	mag_wheel.add_child(_fire_ring)
	_start_fire_ring_shimmer()

	# 只留指示圈；去掉「▼ 击发」红字
	if fire_marker != null:
		fire_marker.visible = false
		fire_marker.text = ""
		fire_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# 左上装弹口标（固定）
	if _load_marker != null and is_instance_valid(_load_marker):
		_load_marker.queue_free()
	_load_marker = Label.new()
	_load_marker.name = "LoadMarker"
	_load_marker.text = "装→"
	_load_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_load_marker.add_theme_color_override("font_color", Color(0.45, 0.95, 0.75))
	_load_marker.add_theme_font_size_override("font_size", 18)
	# 左上仓位中心：angle = -PI/2 - PI/3 = -5PI/6
	var load_angle := -PI / 2.0 - PI / 3.0
	var load_center := Vector2(WHEEL_SIZE, WHEEL_SIZE) * 0.5 + Vector2(cos(load_angle), sin(load_angle)) * (WHEEL_RADIUS + 36.0)
	_load_marker.position = load_center - Vector2(28, 12)
	_load_marker.size = Vector2(56, 24)
	_load_marker.z_index = 5
	_load_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mag_wheel.add_child(_load_marker)

	_wheel_visual_steps = 0.0
	_apply_disk_rotation(0.0)


func _start_fire_ring_shimmer() -> void:
	if _fire_ring_shimmer != null and _fire_ring_shimmer.is_valid():
		_fire_ring_shimmer.kill()
	_fire_ring_shimmer = null
	if _fire_ring_glow == null or not is_instance_valid(_fire_ring_glow):
		return
	if not is_inside_tree():
		return
	_fire_ring_glow.modulate = Color(1, 1, 1, 0.40)
	_fire_ring_glow.scale = Vector2.ONE
	# Gentle in-out pulse (alpha + tiny scale). Sequential steps loop cleanly.
	_fire_ring_shimmer = create_tween()
	_fire_ring_shimmer.set_loops()
	_fire_ring_shimmer.set_trans(Tween.TRANS_SINE)
	_fire_ring_shimmer.set_ease(Tween.EASE_IN_OUT)
	_fire_ring_shimmer.tween_property(_fire_ring_glow, "modulate:a", 0.88, 1.15)
	_fire_ring_shimmer.parallel().tween_property(_fire_ring_glow, "scale", Vector2(1.04, 1.04), 1.15)
	_fire_ring_shimmer.tween_property(_fire_ring_glow, "modulate:a", 0.32, 1.15)
	_fire_ring_shimmer.parallel().tween_property(_fire_ring_glow, "scale", Vector2.ONE, 1.15)


func _apply_disk_rotation(steps: float) -> void:
	_wheel_visual_steps = steps
	if _disk == null:
		return
	_disk.rotation = -steps * TAU / float(CombatConstants.MAGAZINE_SIZE)
	# 文字保持正向，避免整盘转时难读
	for panel in _chamber_panels:
		var info: Label = panel.get_node("Info")
		info.rotation = -_disk.rotation
		info.pivot_offset = panel.size * 0.5


## 顺时针转到目标仓位步数（可跨圈，to 可 > 6）。
func _animate_disk_to(target_steps: float, duration: float) -> void:
	var from_s: float = _wheel_visual_steps
	var to_s: float = target_steps
	# 装填/射击默认顺时针：目标不小于当前（可 +6k）
	while to_s + 0.001 < from_s:
		to_s += float(CombatConstants.MAGAZINE_SIZE)
	if absf(to_s - from_s) < 0.001:
		_apply_disk_rotation(fposmod(to_s, float(CombatConstants.MAGAZINE_SIZE)))
		return
	_wheel_animating = true
	if _disk_tween != null and _disk_tween.is_valid():
		_disk_tween.kill()
	var tw := create_tween()
	_disk_tween = tw
	tw.tween_method(_apply_disk_rotation, from_s, to_s, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	# v0.4.26：不 await tw.finished——被 kill 的 Tween 永远不发 finished，旧写法会让整条 await 链卡死（装弹软锁根因）。
	while tw.is_valid() and tw.is_running():
		await get_tree().process_frame
	_apply_disk_rotation(fposmod(to_s, float(CombatConstants.MAGAZINE_SIZE)))
	_wheel_animating = false


func _ammo_colors(ammo_id: int) -> Dictionary:
	return AmmoColors.colors_for(ammo_id)


func _ensure_enemy_auto_timer() -> void:
	## rush!：敌人每帧连续向左滑行（与玩家射击脱钩）；不再用计时器一格一跳。名字沿用旧调用点。
	set_process(true)


func _enemy_auto_allowed() -> bool:
	if state == null or not state.auto_enemy_advance:
		return false
	if state.phase == CombatState.Phase.WON or state.phase == CombatState.Phase.LOST:
		return false
	if _sin_pick_open or _reward_open or _reward_delaying or _wave_bannering:
		# 「第N波」大字期间玩家按钮锁住，敌人也不走（v0.3.3 修）
		return false
	if state.reward_pending:
		return false
	# 商店打开时暂停
	var shop: CanvasItem = get_node_or_null("%RushShopPanel") as CanvasItem
	if shop != null and shop.visible:
		return false
	return true


func _enemy_glide_cells_per_sec() -> float:
	## 连续滑行速度（格/秒）：1 / ENEMY_AUTO_STEP_SEC，受战斗速度倍率影响。
	return maxf(_combat_speed, 0.01) / maxf(CombatConstants.ENEMY_AUTO_STEP_SEC, 0.01)


func _exit_tree() -> void:
	if _fire_ring_shimmer != null and _fire_ring_shimmer.is_valid():
		_fire_ring_shimmer.kill()
	_fire_ring_shimmer = null
	if _shop_open and is_inside_tree() and get_tree().paused:
		get_tree().paused = false
	if state != null:
		state.shop_hold = false


func _process(delta: float) -> void:
	_tick_bullet_hold(delta)
	_tick_screen_punch(delta)
	if state == null:
		return
	_apply_campaign_presentation()
	_tick_campaign_ground_stains(delta)
	_sync_campaign_backdrop()
	if _campaign_backdrop != null and is_instance_valid(_campaign_backdrop):
		_campaign_backdrop.advance(delta, _campaign_debris_drift)
	_sync_shop_house()
	_sync_alley_prop()
	if state.alley_hold or (state.alley_seq == CombatState.ALLEY_HOLD):
		_tick_alley_anim(delta)
		_refresh_alley_panel()
		# 巷内翻出经验升级时必须弹出三选一；不要因为提前 return 漏掉而卡死。
		if (state.reward_pending or state.campaign_offer_pending) and not _reward_open and not _reward_delaying:
			_start_reward_show_delay()
		return
	if _shop_open or state.shop_hold:
		return
	# 射速帽不绑在「敌人自动走」上。商店/升级/选罪已经在上面或 _enemy_auto_allowed 里停掉。
	if not _enemy_auto_allowed():
		if not _sin_pick_open and not _reward_open and not _reward_delaying and not state.reward_pending:
			if state.phase != CombatState.Phase.WON and state.phase != CombatState.Phase.LOST:
				state.tick_player_fire_gate(delta * maxf(_combat_speed, 0.01))
		_update_player_status_rings()
		return
	# 战斗秒（含枪口层衰减）：与怪滑行同一套暂停条件；按战斗速度缩放逻辑秒。
	# tick_combat_time 内已调 tick_muzzle_durations，勿再另调以免双倍衰减。
	var logic_dt: float = delta * maxf(_combat_speed, 0.01)
	if state.tick_combat_time(logic_dt):
		_consume_expired_temp_events()
		_refresh()
	_tick_enemy_bleed_visuals(logic_dt)
	if state.shop_touch_pending and not _shop_open and not _reward_open and not _sin_pick_open:
		if state.campaign_offer_pending:
			pass
		elif state.shop_house_seq == CombatState.SHOP_HOUSE_APPROACH:
			pass  # 还没走进门口，不开店
		elif state._shop_field_safe_to_open():
			_open_rush_shop()
			return
	var alive_before: bool = not state.alive_enemies().is_empty()
	var steps: int = state.advance_enemy_glide(delta * _enemy_glide_cells_per_sec())
	if steps > 0 and alive_before:
		_refresh()
	else:
		_update_enemy_glide_visuals()
	if has_hp_hold() and _in_flight_shots <= 0 and not is_shooting():
		release_all_hp_holds()  # 保险：没有子弹在飞就不该再留着旧血量
	_update_muzzle_countdowns()
	_update_temp_sin_timers()
	_update_sandbox_stats_hud()
	_position_map_shop()
	_update_enemy_status_rings()
	_update_burn_vfx()
	_update_player_status_rings()


func _enemy_glide_px(cell: int) -> float:
	## 该格敌人本格内已左滑像素（负数向左）；玩家/空格/不动的怪为 0。
	if state == null or cell == CombatConstants.PLAYER_CELL:
		return 0.0
	var corpse: EnemyInstance = null
	for e in state.enemies:
		if e == null or int(e.cell) != cell:
			continue
		if e.is_alive():
			return -state.enemy_glide_fraction(e) * float(CELL_W)
		corpse = e
	if corpse != null:
		return -state.enemy_glide_fraction(corpse) * float(CELL_W)
	return 0.0


func _unit_rest_position_for_cell(cell: int) -> Vector2:
	return _unit_rest_position() + Vector2(_enemy_glide_px(cell), 0.0)


func _body_cell_index(body: Control) -> int:
	if body == null or board_row == null:
		return -1
	var slot: Node = body.get_parent()
	if slot == null or slot.get_parent() != board_row:
		return -1
	return slot.get_index()


func _update_enemy_glide_visuals() -> void:
	## 每帧只改单位块 x（抖动中的格由抖动 tween 自己叠加滑行位）。
	if board_row == null:
		return
	for i in mini(CombatConstants.BOARD_SIZE, board_row.get_child_count()):
		if _cell_shake_tweens.has(i):
			continue
		var slot: Control = board_row.get_child(i) as Control
		var unit: Control = slot.get_node_or_null("UnitBody") as Control
		if unit == null or not unit.visible:
			continue
		unit.position = _unit_rest_position_for_cell(i)
	_update_enemy_animal_motion()



func _input(event: InputEvent) -> void:
	if _bullet_hold_input(event):
		get_viewport().set_input_as_handled()
		return
	if _drag_active and _bullet_drag_pointer != -2:
		if _bullet_event_pointer(event) != _bullet_drag_pointer:
			return
		if event is InputEventScreenTouch and event.canceled:
			_abort_bullet_drag()
			get_viewport().set_input_as_handled()
			return
	## 拖拽在控件外松开时也要落下。
	if not _drag_active:
		return
	if _pointer_up(event):
		_drag_end(_pointer_global(event, self))
		get_viewport().set_input_as_handled()
	elif _pointer_move(event):
		_drag_move(_pointer_global(event, self))


func _busy() -> bool:
	return _firing or _rolling or _loading or _wheel_animating or _sin_pick_open or _wave_bannering or _reward_delaying or _dump_pouring


func is_shooting() -> bool:
	## v0.4.26：开火中（预转 + 整轮连射 + 转轮补间）。这段时间禁止装弹。
	if _volley_ui_running:
		return true
	return state != null and state.is_volley_pending()


func is_magazine_interaction_locked() -> bool:
	## 沙盒手动连射尚未收束时也锁定倒出/装弹，避免弹夹快照与计划脱节。
	if is_shooting():
		return true
	return state != null and state.is_sandbox_sequence_active()


func _on_manual_load() -> void:
	## feat/gameplay-redo：按钮改为「倒出」——袋→手（最多 6）；手非空则保留并补到6发。
	if is_magazine_interaction_locked():
		return
	_snap_fire_disk()
	if _busy():
		return
	if not state.can_dump_to_hand():
		_refresh()
		return
	# 倒出是新的一手：其余路径（拖走一发、仓弹回到手）不得整手重撒。
	if _should_play_dump_pour():
		await _play_dump_pour()
		return
	_hand_scatter_dirty = true
	_hand_from_pour = false
	state.dump_to_hand()
	_refresh()


func _on_auto_load() -> void:
	## 按开始/中间/结束标签把手指空仓装上。
	if is_magazine_interaction_locked():
		return
	_snap_fire_disk()
	if _busy():
		return
	if not state.can_auto_load_from_hand():
		_refresh()
		return
	state.auto_load_from_hand()
	_refresh()


func _run_manual_load_one() -> void:
	## 与装弹相同路径，但只装 1 发后停（会话可继续手装）。
	_loading = true
	if not state.is_busy_loading():
		if not state.begin_load():
			_loading = false
			_refresh()
			return
		_apply_disk_rotation(float(state.magazine.start_index))
		_refresh_mag_contents()
		_refresh_hud_only()
	elif state.align_load_port_if_occupied():
		# 会话中上弹口对着有弹仓：可见地转到最近空仓再装（绝不覆盖已有弹）
		var tgt: float = float(state.magazine.start_index)
		while tgt + 0.001 < _wheel_visual_steps:
			tgt += float(CombatConstants.MAGAZINE_SIZE)
		_wheel_animating = true
		await _animate_disk_to(tgt, _paced(STEP_ROT_DURATION) * maxf(1.0, tgt - _wheel_visual_steps))
	var before_steps: float = _wheel_visual_steps
	var result: Dictionary = state.load_next_chamber()
	if not bool(result.get("ok", false)):
		_loading = false
		_refresh()
		return
	_refresh_mag_contents()
	_refresh_hud_only()
	if LOAD_INSERT_PAUSE > 0.0:
		await _pwait(_paced(LOAD_INSERT_PAUSE))
	var done: bool = bool(result.get("done", false))
	if not done:
		var rotate_to: float = float(result.get("rotate_to", state.magazine.start_index))
		var target: float = rotate_to
		while target + 0.001 < before_steps:
			target += float(CombatConstants.MAGAZINE_SIZE)
		if absf(target - before_steps) < 0.001:
			target = before_steps + 1.0
		_wheel_animating = true
		state.apply_load_rotate()
		await _animate_disk_to(target, _paced(STEP_ROT_DURATION) * maxf(1.0, target - before_steps))
		_refresh_mag_contents()
	else:
		# 装满结束：v0.4.24 起不随机转（needs_spin 恒 false）
		if bool(result.get("needs_spin", false)) and state.can_start_roll():
			await _run_shared_cylinder_spin()
		else:
			_apply_disk_rotation(float(state.magazine.start_index))
	_loading = false
	_refresh()


func _animate_gold_extra_load() -> void:
	## 额外轮：只补 1 发（不倾倒匣内弹、不拉满匣），节奏同手装一发；满匣则跳过。
	_loading = true
	_apply_disk_rotation(float(state.magazine.start_index))
	_refresh_mag_contents()
	_refresh_hud_only()
	if not state.is_busy_loading():
		# 匣已满：begin_gold_extra_load 已直接进 AWAIT_ACTION
		_loading = false
		_apply_disk_rotation(float(state.magazine.start_index))
		_refresh_hud_only()
		return
	var before_steps: float = _wheel_visual_steps
	var result: Dictionary = state.load_next_chamber()
	if not bool(result.get("ok", false)):
		state.commit_load_session_if_active()
		_loading = false
		_refresh()
		return
	_refresh_mag_contents()
	_refresh_hud_only()
	if LOAD_INSERT_PAUSE > 0.0:
		await _pwait(_paced(LOAD_INSERT_PAUSE))
	var done: bool = bool(result.get("done", false))
	if not done:
		var rotate_to: float = float(result.get("rotate_to", state.magazine.start_index))
		var target: float = rotate_to
		while target + 0.001 < before_steps:
			target += float(CombatConstants.MAGAZINE_SIZE)
		if absf(target - before_steps) < 0.001:
			target = before_steps + 1.0
		_wheel_animating = true
		state.apply_load_rotate()
		await _animate_disk_to(target, _paced(STEP_ROT_DURATION) * maxf(1.0, target - before_steps))
		_refresh_mag_contents()
		# 额外轮只补一发：提交会话，保留已装弹
		state.commit_load_session_if_active()
	else:
		_apply_disk_rotation(float(state.magazine.start_index))
	_loading = false
	_refresh_mag_contents()
	_refresh_hud_only()


func _fire_blocked() -> bool:
	## v0.3.5：射击只被弹窗/波次大字/ROLL/手装动画挡；不被上一发射击动画挡（无冷却）。
	return _rolling or _loading or _sin_pick_open or _wave_bannering or _reward_delaying


func _on_fire() -> void:
	if _fire_blocked():
		return
	## 连射进行中再按开火：忽略。
	if _volley_ui_running:
		return
	if state != null and state.is_volley_pending():
		return
	if state != null and state.player_fire_gate_remaining > 0.0:
		return
	if state == null or not state.can_fire():
		return
	# Trigger: 射击 ends the loading selection. Leftover Hand returns to the bag, then loaded chambers fire.
	# Not after each drag — the player still needs to load several rounds.
	state.commit_unused_hand_for_fire()
	_volley_ui_running = true
	_run_fire_press()


func _run_fire_press() -> void:
	while state != null and (state.volley_waits_for_actual_damage() or state._volley_reset_after_impacts) and state.pending_impact_count() > 0:
		await get_tree().process_frame
	if state == null:
		return
	## v0.4.26：盘面先对齐逻辑锤位 → 逻辑随机转 + 第一发当帧结算（被打仓画面上保留）→ 播预转动画
	## → 红圈下出膛 → 打一发转一格。全程 is_shooting()：装弹键灰掉、_refresh 不按逻辑硬对齐盘面。
	## v0.4.34：若锤位起连续小石头≥2，先播逐步合成石头，再结算开火（仍保留预转+枪花）。
	_display_hold.clear()
	_snap_disk_to_logic()
	_refresh()
	var spin_steps := 0
	if (
		state != null
		and state.magazine != null
		and state.magazine.loaded_count() > 1
		and state.can_fire()
	):
		spin_steps = state.spin_cylinder_for_volley()
	var merge_run: int = 0
	if state != null and state.can_fire():
		merge_run = state.peek_pebble_merge_run()
	if merge_run >= 2:
		# 先让玩家看清转后锤位，再逐步合并，最后才逻辑开火
		if spin_steps > 0:
			await _play_roll_spin_visual(spin_steps)
		await _play_pebble_merge_sequence(merge_run)
		var pack_m: Dictionary = _resolve_fire_logic()
		for rec in pack_m.get("shots", []):
			if is_chamber_shot(rec):
				_display_hold[int(rec["slot"])] = int(rec.get("ammo_id", -1))
		_refresh_mag_contents()
		await _present_resolved_fire_async(pack_m)
		if state != null and state.is_volley_pending():
			await _run_volley_autofire(pack_m.get("shots", []).is_empty())
	else:
		# 第一发逻辑仍在按下当帧结算（升级三选一时机不变）；画面上先留住被打掉的仓，
		# 预转动画从「转前锤位」转到「转后锤位」，红圈下正是第一发，然后才出膛。
		var pack: Dictionary = _resolve_fire_logic()
		for rec in pack.get("shots", []):
			if is_chamber_shot(rec):
				_display_hold[int(rec["slot"])] = int(rec.get("ammo_id", -1))
		_refresh_mag_contents()
		if spin_steps > 0:
			await _play_roll_spin_visual(spin_steps)
		await _present_resolved_fire_async(pack)
		if state != null and state.is_volley_pending():
			# 第一拍就是空仓（逻辑没出弹）：立刻空响这一拍，不先等间隔
			await _run_volley_autofire(pack.get("shots", []).is_empty())
	_display_hold.clear()
	_volley_ui_running = false
	_snap_disk_to_logic()
	_refresh()


func _snap_disk_to_logic() -> void:
	## 盘面硬对齐到逻辑锤位（同余里取离当前最近的，避免整圈跳）。空匣不动。
	if state == null or state.magazine == null or state.magazine.is_empty():
		return
	var n := float(CombatConstants.MAGAZINE_SIZE)
	var want := float(state.magazine.start_index)
	var cur: float = _wheel_visual_steps
	var d: float = fposmod(want - cur, n)
	if d > n * 0.5:
		d -= n
	if absf(d) > 0.001:
		_apply_disk_rotation(cur + d)


func _snap_fire_disk() -> void:
	## 连点：上一发的转盘补间直接跳到终点，再开始下一发（可打断、不排队）。
	if _fire_disk_tweening and _disk_tween != null and _disk_tween.is_valid():
		_disk_tween.kill()
	if _fire_disk_tweening:
		_fire_disk_tweening = false
		_wheel_animating = false
		_apply_disk_rotation(fposmod(_fire_disk_target, float(CombatConstants.MAGAZINE_SIZE)))


func _resolve_fire_logic() -> Dictionary:
	## 本帧结算第一发（连射的其余发仍挂着）。画面由 _present_resolved_fire 再播。
	if state == null or not state.can_fire():
		_refresh()
		return {}
	if state.player_fire_gate_remaining > 0.0:
		return {}
	_snap_fire_disk()
	_pending_hit_vfx.clear()
	_defer_hit_vfx = true
	_ghost_gather_from = _capture_bag_ghost_globals()
	var hp_before: Dictionary = _snapshot_enemy_hp()
	var shots: Array = state.fire_tap(false)
	_hold_hp_changes(hp_before)
	_defer_hit_vfx = false
	var hit_events: Array = _pending_hit_vfx.duplicate()
	_pending_hit_vfx.clear()
	var start_before := 0
	if not shots.is_empty():
		start_before = int(shots[0].get("start_before", 0))
	elif state.magazine != null:
		start_before = state.magazine.start_index
	return {
		"shots": shots,
		"events": hit_events,
		"visual_before": _wheel_visual_steps,
		"start_before": start_before,
	}


func _present_resolved_fire(pack: Dictionary) -> void:
	## 兼容旧调用：不等待转盘/闪光节奏。
	_present_resolved_fire_async(pack)


func _present_resolved_fire_async(pack: Dictionary) -> void:
	if pack.is_empty():
		return
	var shots: Array = pack.get("shots", [])
	var hit_events: Array = pack.get("events", [])
	if shots.is_empty():
		for ev in hit_events:
			_spawn_hit_event(ev)
		_refresh()
		return
	await _present_tap_shots(
		shots, hit_events,
		float(pack.get("visual_before", _wheel_visual_steps)),
		int(pack.get("start_before", 0))
	)


func _run_fire_tap() -> void:
	## 兼容旧调用：立刻结算并播出。
	_present_resolved_fire(_resolve_fire_logic())


func _present_tap_shots(shots: Array, hit_events: Array, visual_before: float, start_before: int) -> void:
	## v0.4.26：每一发实弹：盘面对准它的仓（红圈下）→ 该仓保留原弹并黄闪 → 出膛（审计）→ 清仓 → 转到下一锤位。
	## 逻辑已先结算；画面以 rec 的 start_before/slot/start_after 为准，不读逻辑当前锤位。
	if shots.is_empty():
		for ev in hit_events:
			_spawn_hit_event(ev)
		_refresh()
		return
	# 同步阶段（无 await）先把所有本批实弹仓「留住」，避免逻辑清仓后同帧画成空
	for rec in shots:
		if is_chamber_shot(rec):
			_display_hold[int(rec["slot"])] = int(rec.get("ammo_id", -1))
	_refresh_mag_contents()
	# 按实弹分组：每组 = 一发实弹 + 跟在它后面的虚拟/回声
	var groups: Array = []
	var cur: Array = []
	for rec in shots:
		if is_chamber_shot(rec) and not cur.is_empty():
			groups.append(cur)
			cur = []
		cur.append(rec)
	if not cur.is_empty():
		groups.append(cur)
	var first := true
	for g in groups:
		await _present_shot_group(g, hit_events if first else [])
		first = false
	_refresh_hud_only()


func _present_shot_group(group: Array, hit_events: Array) -> void:
	var lead: Dictionary = {}
	for rec in group:
		if is_chamber_shot(rec):
			lead = rec
			break
	var volley_like: bool = state != null and (state.is_volley_pending() or _volley_stepping or _volley_ui_running)
	var n := CombatConstants.MAGAZINE_SIZE
	var slot := -1
	if not lead.is_empty():
		slot = int(lead["slot"])
		var sb: int = int(lead.get("start_before", slot))
		var skip: int = int(lead.get("blank_skip", 0))
		_set_disk_mod(float(sb))
		if skip > 0:
			_wheel_animating = true
			await _animate_disk_to(_wheel_visual_steps + float(skip), maxf(_paced(CombatState.volley_rotate_sec(), _volley_stepping) * float(skip), 0.02))
		# 保险：红圈下必须就是本发仓（FIRE_PORT_OFFSET=0 → 盘面步数=仓号）
		if ring_slot_from_disk() != slot:
			_set_disk_mod(float(posmod(slot - CombatConstants.FIRE_PORT_OFFSET_STEPS, n)))
		_begin_fire_flash(slot, shot_is_puff_only(lead), int(lead.get("ammo_id", -1)))
		_refresh_mag_contents()
	# 出膛（_play_tap_shot 首发同步执行到审计点）
	_in_flight_shots += group.size()
	var ghost_n: int = 0
	for rec in group:
		if int(rec.get("ammo_id", -1)) == FireResolver.ID_GHOST and bool(rec.get("virtual", false)):
			ghost_n += 1
	var batch_delay: float = 0.0
	if ghost_n > 0:
		_play_ghost_gather(ghost_n)
		batch_delay = _paced(GHOST_GATHER_SEC)
	_ghost_gather_from = []
	for i in group.size():
		_play_tap_shot(group[i], hit_events if i == 0 else [], i, batch_delay)
	if lead.is_empty():
		# 纯虚拟：不动转轮
		return
	# 等首发真正出膛（幽灵聚拢有延迟）+ 短暂停留让玩家看清是这一仓
	var hold_s: float = batch_delay + _paced(VOLLEY_FIRE_HOLD_SEC, _volley_stepping)
	if hold_s > 0.0:
		await _pwait(hold_s)
	_display_hold.erase(slot)
	_clear_fire_flash()
	# 转到下一锤位
	var fired_mod: int = posmod(slot - CombatConstants.FIRE_PORT_OFFSET_STEPS, n)
	var sa: int = int(lead.get("start_after", fired_mod + 1))
	var remain: int = posmod(sa - fired_mod, n)
	if remain == 0:
		remain = 1
	var rot_sec: float = CombatState.volley_rotate_sec() if volley_like else FIRE_ROT_SEC
	_last_fire_rot_sec = rot_sec
	_wheel_animating = true
	await _animate_disk_to(_wheel_visual_steps + float(remain), _paced(rot_sec, _volley_stepping))
	_refresh_mag_contents()


func _set_disk_mod(target_mod: float) -> void:
	## 把盘面转到 ≡ target_mod (mod 6) 且离当前最近的位置（瞬时）。
	var n := float(CombatConstants.MAGAZINE_SIZE)
	var cur: float = _wheel_visual_steps
	var d: float = fposmod(target_mod - cur, n)
	if d > n * 0.5:
		d -= n
	if absf(d) > 0.001:
		_apply_disk_rotation(cur + d)


func _run_volley_autofire(immediate_first: bool = false) -> void:
	## v0.4.29：每一拍 = 等间隔 →（有弹）闪 → 出膛 → 转一格；（空仓）同样停留 → 转一格，什么也不发生。
	## 空仓绝不快跳。打完最后一颗已装弹即结束（后面的空仓不再空转）；有空伤层的空仓除外，按普通一发结算。
	_volley_stepping = true
	var skip_wait: bool = immediate_first
	while state != null and state.is_volley_pending():
		if not skip_wait:
			var wait_s: float = maxf(state.volley_wait_before_next_sec(), 0.02)
			await _pwait(_paced(wait_s, true))
		skip_wait = false
		if state == null or not state.is_volley_pending():
			break
		_snap_fire_disk()
		if state.volley_port_empty() and not state.has_armed_empty_shot():
			await _present_blank_beat()
			continue
		# Actual-total rules wait for the preceding projectile's real impact, not a predicted hit.
		while state != null and state.volley_waits_for_actual_damage() and state.pending_impact_count() > 0:
			await get_tree().process_frame
		if state == null or not state.is_volley_pending():
			break
		var v_merge: int = state.peek_pebble_merge_run()
		if v_merge >= 2:
			await _play_pebble_merge_sequence(v_merge)
		var visual_before: float = _wheel_visual_steps
		var start_before: int = state.magazine.start_index if state.magazine != null else 0
		_pending_hit_vfx.clear()
		_defer_hit_vfx = true
		_ghost_gather_from = _capture_bag_ghost_globals()
		var hp_before: Dictionary = _snapshot_enemy_hp()
		var more: Array = state.take_volley_shot()
		_hold_hp_changes(hp_before)
		_defer_hit_vfx = false
		var hit_events: Array = _pending_hit_vfx.duplicate()
		_pending_hit_vfx.clear()
		if more.is_empty():
			for ev in hit_events:
				_spawn_hit_event(ev)
			_refresh()
			break
		await _present_tap_shots(more, hit_events, visual_before, start_before)
	_volley_stepping = false



const PEBBLE_MERGE_STEP_SEC := 0.38
const PEBBLE_MERGE_POP_SEC := 0.12


func _play_pebble_merge_sequence(run: int) -> void:
	## v0.4.34：从锤位起，右侧第 1..run-1 颗小石头依次飞入锤位合成石头。
	if state == null or run < 2:
		return
	_wheel_animating = true
	_refresh_mag_contents()
	for offset in range(1, run):
		await _animate_one_pebble_merge(offset)
		await _pwait(_paced(0.08))
	state.mark_pebble_fuse_count(run)
	_refresh_mag_contents()
	_wheel_animating = false


func _animate_one_pebble_merge(src_offset: int) -> void:
	if state == null or state.magazine == null:
		return
	var hammer: int = state.magazine.chamber_at_fire_port()
	var src: int = (hammer + src_offset) % CombatConstants.MAGAZINE_SIZE
	if src < 0 or src >= _chamber_panels.size() or hammer < 0 or hammer >= _chamber_panels.size():
		state.apply_pebble_merge_step(src_offset)
		_refresh_mag_contents()
		return
	var from_p: Panel = _chamber_panels[src]
	var to_p: Panel = _chamber_panels[hammer]
	var fly := ColorRect.new()
	fly.name = "PebbleMergeFly"
	fly.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fly.color = Color(0.72, 0.7, 0.62, 0.95)
	fly.size = Vector2(18, 18)
	fly.pivot_offset = fly.size * 0.5
	# 放在 MagWheel 层，用全局坐标飞
	var host: Control = mag_wheel if mag_wheel != null else self
	host.add_child(fly)
	fly.z_index = 20
	var from_g: Vector2 = from_p.global_position + from_p.size * 0.5 - fly.size * 0.5
	var to_g: Vector2 = to_p.global_position + to_p.size * 0.5 - fly.size * 0.5
	fly.global_position = from_g
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(fly, "global_position", to_g, _paced(PEBBLE_MERGE_STEP_SEC)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(fly, "scale", Vector2(0.55, 0.55), _paced(PEBBLE_MERGE_STEP_SEC))
	await tw.finished
	if is_instance_valid(fly):
		fly.queue_free()
	# 逻辑合并 + 锤位爆闪
	state.apply_pebble_merge_step(src_offset)
	_refresh_mag_contents()
	await _flash_chamber_merge_pop(hammer)


func _flash_chamber_merge_pop(slot_i: int) -> void:
	if slot_i < 0 or slot_i >= _chamber_panels.size():
		await _pwait(_paced(PEBBLE_MERGE_POP_SEC))
		return
	var panel: Panel = _chamber_panels[slot_i]
	var flash := ColorRect.new()
	flash.name = "MergePop"
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.color = Color(1.0, 0.92, 0.55, 0.85)
	flash.size = panel.size * 1.15
	flash.position = (panel.size - flash.size) * 0.5
	flash.pivot_offset = flash.size * 0.5
	panel.add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "modulate:a", 0.0, _paced(PEBBLE_MERGE_POP_SEC)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(flash, "scale", Vector2(1.35, 1.35), _paced(PEBBLE_MERGE_POP_SEC))
	await tw.finished
	if is_instance_valid(flash):
		flash.queue_free()


## 空拍审计：[{ring, slot, ms}]（测试/演示核对红圈 = 空响的那一仓、拍长与实弹一致）
var blank_audit: Array = []


func _present_blank_beat() -> void:
	## 空仓一拍：红圈对准这一空仓 → 停留（与实弹出膛停留同长）→ 转一格（与实弹同长）。
	if state == null or state.magazine == null:
		return
	var n := CombatConstants.MAGAZINE_SIZE
	var slot: int = state.magazine.chamber_at_fire_port()
	_set_disk_mod(float(posmod(state.magazine.start_index, n)))
	if ring_slot_from_disk() != slot:
		_set_disk_mod(float(posmod(slot - CombatConstants.FIRE_PORT_OFFSET_STEPS, n)))
	blank_audit.append({"ring": ring_slot_from_disk(), "slot": slot, "ms": Time.get_ticks_msec()})
	if blank_audit.size() > 200:
		blank_audit.pop_front()
	if not state.take_volley_blank_beat():
		return
	await _pwait(_paced(VOLLEY_FIRE_HOLD_SEC, _volley_stepping))
	var rot_sec: float = CombatState.volley_rotate_sec()
	_last_fire_rot_sec = rot_sec
	_wheel_animating = true
	await _animate_disk_to(_wheel_visual_steps + 1.0, _paced(rot_sec, _volley_stepping))
	_refresh_mag_contents()


func _on_fire_disk_tween_done(tw: Tween) -> void:
	if tw != _disk_tween or not _fire_disk_tweening:
		return
	_fire_disk_tweening = false
	_wheel_animating = false
	_apply_disk_rotation(fposmod(_fire_disk_target, float(CombatConstants.MAGAZINE_SIZE)))
	_clear_fire_flash()
	_refresh_mag_contents()


func ring_slot_from_disk() -> int:
	## 红圈固定正上；按盘面真实旋转角反推正上是哪一仓（不读逻辑 start_index）。
	if _disk == null:
		return -1
	var steps: float = -_disk.rotation / (TAU / float(CombatConstants.MAGAZINE_SIZE))
	return posmod(int(round(steps)), CombatConstants.MAGAZINE_SIZE)


func displayed_ammo_at(slot_i: int) -> int:
	## 画面上该仓显示的弹（含出膛前保留）。
	if slot_i < 0 or state == null or state.magazine == null:
		return Magazine.EMPTY
	if _display_hold.has(slot_i):
		return int(_display_hold[slot_i])
	return int(state.magazine.slots[slot_i])


static func is_chamber_shot(rec: Dictionary) -> bool:
	## 真从转轮里打出的那一发（非幽灵虚拟 / 回声第二下）。
	return (
		int(rec.get("slot", -1)) >= 0
		and not bool(rec.get("virtual", false))
		and not bool(rec.get("echo", false))
	)


func _audit_spawn(rec: Dictionary) -> void:
	if not is_chamber_shot(rec):
		return
	var ring: int = ring_slot_from_disk()
	shot_audit.append({
		"ring": ring,
		"fired": int(rec.get("slot", -1)),
		"ammo": int(rec.get("ammo_id", -1)),
		"shown": displayed_ammo_at(ring),
		"flash": _fire_flash_slot,
		"disk_steps": -_disk.rotation / (TAU / float(CombatConstants.MAGAZINE_SIZE)) if _disk != null else -1.0,
		"ms": Time.get_ticks_msec(),
	})
	if shot_audit.size() > 400:
		shot_audit.pop_front()


func _play_tap_shot(rec: Dictionary, events: Array, order: int, batch_delay: float = 0.0) -> void:
	## 单发弹道（不 await 逻辑）：飞到命中格时播放该格延后的飘字/飚血，落地后清尸体。
	## v0.4.32：实弹（仓发）出膛瞬间才播开火姿势（预转时 hook 被 suppress）；必有弹道。
	## 目标已死/没命中 → 子弹飞过画面，不喷血。
	var wait_s: float = batch_delay + (_paced(EXTRA_SHOT_STAGGER_SEC) * float(order) if order > 0 else 0.0)
	if wait_s > 0.0:
		await _pwait(wait_s)
	# 出膛帧：仓发必播后坐（含首发；幽灵虚拟靠自己的路径）
	if is_chamber_shot(rec) and _skel_player != null and is_instance_valid(_skel_player):
		_skel_player.play_shoot()
		fire_anim_log.append({"slot": int(rec.get("slot", -1)), "ms": Time.get_ticks_msec(), "hits": (rec.get("hit_cells", []) as Array).size()})
		if fire_anim_log.size() > 200:
			fire_anim_log.pop_front()
	_audit_spawn(rec)
	var hit_cells: Array = rec.get("hit_cells", [])
	var hit_amts: Array = rec.get("hit_amounts", [])
	var from_g: Vector2 = _player_shot_origin_global()
	if from_g == Vector2.ZERO:
		from_g = _cell_unit_global_center(CombatConstants.PLAYER_CELL)
	if from_g == Vector2.ZERO:
		from_g = Vector2(80, 280)
	# v0.4.30：没命中也飞——飞过棋盘右侧（哑火穿过），事件照旧落地时处理
	var end_cell: int = int(hit_cells[hit_cells.size() - 1]) if not hit_cells.is_empty() else CombatConstants.BOARD_SIZE - 1
	var to_g: Vector2 = _cell_unit_global_center(end_cell) if not hit_cells.is_empty() else Vector2.ZERO
	if to_g == Vector2.ZERO:
		to_g = from_g + Vector2(float(CELL_W) * float(maxi(end_cell, 1)), 0.0)
	var ammo_id: int = int(rec.get("ammo_id", -1))
	var core_col: Color = _ammo_colors(ammo_id).get("bg", Color(0.95, 0.95, 0.9))
	var outline_cols: Array[Color] = []
	for mid in rec.get("muzzle_outline_ids", []):
		outline_cols.append(_ammo_colors(int(mid)).get("bg", Color(1, 1, 1)))
	var waypoints: Array = []
	var remaining: Array = events.duplicate()
	for i in hit_cells.size():
		var c: int = int(hit_cells[i])
		var evs: Array = []
		for ev in remaining.duplicate():
			if int(ev.get("cell", -2)) == c:
				evs.append(ev)
				remaining.erase(ev)
		var wg: Vector2 = _cell_unit_global_center(c)
		for ev2 in evs:
			if ev2.has("enemy"):
				var eg: Vector2 = _enemy_hit_global(ev2["enemy"])
				if eg != Vector2.ZERO:
					wg = eg
				break
		var impact_id := int(rec.get("impact_id", -1))
		waypoints.append({
			"g": wg, "cell": c,
			"amount": int(hit_amts[i]) if i < hit_amts.size() else 0,
			"hit_index": i if impact_id >= 0 else -1,
			"impact_id": impact_id,
			"events": evs,
		})
	if not waypoints.is_empty() and Vector2(waypoints[waypoints.size() - 1]["g"]) != Vector2.ZERO:
		to_g = waypoints[waypoints.size() - 1]["g"]  # v0.4.29：飞向那只敌人此刻的位置，不是格子中心
	if shot_is_puff_only(rec):
		var landed_puff := int(rec.get("impact_id", -1))
		if landed_puff >= 0 and state != null:
			state.finalize_pending_impact(landed_puff)
		for ev in remaining:
			_spawn_hit_event(ev)
		_on_tap_shot_landed()
		return
	var travel: float = _paced(SHOT_TRAVEL_SEC + SHOT_TRAVEL_SEC_PER_CELL * float(maxi(hit_cells.size() - 1, 0)))
	var powder: bool = shot_has_powder(ammo_id, rec.get("muzzle_outline_ids", []))
	var size_scale: float = shot_size_scale(int(rec.get("planned_damage", 3)))
	var buff_cols: Array[Color] = buff_outline_colors_of(rec)
	await _animate_shot_projectile(from_g, to_g, core_col, outline_cols, waypoints, travel, powder, DataRegistry.is_sin_ammo(ammo_id), size_scale, buff_cols)
	var landed_impact := int(rec.get("impact_id", -1))
	if landed_impact >= 0 and state != null:
		state.finalize_pending_impact(landed_impact)
	# 非命中格的伤害（雷链等）在落地时播
	for ev in remaining:
		_spawn_hit_event(ev)
	_on_tap_shot_landed()


func _capture_bag_ghost_globals() -> Array:
	## 开火前记下袋里幽灵球的屏幕位置（结算后它们已离袋）。
	var out: Array = []
	if _bag_physics == null or not is_instance_valid(_bag_physics):
		return out
	var xf: Transform2D = _bag_physics.get_global_transform()
	for p in _bag_physics.ball_local_positions(FireResolver.ID_GHOST):
		out.append(xf * (p as Vector2))
	return out


func _play_ghost_gather(n: int) -> void:
	## v0.4.20：幽灵从袋里飞到转轮中心（手枪），到了就淡出；纯表现，不挡输入、不动转轮。
	var to_g: Vector2 = Vector2.ZERO
	if mag_wheel != null and is_instance_valid(mag_wheel):
		to_g = mag_wheel.get_global_rect().get_center()
	if to_g == Vector2.ZERO:
		return
	var froms: Array = _ghost_gather_from.duplicate()
	var fallback: Vector2 = to_g + Vector2(260, 0)
	if _bag_physics != null and is_instance_valid(_bag_physics):
		fallback = _bag_physics.get_global_rect().get_center()
	var cols: Dictionary = _ammo_colors(FireResolver.ID_GHOST)
	var dur: float = _paced(GHOST_GATHER_SEC)
	for i in n:
		var from_g: Vector2 = froms[i] if i < froms.size() else fallback + Vector2(randf_range(-30, 30), randf_range(-30, 30))
		var dot := Panel.new()
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.z_index = Z_SHOT_VFX + 1
		dot.size = Vector2(26, 26)
		dot.pivot_offset = dot.size * 0.5
		var sb := StyleBoxFlat.new()
		sb.bg_color = cols.get("bg", Color(0.72, 0.88, 0.95, 0.85))
		sb.set_corner_radius_all(13)
		sb.set_border_width_all(2)
		sb.border_color = Color(1, 1, 1, 0.9)
		dot.add_theme_stylebox_override("panel", sb)
		add_child(dot)
		dot.global_position = from_g - dot.size * 0.5
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(dot, "global_position", to_g - dot.size * 0.5, dur).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_property(dot, "scale", Vector2(0.55, 0.55), dur)
		tw.chain().tween_property(dot, "modulate:a", 0.0, 0.06)
		tw.finished.connect(dot.queue_free)


func _on_tap_shot_landed() -> void:
	_in_flight_shots = maxi(0, _in_flight_shots - 1)
	if _in_flight_shots == 0:
		release_all_hp_holds()
	if state != null and state.has_corpse_enemies():
		state.flush_dead_enemies()
	_refresh()


func _run_fire_sequence() -> void:
	## rush!：点一次射击 = 打 1 发 →（超级回合等额外轮：各补 1 射 1）→ 怪回合 → 立刻把两键交还给玩家。
	if not state.begin_fire():
		return
	_firing = true
	await _animate_fire_shots()
	# 额外轮：每次只补 1 发再打 1 发，不锁死整匣
	while state.pending_gold_autofires() > 0:
		if not state.begin_gold_extra_load():
			break
		await _animate_gold_extra_load()
		if state.magazine.is_empty() or not state.can_fire():
			break
		await _pwait(_paced(FIRE_SHOT_DELAY * 0.5))
		if not state.begin_fire():
			break
		await _animate_fire_shots()
	# 本发（+额外轮）结束：枪口改持续时间不再此处清；rush! 敌人由 _process 滑行
	if state.auto_enemy_advance:
		state.finalize_post_fire()
	elif state.post_fire_enemy_pending():
		await _pwait(_paced(POST_FIRE_STATUS_DELAY))
		state.resolve_post_fire_enemy_turn()
	if state.has_corpse_enemies():
		state.flush_dead_enemies()
	_clear_fire_flash()
	if state.magazine != null and not state.magazine.is_empty():
		_apply_disk_rotation(float(state.magazine.start_index))
	_firing = false
	_refresh()


func _animate_fire_shots() -> void:
	## 红圈固定正上；盘面先对齐当前击发仓；动画期间禁止 _refresh_mag 抢跑对齐。
	## 半满/锤位空仓：先播可见旋转到最近有弹格，再黄闪击发，再转 60°；不瞬跳。
	_apply_disk_rotation(float(state.magazine.start_index))
	_refresh_mag_contents()
	_refresh_hud_only()
	while state.phase == CombatState.Phase.FIRING:
		var start_before: int = state.magazine.start_index
		# 结算前锁视觉步数=锤位；signal refresh 不得抢跑
		_apply_disk_rotation(float(start_before))
		_wheel_animating = true
		var skip_n: int = state.peek_blank_skip_steps()
		if skip_n > 0:
			# 每空仓一格时长，总时长随步数变长，保证能看见转到有弹处
			var skip_dur: float = _paced(STEP_ROT_DURATION) * float(skip_n)
			await _animate_disk_to(_wheel_visual_steps + float(skip_n), skip_dur)
			# _animate_disk_to 结束会清 animating；射击序列未完，重新占住避免 signal 抢跑
			_wheel_animating = true
			_refresh_mag_contents()
		_pending_hit_vfx.clear()
		# 不 defer 飘字：pace 下扣血在命中帧，enemy_damaged 当场飘字
		_defer_hit_vfx = false
		var more: bool = state.fire_next_shot()
		# fire_next_shot 内会瞬推 skip_n（与上面动画对齐）并消耗实弹后再 +1
		var fired_slot: int = state.last_fired_slot
		var blank: bool = state.last_shot_was_blank
		skip_n = int(state.last_blank_skip_steps)
		if not blank:
			# 先刷仓内容（含墓碑填幽灵），再黄闪本发仓；转盘前必须清掉闪光
			_refresh_mag_contents()
			_begin_fire_flash(fired_slot)
			# 只刷转轮/顶栏；怪 HP 仍是开火前，等拖尾命中再变
			_refresh_hud_only()
			# 实弹：彗星拖尾飞掠；途经命中帧结算伤害+飚血+飘字
			await _play_shot_beam_and_impact()
			if state.has_paced_shot_pending():
				state.finalize_paced_shot()
			_pending_hit_vfx.clear()
			# 飚血已在怪还在场时播完；现在再清尸体
			if state.has_corpse_enemies():
				state.flush_dead_enemies()
			else:
				_refresh_board()
			await _pwait(_paced(FIRE_FLASH_HOLD))
			# 黄闪不得随大圈转动；转下一仓 / 末发对齐前先消掉
			_clear_fire_flash()
		else:
			if state.has_paced_shot_pending():
				state.finalize_paced_shot()
			_pending_hit_vfx.clear()
			_clear_fire_flash()
			_refresh_mag_contents()
			_refresh_hud_only()
		if more:
			# 跳空已在击发前播完；此处只播消耗后固定 60°
			var start_after: int = state.magazine.start_index
			var expected_visual: int = (start_before + skip_n) % CombatConstants.MAGAZINE_SIZE
			var remain: int = (start_after - expected_visual + CombatConstants.MAGAZINE_SIZE) % CombatConstants.MAGAZINE_SIZE
			if remain == 0:
				remain = 1
			await _animate_disk_to(_wheel_visual_steps + float(remain), _paced(STEP_ROT_DURATION))
			_refresh_mag_contents()
			await _pwait(_paced(FIRE_SHOT_DELAY))
		else:
			# 末发：同样再转 60° 收束；禁止瞬间对齐 start_index。
			# 空匣逻辑会把 start_index 置 0，硬对齐会让正上红圈/仓边框闪跳到别的仓再弹回。
			await _animate_disk_to(_wheel_visual_steps + 1.0, _paced(STEP_ROT_DURATION))
			_refresh_mag_contents()
			_wheel_animating = false
			break
	_clear_fire_flash()
	# 非空匣才对齐逻辑锤位；空匣保留末发后视觉落点，装弹会话再对齐
	if state.magazine != null and not state.magazine.is_empty():
		_apply_disk_rotation(float(state.magazine.start_index))


func _ensure_skeleton_player() -> void:
	## v0.4.21：玩家格挂骨骼小人（脚底贴 UnitBody 底边中点），订阅 state 信号/钩子自己播动画。
	if board_row == null or board_row.get_child_count() <= CombatConstants.PLAYER_CELL:
		return
	var unit: Control = board_row.get_child(CombatConstants.PLAYER_CELL).get_node_or_null("UnitBody") as Control
	if unit == null:
		return
	if _skel_player != null and is_instance_valid(_skel_player):
		_skel_player.queue_free()
	_skel_player = (load("res://scenes/player/skeleton_player.tscn") as PackedScene).instantiate() as SkeletonPlayer
	_skel_player.position = Vector2(UNIT_W * 0.5 - 2.0, UNIT_H)
	_skel_player.scale = Vector2(1.35, 1.35)
	unit.add_child(_skel_player)
	_skel_player.suppress_shot_from_hook = true
	_skel_player.bind_state(state)
	_skel_player.aim_target_provider = _nearest_enemy_global  # 持枪手自动瞄最近的活怪


func _nearest_enemy_global() -> Variant:
	## 骨骼小猫瞄准用：离小猫最近的活怪单位中心（含滑行偏移）；没有就 null。
	if state == null or _skel_player == null or not is_instance_valid(_skel_player):
		return null
	var me: Vector2 = _skel_player.global_position
	var best: Variant = null
	var best_d: float = INF
	for e in state.alive_enemies():
		var p: Vector2 = _cell_unit_global_center(int(e.cell))
		if p == Vector2.ZERO:
			continue
		var d: float = me.distance_squared_to(p)
		if d < best_d:
			best_d = d
			best = p
	return best


func _bind_enemy_animal_signals() -> void:
	if state == null:
		return
	if not state.enemy_attacked.is_connected(_on_enemy_attacked_visual):
		state.enemy_attacked.connect(_on_enemy_attacked_visual)


func _on_enemy_attacked_visual(e: EnemyInstance, _kind: String) -> void:
	if e == null:
		return
	var sk: SkeletonEnemy = _skel_enemies.get(e.get_instance_id()) as SkeletonEnemy
	if sk != null and is_instance_valid(sk):
		sk.play_attack()


func _play_enemy_hurt_visual(cell: int) -> void:
	if state == null:
		return
	for e in state.enemies:
		if e != null and int(e.cell) == cell:
			var sk: SkeletonEnemy = _skel_enemies.get(e.get_instance_id()) as SkeletonEnemy
			if sk != null and is_instance_valid(sk) and not sk.is_dead:
				sk.play_hurt()
			return


var _enemy_layer: Control = null


func _ensure_enemy_layer() -> Control:
	## v0.4.28 自由行走：小动物不再挂在格子里，统一放一层，按连续位置每帧摆（可重叠、可在视野外）。
	if _enemy_layer != null and is_instance_valid(_enemy_layer):
		return _enemy_layer
	_enemy_layer = Control.new()
	_enemy_layer.name = "EnemyLayer"
	_enemy_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_layer.z_index = 1
	add_child(_enemy_layer)
	return _enemy_layer


func _enemy_foot_global(e: EnemyInstance) -> Vector2:
	## 连续位置 → 脚底全局坐标（格中心按格距线性外推，视野外也能算）。
	if board_row == null or board_row.get_child_count() < 2:
		return Vector2.ZERO
	var s0: Control = board_row.get_child(0) as Control
	var s1: Control = board_row.get_child(1) as Control
	var pitch: float = s1.global_position.x - s0.global_position.x
	var base: Vector2 = s0.global_position + _unit_rest_position() + Vector2(UNIT_W * 0.5, UNIT_H)
	return base + Vector2(pitch * state.enemy_continuous_x(e), 0.0)


func _front_enemy_at_cell(cell: int) -> EnemyInstance:
	var best: EnemyInstance = null
	for e in state.enemies:
		if e == null or int(e.cell) != cell or state.is_entering(e):
			continue
		if best == null or (best.is_alive() == e.is_alive() and state.enemy_continuous_x(e) < state.enemy_continuous_x(best)) or (e.is_alive() and not best.is_alive()):
			best = e
	return best


func _position_enemy_skeletons() -> void:
	if state == null or not state.free_walk:
		return
	for e in state.enemies:
		if e == null:
			continue
		var sk: SkeletonEnemy = _skel_enemies.get(e.get_instance_id()) as SkeletonEnemy
		if sk == null or not is_instance_valid(sk):
			continue
		var g: Vector2 = _enemy_foot_global(e)
		if g != Vector2.ZERO:
			sk.global_position = g
			sk.z_index = clampi(int(round(10.0 - state.enemy_continuous_x(e))), 0, 9)


func _sync_skeleton_enemies(by_cell: Dictionary) -> void:
	## 按场上敌人增删/换格同步小动物；木桩也挂（布偶造型）。
	var live_ids: Dictionary = {}
	var list: Array = []
	if state != null and state.free_walk:
		for e0 in state.enemies:
			if e0 != null:
				list.append(e0)
	else:
		list = by_cell.values()
	for e in list:
		if e == null:
			continue
		var cell: int = int(e.cell)
		var eid: int = e.get_instance_id()
		live_ids[eid] = true
		var unit: Control = board_row.get_child(cell).get_node_or_null("UnitBody") as Control
		if unit == null:
			continue
		var sk: SkeletonEnemy = _skel_enemies.get(eid) as SkeletonEnemy
		if sk == null or not is_instance_valid(sk):
			sk = (load("res://scenes/enemy/skeleton_enemy.tscn") as PackedScene).instantiate() as SkeletonEnemy
			sk.setup(int(e.def_id))
			_skel_enemies[eid] = sk
		var want_parent: Node = _ensure_enemy_layer() if state.free_walk else unit
		if sk.get_parent() != want_parent:
			if sk.get_parent() != null:
				sk.get_parent().remove_child(sk)
			want_parent.add_child(sk)
			if not state.free_walk:
				sk.position = Vector2(UNIT_W * 0.5, UNIT_H)
		var shown_hp: int = display_hp(e)
		sk.set_hp(shown_hp, e.max_hp)
		sk.set_bleeding(e.is_alive() and shown_hp > 0 and e.bleed_stacks > 0)
		# v0.4.32：绝不播趴地死亡动画。子弹未到（hp hold）→ 留着等命中碎块；
		# 已是 0 血且无 hold（DoT/爆炸/贴身等）→ 当场碎块。
		if shown_hp <= 0:
			# 开火 snapshot→hold 窗口内先别碎（子弹还没飞）
			if _hp_resolving or _skel_keep_offstate(eid) or _hp_hold.has(eid):
				pass
			else:
				_instant_gore_kill_visual(e)
		elif e.hp > 0 and sk.is_dead:
			sk.queue_free()
			_skel_enemies.erase(eid)
	# 清掉已离场的（子弹还没打到 / 正在播死亡的先留着）
	var drop: Array = []
	for eid2 in _skel_enemies.keys():
		if live_ids.has(eid2):
			continue
		if _hp_resolving:
			continue  # 开火逻辑结算中：先别清，等 hold 记好
		if _skel_keep_offstate(int(eid2)):
			continue  # 子弹还没飞到：留着
		drop.append(eid2)
	for eid3 in drop:
		var oldsk: SkeletonEnemy = _skel_enemies[eid3] as SkeletonEnemy
		if oldsk != null and is_instance_valid(oldsk):
			oldsk.queue_free()
		_skel_enemies.erase(eid3)
	_position_enemy_skeletons()


func _update_enemy_animal_motion() -> void:
	## 滑行中播走路，停下播待机；受击闪一下由飘血入口触发。
	if state == null:
		return
	for e in state.enemies:
		if e == null:
			continue
		var sk: SkeletonEnemy = _skel_enemies.get(e.get_instance_id()) as SkeletonEnemy
		if sk == null or not is_instance_valid(sk) or sk.is_dead:
			continue
		var moving: bool = (not e.is_dummy) and state.enemy_glide_fraction(e) > 0.02 and e.is_alive()
		var rate_mul: float = 1.0
		if state.free_walk:
			moving = e.walking and e.is_alive() and not e.is_dummy
			rate_mul = e.speed_mul / float(1 + e.slow_stacks())
		# 走路动画播放速度跟该敌人自身滑行速度同比（普通僵尸每格更慢）。
		var step_sec: float = CombatConstants.enemy_auto_step_sec(int(e.def_id))
		var cells_ps: float = maxf(_combat_speed, 0.01) / maxf(step_sec, 0.01)
		sk.set_walk_rate(cells_ps * CombatConstants.ENEMY_WALK_ANIM_REF_STEP_SEC * rate_mul)
		# 朝向：按连续 x 的变化（行进方向）；不动时保持；攻击时面向玩家（SkeletonEnemy 内处理）
		var eid: int = e.get_instance_id()
		var cx: float = state.enemy_continuous_x(e)
		if _enemy_last_x.has(eid):
			var dx: float = cx - float(_enemy_last_x[eid])
			if dx < -0.0005:
				sk.set_facing(-1)
			elif dx > 0.0005:
				sk.set_facing(1)
		_enemy_last_x[eid] = cx
		sk.set_moving(moving)
	_position_enemy_skeletons()


func _player_shot_origin_global() -> Vector2:
	## 弹道起点：有骨骼小人就从枪口出，否则沿用玩家块中心。
	if _skel_player != null and is_instance_valid(_skel_player) and not _skel_player.is_dead:
		return _skel_player.muzzle_global_position()
	return _cell_unit_global_center(CombatConstants.PLAYER_CELL)


func player_status_anchor_global() -> Vector2:
	## 玩家头顶状态圆环/飘字锚点（血条上方）；没小人就用玩家块顶边中点。
	## v0.4.22 玩家状态环也走这里。
	if _skel_player != null and is_instance_valid(_skel_player):
		return _skel_player.status_anchor_global_position()
	var c := _cell_unit_global_center(CombatConstants.PLAYER_CELL)
	return c - Vector2(0, UNIT_H * 0.5)


func _cell_unit_global_center(cell: int) -> Vector2:
	## 棋盘单位块中心（全球坐标）；无单位则用格中心。
	if board_row == null or cell < 0 or cell >= board_row.get_child_count():
		return Vector2.ZERO
	var slot: Control = board_row.get_child(cell) as Control
	if slot == null:
		return Vector2.ZERO
	if state != null and state.free_walk and cell != CombatConstants.PLAYER_CELL:
		var fe: EnemyInstance = _front_enemy_at_cell(cell)
		if fe != null:
			return _enemy_foot_global(fe) - Vector2(0.0, UNIT_H * 0.5)
	var unit: Control = slot.get_node_or_null("UnitBody") as Control
	if unit != null and unit.visible:
		return unit.get_global_rect().get_center()
	return slot.get_global_rect().get_center()


func _play_shot_beam_and_impact() -> void:
	## 圆亮彗星从玩家单位飞向命中怪；穿透则飞到沿途最后一命中格，途经各怪飚血。
	if state == null:
		return
	var hit_cells: Array = state.last_shot_hit_cells.duplicate()
	var hit_amts: Array = state.last_shot_hit_amounts.duplicate()
	if hit_cells.is_empty() and int(state.last_shot_hit_cell) >= 0:
		hit_cells = [int(state.last_shot_hit_cell)]
		hit_amts = [int(state.last_shot_dealt)]
	if hit_cells.is_empty():
		return
	if state.last_shot_planned_damage <= 0:
		return
	var from_g: Vector2 = _player_shot_origin_global()
	var end_cell: int = int(hit_cells[hit_cells.size() - 1])
	var to_g: Vector2 = _cell_unit_global_center(end_cell)
	if from_g == Vector2.ZERO or to_g == Vector2.ZERO:
		return
	var shot_delta: Vector2 = to_g - from_g
	if shot_delta.length_squared() > 0.01:
		# 朝子弹来源喷（与飞行方向相反）；之前用 shot_delta 会喷向弹着点前方，观感反了
		_blood_spray_dir = -shot_delta.normalized()
	else:
		_blood_spray_dir = Vector2.LEFT
	_blood_shot_dir_active = true
	var ammo_id: int = int(state.last_shot_ammo_id)
	var core_col: Color = _ammo_colors(ammo_id).get("bg", Color(0.95, 0.95, 0.9))
	var outline_cols: Array[Color] = []
	for mid in state.last_shot_muzzle_outline_ids:
		outline_cols.append(_ammo_colors(int(mid)).get("bg", Color(1, 1, 1)))
	# 途经点：用于飞行中按时飚血
	var waypoints: Array = []
	for i in hit_cells.size():
		var c: int = int(hit_cells[i])
		var g: Vector2 = _cell_unit_global_center(c)
		var amt: int = int(hit_amts[i]) if i < hit_amts.size() else 0
		waypoints.append({"g": g, "amount": amt, "cell": c, "hit_index": i})
	var travel: float = _paced(SHOT_TRAVEL_SEC + SHOT_TRAVEL_SEC_PER_CELL * float(maxi(hit_cells.size() - 1, 0)))
	var powder2: bool = shot_has_powder(ammo_id, state.last_shot_muzzle_outline_ids)
	var size_scale2: float = shot_size_scale(int(state.last_shot_planned_damage))
	var buff_cols2: Array[Color] = buff_outline_colors_of(state.last_shot_buff_outlines)
	await _animate_shot_projectile(from_g, to_g, core_col, outline_cols, waypoints, travel, powder2, DataRegistry.is_sin_ammo(ammo_id), size_scale2, buff_cols2)
	_blood_shot_dir_active = false
	_blood_spray_dir = Vector2.ZERO


static func shot_size_scale(planned_damage: int) -> float:
	## 基础伤害 3 = 1×。低于 3 略缩小，高于 3 变粗，封顶 2.4×，避免终审一类把棋盘填满。
	return clampf(float(maxi(planned_damage, 1)) / 3.0, 0.75, 2.4)


static func buff_outline_colors_of(src) -> Array[Color]:
	## 齐射加强外圈：数组按挂上顺序，最后一个是最近一次（画在最外圈）。
	var out: Array[Color] = []
	var items = src
	if src is Dictionary:
		items = src.get("buff_outlines", [])
	for b in items:
		if b is Color:
			out.append(b)
		elif b is Dictionary and b.get("color") is Color:
			out.append(b["color"])
	return out


static func shot_has_powder(ammo_id: int, muzzle_ids) -> bool:
	## 火药附着 = 枪口【炸药】（炸药弹药挂上，本发即生效）。这类子弹沿途掉黑灰火药屑。
	if ammo_id == FireResolver.ID_EXPLOSIVE:
		return true
	for mid in muzzle_ids:
		if int(mid) == FireResolver.ID_EXPLOSIVE:
			return true
	return false


func _animate_shot_projectile(
	from_g: Vector2, to_g: Vector2, core_col: Color, outline_cols: Array[Color],
	waypoints: Array, travel_sec: float, powder: bool = false, sin_shot: bool = false,
	size_scale: float = 1.0, buff_cols: Array[Color] = []
) -> void:
	## v0.4.27 一体弹道：弹头就是枪线最前端，和枪线同宽；圆钝亮头 → 同宽一段 → 往后变细变淡。
	## 不再有比枪线粗一圈的大圆球。每种弹药仍按自己的颜色上色；枪口描边色是同形状的外层。
	var delta: Vector2 = to_g - from_g
	if delta.length_squared() < 0.01:
		delta = Vector2.RIGHT
	var host: Control = _acquire_shot_host()
	host.z_index = Z_SHOT_VFX
	host.global_position = from_g
	host.rotation = delta.angle()
	var scale: float = maxf(size_scale, 0.5)
	var thick: float = SHOT_TRAIL_THICK * scale
	var halo: float = SHOT_STREAK_HALO * scale
	var outline_pad: float = SHOT_OUTLINE_PAD * scale
	var n_out: int = outline_cols.size()
	var n_buff: int = buff_cols.size()
	var glow_col: Color = core_col
	if n_out > 0:
		glow_col = outline_cols[0]
	if n_buff > 0:
		glow_col = buff_cols[n_buff - 1]
	var trail_lines: Array = []
	var si := 0
	if sin_shot:
		# v0.4.28 罪孽弹：外面一圈黑红「危险」光带（比普通光晕宽、暗、会抽动）
		trail_lines.append(_checkout_streak(host, si, thick + SIN_STREAK_EXTRA * scale, RarityFx.SIN_DARK.lerp(RarityFx.SIN_RED, 0.35), 0.85, 0.0, "SinDanger"))
		si += 1
	# v0.4.41 加强外圈：按挂上顺序叠层，最近一次在最外（先画、最宽）
	var buff_pad: float = 3.2 * scale
	var buff_base: float = thick + halo + float(n_out) * outline_pad * 2.0
	for bi in range(n_buff - 1, -1, -1):
		var bc: Color = buff_cols[bi]
		var outer_i: int = n_buff - 1 - bi
		var bw: float = buff_base + float(outer_i + 1) * buff_pad * 2.0
		trail_lines.append(_checkout_streak(host, si, bw, bc.lightened(0.18), 0.95, 0.06, "BuffOutline%d" % outer_i))
		si += 1
	# 淡光晕：同形状、略宽、很淡（不是圆球）
	trail_lines.append(_checkout_streak(host, si, thick + halo, _shot_head_display_color(glow_col, 0.2, 1.0), 0.30, 0.0))
	si += 1
	for oi in n_out:
		var oc: Color = outline_cols[oi]
		var pad: float = float(n_out - oi) * outline_pad
		trail_lines.append(_checkout_streak(host, si, thick + pad * 2.0, oc, 0.95, 0.10))
		si += 1
	# 芯色：保留弹药色相、提亮到深色弹（愤怒红等）也看得清
	trail_lines.append(_checkout_streak(host, si, thick, _shot_head_display_color(core_col, 0.38, 1.0), 1.0, 0.12))
	# 亮弹头：同宽一小段（圆头）
	var tip: Line2D = host.get_node_or_null("Tip") as Line2D if shot_fx_pool_enabled else null
	if tip == null:
		tip = Line2D.new()
		tip.name = "Tip"
		tip.antialiased = RrAa.line()
		tip.begin_cap_mode = Line2D.LINE_CAP_ROUND
		tip.end_cap_mode = Line2D.LINE_CAP_NONE
		host.add_child(tip)
	tip.width = SHOT_TRAIL_THICK * scale
	tip.antialiased = RrAa.line()
	tip.default_color = _shot_head_display_color(core_col, 0.55, 1.0)
	var hc0: Color = _shot_head_display_color(core_col, 0.7, 1.0)
	var hc1: Color = _shot_head_display_color(core_col, 0.38, 1.0)
	tip.gradient = _cached_tip_gradient(hc0, hc1)
	tip.points = PackedVector2Array([Vector2(SHOT_TIP_LEAD * scale, 0), Vector2(-SHOT_TIP_LEN * scale, 0)])
	tip.visible = true
	if n_buff > 0:
		var burn := EnhancedTracerFlame.new()
		burn.colors = buff_cols
		burn.size_factor = scale
		host.add_child(burn)
	if powder:
		_attach_powder_trail(host)
	if sin_shot:
		_attach_sin_trail(host)
	var ctx := {
		"host": host,
		"from": from_g,
		"to": to_g,
		"waypoints": waypoints,
		"fired": {},
		"trail_lines": trail_lines,
	}
	tracer_log.append({
		"from": from_g, "to": to_g, "hits": waypoints.size(),
		"pass_through": waypoints.is_empty(),
		"ms": Time.get_ticks_msec(),
	})
	if tracer_log.size() > 200:
		tracer_log.pop_front()
	_shot_projectile_step(0.0, ctx)
	var tw := create_tween()
	# 匀速：初速即满速（v0.2.69）；拖尾为连续 Line2D 光带
	tw.tween_method(_shot_projectile_step.bind(ctx), 0.0, 1.0, maxf(travel_sec, 0.05)).set_trans(Tween.TRANS_LINEAR)
	await tw.finished
	var fired: Dictionary = ctx.get("fired", {})
	for wi in waypoints.size():
		if fired.has(wi):
			continue
		var wp2: Dictionary = waypoints[wi]
		var hi2: int = int(wp2.get("hit_index", -1))
		var iid2: int = int(wp2.get("impact_id", -1))
		if iid2 >= 0 and hi2 >= 0 and state != null:
			state.resolve_pending_impact_hit(iid2, hi2)
		elif hi2 >= 0 and state != null and state.has_paced_shot_pending():
			state.resolve_paced_hit(hi2)
		for ev2 in wp2.get("events", []):
			_spawn_hit_event(ev2)
		# 飙血改由 enemy_damaged 统一触发（含非子弹掉血）
	if is_instance_valid(host):
		_detach_powder_trail(host)
		_release_shot_host(host)


func _make_shot_streak(width: float, col: Color, head_a: float, tail_a: float) -> Line2D:
	## 一条枪线：最前端圆头（begin cap 在弹头），头部一段保持满宽，往后收细、变淡。
	## v0.4.30：宽度曲线与渐变缓存复用（观感不变，少分配）。
	var line := Line2D.new()
	line.width = width
	line.default_color = Color(1, 1, 1, 1)
	line.antialiased = RrAa.line()
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_NONE
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	line.width_curve = _shared_streak_width_curve()
	line.gradient = _cached_gradient(col, head_a, head_a * 0.85, tail_a)
	line.points = PackedVector2Array([Vector2.ZERO, Vector2(-1.0, 0.0)])
	return line


var _powder_emitters: int = 0
## v0.4.30 Web/兼容渲染：弹道宿主与火药/罪孽粒子池（回收复用，不改观感）
## false = 每发新建/释放（基准对照）；默认 true。环境变量 RR_NO_SHOT_POOL=1 也可关。
var shot_fx_pool_enabled: bool = true
var _shot_host_pool: Array = []
const SHOT_HOST_POOL_MAX := 24
var _powder_pool: Dictionary = {}  # name_prefix -> Array[CPUParticles2D]
const POWDER_POOL_MAX_PER := 8
## 枪线宽度曲线 / 渐变按参数缓存（只读复用，避免每发 new Curve/Gradient）
static var _streak_width_curve: Curve = null
static var _grad_cache: Dictionary = {}
var _trail_pts_scratch := PackedVector2Array()


func _shared_streak_width_curve() -> Curve:
	if _streak_width_curve == null:
		_streak_width_curve = Curve.new()
		_streak_width_curve.add_point(Vector2(0.0, 1.0))
		_streak_width_curve.add_point(Vector2(0.18, 1.0))
		_streak_width_curve.add_point(Vector2(1.0, 0.18))
	return _streak_width_curve


func _cached_tip_gradient(c0: Color, c1: Color) -> Gradient:
	## 弹头两端色不同；量化后缓存，观感不变。
	var key := "tip_%d_%d_%d_%d_%d_%d_%d_%d" % [
		int(c0.r * 64.0), int(c0.g * 64.0), int(c0.b * 64.0), int(c0.a * 64.0),
		int(c1.r * 64.0), int(c1.g * 64.0), int(c1.b * 64.0), int(c1.a * 64.0),
	]
	var g = _grad_cache.get(key)
	if g != null:
		return g
	g = Gradient.new()
	g.set_color(0, c0)
	g.set_color(1, c1)
	if _grad_cache.size() > 256:
		_grad_cache.clear()
	_grad_cache[key] = g
	return g


func _cached_gradient(col: Color, head_a: float, mid_a: float, tail_a: float) -> Gradient:
	## 颜色量化到 1/64，同色同透明度共用一条 Gradient。
	var key := "%d_%d_%d_%d_%d_%d" % [
		int(col.r * 64.0), int(col.g * 64.0), int(col.b * 64.0),
		int(head_a * 64.0), int(mid_a * 64.0), int(tail_a * 64.0),
	]
	var g = _grad_cache.get(key)
	if g != null:
		return g
	g = Gradient.new()
	g.set_color(0, Color(col.r, col.g, col.b, head_a))
	g.set_color(1, Color(col.r, col.g, col.b, tail_a))
	g.add_point(0.35, Color(col.r, col.g, col.b, mid_a))
	if _grad_cache.size() > 256:
		_grad_cache.clear()
	_grad_cache[key] = g
	return g


func _acquire_shot_host() -> Control:
	if not shot_fx_pool_enabled:
		var host0 := Control.new()
		host0.mouse_filter = Control.MOUSE_FILTER_IGNORE
		host0.z_index = Z_SHOT_VFX
		add_child(host0)
		return host0
	while not _shot_host_pool.is_empty():
		var h: Control = _shot_host_pool.pop_back() as Control
		if h != null and is_instance_valid(h):
			h.visible = true
			h.modulate = Color.WHITE
			return h
	var host := Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.z_index = Z_SHOT_VFX
	# 预挂一套可复用枪线（最多：SinDanger+光晕+3描边+芯+Tip = 7 线）；用不到的隐藏。
	for i in 7:
		var line := Line2D.new()
		line.name = "Streak%d" % i
		line.visible = false
		line.antialiased = RrAa.line()
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_NONE
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.width_curve = _shared_streak_width_curve()
		host.add_child(line)
	var tip := Line2D.new()
	tip.name = "Tip"
	tip.visible = false
	tip.antialiased = RrAa.line()
	tip.begin_cap_mode = Line2D.LINE_CAP_ROUND
	tip.end_cap_mode = Line2D.LINE_CAP_NONE
	tip.width = SHOT_TRAIL_THICK
	host.add_child(tip)
	add_child(host)
	return host


func _release_shot_host(host: Control) -> void:
	if host == null or not is_instance_valid(host):
		return
	if not shot_fx_pool_enabled:
		host.queue_free()
		return
	# 只藏线，不拆；粒子已 detach。清掉误挂的非池化子节点。
	var streak_i := 0
	for c in host.get_children():
		if c is Line2D:
			var line := c as Line2D
			line.visible = false
			line.modulate = Color.WHITE
			if line.name == &"Tip" or str(line.name) == "Tip":
				pass
			else:
				line.name = "Streak%d" % streak_i
				streak_i += 1
				if line.has_meta("sin_danger"):
					line.remove_meta("sin_danger")
		elif c is CPUParticles2D:
			pass  # 应已 detach
		else:
			host.remove_child(c)
			c.queue_free()
	host.visible = false
	host.rotation = 0.0
	host.global_position = Vector2(-9999, -9999)
	if _shot_host_pool.size() >= SHOT_HOST_POOL_MAX:
		host.queue_free()
		return
	_shot_host_pool.append(host)


func _checkout_streak(host: Control, idx: int, width: float, col: Color, head_a: float, tail_a: float, nm: String = "") -> Line2D:
	## 从宿主预挂线里取一条配置好；池关闭或不存在则新建（与旧路径一致）。
	var line: Line2D = null
	if shot_fx_pool_enabled:
		line = host.get_node_or_null("Streak%d" % idx) as Line2D
	if line == null:
		line = _make_shot_streak(width, col, head_a, tail_a)
		if nm != "":
			line.name = nm
		if nm == "SinDanger":
			line.set_meta("sin_danger", true)
		host.add_child(line)
	else:
		# 飞行中可用角色名（如 SinDanger）；回收时再改回 StreakN。
		if nm != "":
			line.name = nm
		if nm == "SinDanger":
			line.set_meta("sin_danger", true)
		elif line.has_meta("sin_danger"):
			line.remove_meta("sin_danger")
		line.width = width
		line.default_color = Color(1, 1, 1, 1)
		line.antialiased = RrAa.line()
		line.width_curve = _shared_streak_width_curve()
		line.gradient = _cached_gradient(col, head_a, head_a * 0.85, tail_a)
		line.points = PackedVector2Array([Vector2.ZERO, Vector2(-1.0, 0.0)])
		line.visible = false
	return line


func _acquire_powder_emitter(nm: String, amount: int, life: float, s_min: float, s_max: float, spread: float) -> CPUParticles2D:
	if not shot_fx_pool_enabled:
		return _powder_emitter(nm, amount, life, s_min, s_max, spread)
	var pool: Array = _powder_pool.get(nm, [])
	while not pool.is_empty():
		var p: CPUParticles2D = pool.pop_back() as CPUParticles2D
		if p != null and is_instance_valid(p):
			_configure_powder_emitter(p, nm, amount, life, s_min, s_max, spread)
			return p
	_powder_pool[nm] = pool
	return _powder_emitter(nm, amount, life, s_min, s_max, spread)


func _release_powder_emitter(p: CPUParticles2D) -> void:
	if p == null or not is_instance_valid(p):
		return
	if not shot_fx_pool_enabled:
		if is_instance_valid(p):
			p.queue_free()
		return
	p.emitting = false
	p.restart()
	p.emitting = false
	if p.get_parent() != null:
		p.get_parent().remove_child(p)
	add_child(p)
	p.visible = false
	p.global_position = Vector2(-9999, -9999)
	var nm: String = str(p.name)
	var pool: Array = _powder_pool.get(nm, [])
	if pool.size() >= POWDER_POOL_MAX_PER:
		p.queue_free()
		return
	pool.append(p)
	_powder_pool[nm] = pool


func _configure_powder_emitter(p: CPUParticles2D, nm: String, amount: int, life: float, s_min: float, s_max: float, spread: float) -> void:
	p.name = nm
	p.visible = true
	p.local_coords = false
	p.amount = amount
	p.lifetime = life
	p.emitting = true
	p.direction = Vector2(-1, 0)
	p.spread = spread
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 55.0
	p.gravity = Vector2(0, 30)
	p.damping_min = 8.0
	p.damping_max = 26.0
	p.scale_amount_min = s_min
	p.scale_amount_max = s_max
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = SHOT_TRAIL_THICK * 0.7
	p.z_index = -1


func _attach_powder_trail(host: Node) -> void:
	## 火药附着（v0.4.28 加亮）：深灰火药屑（偏大、浅灰收尾，深色背景也看得清）+ 橙色火星闪点。
	## 世界坐标，留在原地飘落淡出。全场并发上限防卡。
	if _powder_emitters >= POWDER_MAX_EMITTERS:
		return
	_powder_emitters += 1
	var soot := _acquire_powder_emitter("PowderTrail", POWDER_PARTICLES, 1.05, 2.8, 5.6, 70.0)
	soot.color_ramp = _cached_powder_ramp_soot()
	_reparent_fx(soot, host)
	var ember := _acquire_powder_emitter("PowderEmbers", POWDER_EMBERS, 0.6, 1.8, 3.4, 110.0)
	ember.color_ramp = _cached_powder_ramp_ember()
	_reparent_fx(ember, host)


func _attach_sin_trail(host: Node) -> void:
	## 罪孽弹：黑烟 + 暗红余烬沿路飘起（和火药的灰屑区分：更黑、往上飘、带红）。共用并发上限。
	if _powder_emitters >= POWDER_MAX_EMITTERS:
		return
	_powder_emitters += 1
	var smoke := _acquire_powder_emitter("SinSmoke", 30, 0.8, 3.0, 6.5, 80.0)
	smoke.gravity = Vector2(0, -60)
	smoke.color_ramp = _cached_sin_ramp_smoke()
	_reparent_fx(smoke, host)
	var em := _acquire_powder_emitter("SinEmbers", 14, 0.55, 1.6, 3.0, 120.0)
	em.gravity = Vector2(0, -90)
	em.color_ramp = _cached_sin_ramp_ember()
	_reparent_fx(em, host)


static var _ramp_soot: Gradient = null
static var _ramp_ember: Gradient = null
static var _ramp_sin_smoke: Gradient = null
static var _ramp_sin_ember: Gradient = null


func _reparent_fx(node: Node, new_parent: Node) -> void:
	if node == null or new_parent == null:
		return
	var old = node.get_parent()
	if old == new_parent:
		return
	if old != null:
		old.remove_child(node)
	new_parent.add_child(node)


func _cached_powder_ramp_soot() -> Gradient:
	if _ramp_soot == null:
		_ramp_soot = Gradient.new()
		_ramp_soot.set_color(0, Color(0.16, 0.15, 0.15, 1.0))
		_ramp_soot.add_point(0.35, Color(0.42, 0.41, 0.4, 0.95))
		_ramp_soot.add_point(0.7, Color(0.62, 0.6, 0.58, 0.6))
		_ramp_soot.set_color(_ramp_soot.get_point_count() - 1, Color(0.7, 0.68, 0.66, 0.0))
	return _ramp_soot


func _cached_powder_ramp_ember() -> Gradient:
	if _ramp_ember == null:
		_ramp_ember = Gradient.new()
		_ramp_ember.set_color(0, Color(1.0, 0.92, 0.55, 1.0))
		_ramp_ember.add_point(0.4, Color(1.0, 0.55, 0.12, 0.95))
		_ramp_ember.set_color(_ramp_ember.get_point_count() - 1, Color(0.85, 0.2, 0.05, 0.0))
	return _ramp_ember


func _cached_sin_ramp_smoke() -> Gradient:
	if _ramp_sin_smoke == null:
		_ramp_sin_smoke = Gradient.new()
		_ramp_sin_smoke.set_color(0, Color(0.25, 0.0, 0.03, 0.9))
		_ramp_sin_smoke.add_point(0.5, Color(0.08, 0.0, 0.01, 0.7))
		_ramp_sin_smoke.set_color(_ramp_sin_smoke.get_point_count() - 1, Color(0.0, 0.0, 0.0, 0.0))
	return _ramp_sin_smoke


func _cached_sin_ramp_ember() -> Gradient:
	if _ramp_sin_ember == null:
		_ramp_sin_ember = Gradient.new()
		_ramp_sin_ember.set_color(0, Color(1.0, 0.2, 0.15, 1.0))
		_ramp_sin_ember.set_color(1, Color(0.4, 0.0, 0.02, 0.0))
	return _ramp_sin_ember


func _powder_emitter(nm: String, amount: int, life: float, s_min: float, s_max: float, spread: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.name = nm
	p.local_coords = false
	p.amount = amount
	p.lifetime = life
	p.emitting = true
	p.direction = Vector2(-1, 0)
	p.spread = spread
	p.initial_velocity_min = 10.0
	p.initial_velocity_max = 55.0
	p.gravity = Vector2(0, 30)
	p.damping_min = 8.0
	p.damping_max = 26.0
	p.scale_amount_min = s_min
	p.scale_amount_max = s_max
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = SHOT_TRAIL_THICK * 0.7
	p.z_index = -1
	return p


func _detach_powder_trail(host: Node) -> void:
	var any := false
	var max_life := 0.0
	for nm in ["PowderTrail", "PowderEmbers", "SinSmoke", "SinEmbers"]:
		var p: CPUParticles2D = host.get_node_or_null(nm) as CPUParticles2D
		if p == null:
			continue
		any = true
		var g: Vector2 = p.global_position
		host.remove_child(p)
		add_child(p)
		p.global_position = g
		p.z_index = Z_SHOT_VFX - 1
		p.emitting = false
		max_life = maxf(max_life, p.lifetime)
		var hold: CPUParticles2D = p
		var tw0 := create_tween()
		tw0.tween_interval(hold.lifetime + 0.1)
		tw0.tween_callback(func() -> void:
			if is_instance_valid(hold):
				_release_powder_emitter(hold))
	if not any:
		return
	var tw := create_tween()
	tw.tween_interval(max_life + 0.1)
	tw.tween_callback(func() -> void:
		_powder_emitters = maxi(_powder_emitters - 1, 0))


func _make_shot_trail_line(
	width: float, col: Color,
	tip_w: float = 1.0, tail_w: float = 0.32,
	tip_a: float = 0.95, tail_a: float = 0.2
) -> Line2D:
	## 单条连续枪线光带：两点线段 + width_curve/gradient，头粗尾细渐隐。
	var line := Line2D.new()
	line.width = width
	line.default_color = Color(1, 1, 1, 1)
	line.antialiased = RrAa.line()
	line.begin_cap_mode = Line2D.LINE_CAP_NONE
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	line.joint_mode = Line2D.LINE_JOINT_ROUND
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, tip_w))
	curve.add_point(Vector2(1.0, tail_w))
	line.width_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, tip_a))
	grad.set_color(1, Color(col.r, col.g, col.b, tail_a))
	line.gradient = grad
	line.points = PackedVector2Array([Vector2.ZERO, Vector2(-1.0, 0.0)])
	return line


func _shot_head_display_color(core: Color, lighten_amount: float, alpha: float) -> Color:
	## 彗星头显示色：向白 lightened，保留弹药色相（愤怒可读红、傲慢可读紫；避免纯白盖芯）。
	var c: Color = core.lightened(lighten_amount)
	c.a = alpha
	return c


func _make_shot_bullet_tip(length: float, max_w: float, base_w: float, col: Color) -> Polygon2D:
	## 弹头形钝圆头：朝 +X（宿主已按飞行方向旋转）；鼻端折线近似圆弧（非针尖），尾部伸入 -X 与拖尾衔接。
	var poly := Polygon2D.new()
	poly.color = col
	poly.antialiased = RrAa.poly()
	var hw: float = max_w * 0.5
	var bw: float = maxf(base_w * 0.5, 1.0)
	# 鼻圆：半径≈半宽，圆心略靠后 → 最前端圆钝，肩部尽快满宽
	var nose_r: float = hw * 0.95
	var nose_cx: float = length * 0.18
	var belly_x: float = length * -0.02
	var join_x: float = -length * 0.32
	var pts := PackedVector2Array()
	var arc_n := 5  # 半弧采样数；越多鼻端越圆
	for i in range(arc_n + 1):
		var ang: float = float(i) / float(arc_n) * (PI * 0.55)
		pts.append(Vector2(nose_cx + cos(ang) * nose_r, sin(ang) * nose_r))
	pts.append(Vector2(belly_x, hw))
	pts.append(Vector2(join_x, bw))
	pts.append(Vector2(join_x, -bw))
	pts.append(Vector2(belly_x, -hw))
	for i in range(arc_n, 0, -1):
		var ang2: float = float(i) / float(arc_n) * (PI * 0.55)
		pts.append(Vector2(nose_cx + cos(ang2) * nose_r, -sin(ang2) * nose_r))
	poly.polygon = pts
	return poly



func _shot_projectile_step(t: float, ctx: Dictionary) -> void:
	var host: Control = ctx.get("host") as Control
	if host == null or not is_instance_valid(host):
		return
	var from_g: Vector2 = ctx.get("from", Vector2.ZERO)
	var to_g: Vector2 = ctx.get("to", Vector2.ZERO)
	host.global_position = from_g.lerp(to_g, t)
	# 连续拉长已飞过的光带（无分段显隐，无方块节感）
	var traveled: float = from_g.distance_to(host.global_position)
	var visible_len: float = minf(traveled, SHOT_TRAIL_LEN)
	for item in ctx.get("trail_lines", []):
		var line: Line2D = item as Line2D
		if line == null or not is_instance_valid(line):
			continue
		if visible_len < 1.0:
			line.visible = false
		else:
			line.visible = true
			# 多段点：宽度曲线才能平滑收细（两点会出台阶）。v0.4.30 复用 scratch，少分配。
			_trail_pts_scratch.resize(13)
			for k in 13:
				_trail_pts_scratch[k] = Vector2(-visible_len * float(k) / 12.0, 0.0)
			line.points = _trail_pts_scratch
			if line.name == "SinDanger" or line.get_meta("sin_danger", false):
				line.modulate.a = RarityFx.sin_flicker(Time.get_ticks_msec() * 0.001, 0.0)
	var waypoints: Array = ctx.get("waypoints", [])
	var fired: Dictionary = ctx.get("fired", {})
	var path_len: float = maxf(from_g.distance_to(to_g), 1.0)
	for wi in waypoints.size():
		if fired.has(wi):
			continue
		var wp: Dictionary = waypoints[wi]
		var wg: Vector2 = wp.get("g", Vector2.ZERO)
		var wt: float = from_g.distance_to(wg) / path_len
		if t + 0.02 >= wt:
			fired[wi] = true
			var hi: int = int(wp.get("hit_index", -1))
			var iid: int = int(wp.get("impact_id", -1))
			if iid >= 0 and hi >= 0 and state != null:
				#  gameplay：飞到这一下才扣血 / 击杀 / 经验
				state.resolve_pending_impact_hit(iid, hi)
			elif hi >= 0 and state != null and state.has_paced_shot_pending():
				state.resolve_paced_hit(hi)
			_release_hp_hold_at_cell(int(wp.get("cell", -1)))
			for ev in wp.get("events", []):
				_spawn_hit_event(ev)
			# 飙血改由 enemy_damaged 统一触发



func _blood_acquire_rect() -> ColorRect:
	## 从池取 ColorRect；池空则新建。射击热路径避免反复 add_child/queue_free。
	var drop: ColorRect = null
	while not _blood_pool.is_empty():
		var cand: ColorRect = _blood_pool.pop_back() as ColorRect
		if cand != null and is_instance_valid(cand):
			drop = cand
			break
	if drop == null:
		drop = ColorRect.new()
		drop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(drop)
	drop.visible = true
	drop.rotation = 0.0
	drop.modulate = Color.WHITE
	drop.pivot_offset = Vector2.ZERO
	return drop


func _blood_release_rect(node: ColorRect) -> void:
	if node == null or not is_instance_valid(node):
		return
	node.visible = false
	node.rotation = 0.0
	node.size = Vector2.ZERO
	if _blood_pool.size() >= BLOOD_POOL_MAX:
		node.queue_free()
		return
	_blood_pool.append(node)


func _spawn_blood_burst(
	at_g: Vector2, amount: int, spray_dir: Vector2 = Vector2.ZERO, death_plasma: bool = false
) -> void:
	## 掉血飙血：抛物线血滴（头粗尾细实心拖尾）下落；落地留血迹。
	## spray_dir≈0 → 无子弹来源，四面八方喷；否则朝子弹来源方向偏轴散开。
	## death_plasma：致死血浆爆开（更多/更大，仍受并发上限）。
	if amount <= 0:
		return
	var t: float = clampf(float(amount) / 12.0, 0.0, 1.0)
	var n_min: int = BLOOD_DEATH_BURST_MIN if death_plasma else BLOOD_BURST_MIN
	var n_max: int = BLOOD_DEATH_BURST_MAX if death_plasma else BLOOD_BURST_MAX
	var n: int = int(round(lerpf(float(n_min), float(n_max), t)))
	if death_plasma:
		n = maxi(n, n_min)
	# 全局并发上限：射击连命中时削峰，避免一帧建几百节点卡死
	var room: int = BLOOD_ACTIVE_MAX - _blood_active_drops
	if room <= 0:
		return
	n = mini(n, room)
	var ground_y: float = _board_ground_global_y()
	var omni: bool = spray_dir.length_squared() < 0.01
	var base_dir: Vector2 = spray_dir.normalized() if not omni else Vector2.RIGHT
	for _i in n:
		var drop := _blood_acquire_rect()
		drop.z_index = Z_BLOOD_DROP
		var size_mul: float = (1.5 + 0.85 * t) if death_plasma else (0.9 + 0.45 * t)
		var sz: float = randf_range(5.0, 17.0 if death_plasma else 12.0) * size_mul
		drop.size = Vector2(sz, sz * randf_range(0.85, 1.25))
		var col := Color(randf_range(0.75, 1.0), randf_range(0.05, 0.22), randf_range(0.05, 0.18), 1.0)
		drop.color = col
		var start_p: Vector2 = at_g - drop.size * 0.5 + Vector2(randf_range(-6.0, 6.0), randf_range(-4.0, 2.0))
		drop.global_position = start_p
		# 伤害越高基准速度越大；死亡血浆再抬一档
		var speed_lo: float = 220.0 if death_plasma else 170.0
		var speed_hi: float = 820.0 if death_plasma else 560.0
		var speed_base: float = lerpf(speed_lo, speed_hi, t)
		var speed: float = speed_base * randf_range(0.42, 1.38)
		var dir: Vector2
		if omni:
			# 无射击来源 / 死亡血浆：四面八方
			dir = Vector2.from_angle(randf() * TAU)
		else:
			# 不规则偏角：多数落在朝来源轴附近，少数大幅散开
			var spread_deg: float
			var roll: float = randf()
			if roll < 0.62:
				spread_deg = randf_range(-38.0, 38.0) * randf_range(0.35, 1.0)
			elif roll < 0.88:
				spread_deg = randf_range(-78.0, 78.0)
			else:
				spread_deg = randf_range(-125.0, 125.0)
			dir = base_dir.rotated(deg_to_rad(spread_deg))
		var vx: float = dir.x * speed
		var vy: float = dir.y * speed
		# 略抬升，保证抛物线观感（屏幕 Y 向下为正）
		var lift: float = randf_range(55.0, 260.0 if death_plasma else 200.0) * (0.75 + 0.55 * t)
		vy -= lift
		var land_y: float = ground_y - drop.size.y
		var dur: float = _blood_flight_duration(start_p.y, vy, land_y)
		var trail_w: float = maxf((drop.size.x + drop.size.y) * 0.5, BLOOD_TRAIL_SEG_W_MIN)
		var trail_nodes: Array = []
		for _ti in BLOOD_TRAIL_HISTORY:
			var seg := _blood_acquire_rect()
			seg.z_index = Z_BLOOD_TRAIL
			seg.visible = false
			seg.color = Color(col.r, col.g, col.b, 1.0)
			trail_nodes.append(seg)
		_blood_active_drops += 1
		var bctx := {
			"drop": drop,
			"start": start_p,
			"vx": vx,
			"vy": vy,
			"land_y": land_y,
			"landed": false,
			"amount_t": t,
			"history": [],
			"trail_nodes": trail_nodes,
			"trail_w": trail_w,
			"color": col,
		}
		var tw := create_tween()
		tw.tween_method(_blood_drop_step.bind(bctx), 0.0, dur, dur)
		tw.tween_callback(_blood_drop_land.bind(bctx))


func _board_ground_global_y() -> float:
	## 棋盘地面线段顶边的全局 Y；飙血落地以此为准。
	if board_row != null and board_row.get_child_count() > 0:
		var slot: Control = board_row.get_child(0) as Control
		if slot != null:
			var gseg: Control = slot.get_node_or_null("GroundSeg") as Control
			if gseg != null:
				return gseg.global_position.y
	return global_position.y + size.y * 0.62


func _blood_flight_duration(y0: float, vy: float, land_y: float) -> float:
	## 解 0.5*g*t^2 + vy*t + (y0-land_y)=0，取正根；落点过近则兜底短时。
	var a: float = 0.5 * BLOOD_GRAVITY
	var b: float = vy
	var c: float = y0 - land_y
	var disc: float = b * b - 4.0 * a * c
	if disc < 0.0:
		return randf_range(0.35, 0.55)
	var sqrt_d: float = sqrt(disc)
	var t1: float = (-b + sqrt_d) / (2.0 * a)
	var t2: float = (-b - sqrt_d) / (2.0 * a)
	var best: float = -1.0
	for cand in [t1, t2]:
		if cand > 0.05 and (best < 0.0 or cand < best):
			best = cand
	if best < 0.0:
		return randf_range(0.35, 0.55)
	return clampf(best, 0.18, 1.05)


func _blood_drop_step(elapsed: float, bctx: Dictionary) -> void:
	var drop: ColorRect = bctx.get("drop") as ColorRect
	if drop == null or not is_instance_valid(drop):
		return
	if bool(bctx.get("landed", false)):
		return
	var start_p: Vector2 = bctx.get("start", Vector2.ZERO)
	var vx: float = float(bctx.get("vx", 0.0))
	var vy: float = float(bctx.get("vy", 0.0))
	var land_y: float = float(bctx.get("land_y", start_p.y + 80.0))
	# x = x0 + vx*t ; y = y0 + vy*t + 0.5*g*t^2
	var x: float = start_p.x + vx * elapsed
	var y: float = start_p.y + vy * elapsed + 0.5 * BLOOD_GRAVITY * elapsed * elapsed
	if y >= land_y:
		y = land_y
		drop.global_position = Vector2(x, y)
		_blood_drop_land(bctx)
		return
	drop.global_position = Vector2(x, y)
	_blood_trail_push(bctx, drop.global_position + drop.size * 0.5)


func _blood_drop_land(bctx: Dictionary) -> void:
	## 血滴落地：留下扁平血迹并回收飞溅滴与飞行拖尾。
	if bool(bctx.get("landed", false)):
		return
	bctx["landed"] = true
	_blood_active_drops = maxi(0, _blood_active_drops - 1)
	var drop: ColorRect = bctx.get("drop") as ColorRect
	var pos := Vector2.ZERO
	var base_col := Color(0.72, 0.08, 0.1, 1.0)
	if drop != null and is_instance_valid(drop):
		pos = drop.global_position
		base_col = drop.color
		_blood_release_rect(drop)
	else:
		var start_p: Vector2 = bctx.get("start", Vector2.ZERO)
		pos = Vector2(start_p.x, float(bctx.get("land_y", start_p.y)))
	for node in bctx.get("trail_nodes", []):
		_blood_release_rect(node as ColorRect)
	bctx["trail_nodes"] = []
	bctx["history"] = []
	_spawn_blood_stain(pos, base_col, float(bctx.get("amount_t", 0.5)))


func _blood_trail_push(bctx: Dictionary, center_g: Vector2) -> void:
	## 记录飞行轨迹点，用实心（alpha=1）线段连成拖尾；近血滴端同粗，尾端逐渐变细。
	var hist: Array = bctx.get("history", [])
	hist.append(center_g)
	while hist.size() > BLOOD_TRAIL_HISTORY:
		hist.pop_front()
	bctx["history"] = hist
	var nodes: Array = bctx.get("trail_nodes", [])
	var col: Color = bctx.get("color", Color(0.85, 0.1, 0.12, 1.0))
	col.a = 1.0
	var trail_w: float = maxf(float(bctx.get("trail_w", BLOOD_TRAIL_SEG_W_MIN)), BLOOD_TRAIL_SEG_W_MIN)
	var n_seg: int = maxi(hist.size() - 1, 0)
	for i in range(n_seg):
		if i >= nodes.size():
			break
		var seg: ColorRect = nodes[i] as ColorRect
		if seg == null or not is_instance_valid(seg):
			continue
		var a: Vector2 = hist[i]
		var b: Vector2 = hist[i + 1]
		var delta: Vector2 = b - a
		var dist: float = delta.length()
		if dist < 0.5:
			seg.visible = false
			continue
		# i 小=更靠尾（细），靠近血滴的末段 i→n_seg-1 用满粗
		var u_head: float = 1.0 if n_seg <= 1 else float(i + 1) / float(n_seg)
		var seg_w: float = lerpf(trail_w * 0.12, trail_w, pow(u_head, 0.8))
		seg_w = maxf(seg_w, 1.15)
		seg.visible = true
		seg.color = col
		seg.size = Vector2(dist + 1.0, seg_w)
		seg.pivot_offset = Vector2(0.0, seg_w * 0.5)
		seg.rotation = delta.angle()
		seg.global_position = a - Vector2(0.0, seg_w * 0.5).rotated(delta.angle())
	# 未用到的段隐藏
	for j in range(n_seg, nodes.size()):
		var idle: ColorRect = nodes[j] as ColorRect
		if idle != null and is_instance_valid(idle):
			idle.visible = false


func _spawn_blood_stain(at_g: Vector2, src_col: Color, amount_t: float) -> void:
	## 地面血迹：扁平椭圆状色块，多发叠加；缓慢淡出。
	var stain := ColorRect.new()
	stain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stain.z_index = Z_BLOOD_STAIN
	var w: float = randf_range(10.0, 22.0) * (0.85 + 0.4 * amount_t)
	var h: float = randf_range(3.5, 7.5) * (0.85 + 0.25 * amount_t)
	stain.size = Vector2(w, h)
	stain.color = Color(
		clampf(src_col.r * randf_range(0.55, 0.85), 0.25, 0.85),
		clampf(src_col.g * randf_range(0.15, 0.45), 0.02, 0.18),
		clampf(src_col.b * randf_range(0.15, 0.45), 0.02, 0.16),
		randf_range(0.55, 0.82)
	)
	add_child(stain)
	stain.global_position = Vector2(
		at_g.x + randf_range(-3.0, 3.0) - w * 0.5,
		_board_ground_global_y() - h * 0.55 + randf_range(-1.0, 1.5)
	)
	_blood_stains.append(stain)
	var fade: float = BLOOD_STAIN_FADE_SEC * randf_range(0.85, 1.25)
	var tw := create_tween()
	tw.tween_property(stain, "modulate:a", 0.0, fade).set_delay(fade * 0.15)
	tw.tween_callback(_release_blood_stain.bind(stain))


func _release_blood_stain(stain: Variant) -> void:
	var i: int = _blood_stains.find(stain)
	if i >= 0:
		_blood_stains.remove_at(i)
	if stain != null and is_instance_valid(stain):
		stain.queue_free()


func _tick_campaign_ground_stains(dt: float) -> void:
	## 地上血迹跟着闯关走路横移；出画回收。漂移为 0 时（rush/沙盒/暂停）不改位置。
	if _blood_stains.is_empty():
		return
	var dx: float = _campaign_debris_drift * dt
	var keep: Array = []
	for stain in _blood_stains:
		var n: ColorRect = stain as ColorRect
		if n == null or not is_instance_valid(n):
			continue
		if dx != 0.0:
			n.global_position.x += dx
		if n.global_position.x + n.size.x < -80.0:
			n.queue_free()
			continue
		keep.append(n)
	_blood_stains = keep


func _prewarm_pixelfx() -> void:
	## 加载时预烘枪口焰和飚血命中的若干 seed 变体（Web 必须 BAKED）。
	PixelFxSpawnScript.prewarm()


func _play_pixelfx(effect_id: String, world_pos: Vector2, _lift_px: float) -> void:
	## 兼容旧调用：枪口 / 命中都走 PixelFxSpawn（命中已改为血红飚血）。
	if effect_id == PIXELFX_MUZZLE_ID:
		PixelFxSpawnScript.play_muzzle(self, world_pos)
	else:
		PixelFxSpawnScript.play_hit(self, world_pos)


func _ensure_muzzle_status_hud() -> void:
	if _muzzle_status_hud != null and is_instance_valid(_muzzle_status_hud):
		_muzzle_status_hud.state = state
		if _volley_buff_host != null:
			_muzzle_status_hud.set_icon_host(_volley_buff_host)
		return
	_muzzle_status_hud = MuzzleStatusHudScript.new()
	_muzzle_status_hud.name = "MuzzleStatusHud"
	add_child(_muzzle_status_hud)
	_muzzle_status_hud.setup(state, _player_shot_origin_global)
	if _volley_buff_host != null:
		_muzzle_status_hud.set_icon_host(_volley_buff_host)


static func shot_is_puff_only(rec: Dictionary) -> bool:
	## 计划伤害为 0 的子弹不飞弹道，只在枪口喷一下火。
	if rec.is_empty():
		return false
	if rec.has("planned_damage"):
		return int(rec.get("planned_damage", 0)) <= 0
	var def: Dictionary = DataRegistry.get_ammo(int(rec.get("ammo_id", -1)))
	if def.is_empty():
		return false
	if str(def.get("base_damage_mode", "fixed")) == "fixed":
		var raw = def.get("base_damage", null)
		return raw != null and int(raw) == 0
	return false


func _puff_color_for(ammo_id: int) -> Color:
	return AmmoColors.muzzle_color(ammo_id)


func _play_muzzle_puff(ammo_id: int) -> void:
	_ensure_muzzle_status_hud()
	if _muzzle_status_hud != null:
		_muzzle_status_hud.play_puff(_puff_color_for(ammo_id))


## 本发仓标记 + 正上红圈脉冲（无白色蒙版）。枪口闪光改用 pixelfx 手枪焰，播在枪口。
## 零伤害弹只喷一小口火，不播完整手枪焰和弹道。
## 仓格不再染黄；转盘前仍清掉脉冲，避免随大圈转到别的仓。
func _begin_fire_flash(slot_i: int, puff_only: bool = false, ammo_id: int = -1) -> void:
	_clear_fire_flash(false)
	_fire_flash_slot = slot_i
	if _fire_flash_tween != null and _fire_flash_tween.is_valid():
		_fire_flash_tween.kill()
	_fire_flash_tween = create_tween()
	_fire_flash_tween.set_parallel(true)
	var flash_col := Color(1.85, 1.55, 0.35)
	# 固定指示圈脉冲：正上击发点
	if _fire_ring != null and is_instance_valid(_fire_ring):
		_fire_ring.modulate = flash_col
		_fire_flash_tween.tween_property(_fire_ring, "modulate", Color.WHITE, 0.28)
	if puff_only:
		_play_muzzle_puff(ammo_id)
	else:
		_play_pixelfx(PIXELFX_MUZZLE_ID, _player_shot_origin_global(), PIXELFX_MUZZLE_HEIGHT)


func _clear_fire_flash(repaint: bool = true) -> void:
	## 转盘 / 末发对齐前清黄闪，避免随大圈转到别的仓。
	if _fire_flash_tween != null and _fire_flash_tween.is_valid():
		_fire_flash_tween.kill()
	_fire_flash_tween = null
	if _fire_ring != null and is_instance_valid(_fire_ring):
		_fire_ring.modulate = Color.WHITE
	var had: int = _fire_flash_slot
	_fire_flash_slot = -1
	if had >= 0 and had < _chamber_panels.size():
		var panel: Panel = _chamber_panels[had]
		var temp := (
			state != null
			and state.magazine != null
			and state.magazine.slots[had] != Magazine.EMPTY
			and state.magazine.is_slot_temporary(had)
		)
		panel.modulate = Color(1, 1, 1, 0.48) if temp else Color(1, 1, 1, 1)
	if repaint:
		_paint_mag_chambers()


func _flash_fire_at_top(slot_i: int) -> void:
	_begin_fire_flash(slot_i)


func _flash_fire_chamber_at(slot_i: int) -> void:
	_begin_fire_flash(slot_i)


## 装填满匣后自动随机转（原 ROLL 同一路径）：先对齐视觉到当前 start，再 apply_roll，再整圈动画落点。
## 返回 apply_roll 步数（失败 -1；单发可为 0）。
func _run_shared_cylinder_spin() -> int:
	if not state.can_start_roll():
		return -1
	# 先把盘面钉在当前逻辑锤位，避免视觉步数漂移导致「看起来没转 / 落点错」
	_apply_disk_rotation(float(state.magazine.start_index))
	_refresh_mag_contents()
	var steps: int = state.apply_roll()
	if steps < 0:
		return -1
	if steps > 0:
		await _play_roll_spin_visual(steps)
	else:
		_apply_disk_rotation(float(state.magazine.start_index))
	return steps


## 大盘随机转：逻辑步数 + 至少一整圈，落点仍对齐 start_index；红圈不动。
func _roll_spin_duration(logic_steps: int) -> float:
	var extra: int = CombatConstants.MAGAZINE_SIZE * ROLL_VISUAL_EXTRA_TURNS
	var visual: float = float(logic_steps + extra)
	return _paced(clampf(
		ROLL_ANIM_BASE + visual * ROLL_ANIM_PER_STEP,
		ROLL_ANIM_BASE,
		ROLL_ANIM_MAX
	))


func _play_roll_spin_visual(logic_steps: int) -> void:
	## v0.4.32：转轮预转同时猫花式转枪；姿势在转完后才由出膛帧 play_shoot。
	var extra: int = CombatConstants.MAGAZINE_SIZE * ROLL_VISUAL_EXTRA_TURNS
	var visual: float = float(logic_steps + extra)
	var dur: float = _roll_spin_duration(logic_steps)
	if _skel_player != null and is_instance_valid(_skel_player):
		_skel_player.play_gun_twirl(dur)
	await _animate_disk_to(_wheel_visual_steps + visual, dur)


func _on_export_log_pressed() -> void:
	var bundle: Dictionary = SessionLogService.offer_download(self)
	_show_session_log_hint(bundle)


func _on_session_log_exported(bundle: Dictionary) -> void:
	_show_session_log_hint(bundle)


func _show_session_log_hint(bundle: Dictionary) -> void:
	var hint_lab: Label = get_node_or_null("%HintLabel") as Label
	if hint_lab == null:
		return
	if OS.has_feature("web"):
		hint_lab.text = "已开始下载对局日志（含当前或上一局）。"
	else:
		var path: String = str(bundle.get("abs_path", bundle.get("path", "")))
		hint_lab.text = "对局日志已写入：%s" % path
		if path != "":
			DisplayServer.clipboard_set(path)


func _on_menu_pressed() -> void:
	_clear_player_pause_ui()
	if is_inside_tree() and get_tree().paused:
		get_tree().paused = false
	if is_combat_frozen() and not _reward_open and not _shop_open:
		_set_combat_frozen(false)
	CombatState.boot_sandbox = false
	CombatState.boot_campaign = false
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _on_reward_continue() -> void:
	_set_reward_open(false)


func _on_next_wave() -> void:
	## 战败后「重新开始」；沙盒下也可随时重置。
	if state != null and state.sandbox_mode:
		CombatState.boot_sandbox = true
		CombatState.boot_campaign = false
		get_tree().reload_current_scene()
		return
	if state != null and state.campaign_mode:
		CombatState.boot_campaign = true
		CombatState.boot_sandbox = false
		get_tree().reload_current_scene()
		return
	if state.phase == CombatState.Phase.LOST:
		CombatState.boot_campaign = false
		get_tree().reload_current_scene()


func _toggle_dev() -> void:
	if (not _dev_open) and (_reward_open or _shop_open):
		return
	_dev_open = not _dev_open
	if _dev_open and state != null and state.sandbox_mode:
		_fit_sandbox_panel()
	dev_panel.visible = _dev_open
	# 打开时用面板上的「收起」开关，避免顶栏「沙盒」按钮叠在标题上
	if btn_dev != null and state != null and state.sandbox_mode:
		btn_dev.visible = not _dev_open
	if _dev_open:
		_hide_ammo_detail()
		_hide_muzzle_tip()
	_update_dimmer()


func _update_dimmer() -> void:
	if _bullet_hold_blocked():
		_cancel_bullet_hold()
		if _bullet_drag_pointer != -2:
			_abort_bullet_drag()
	# 悬停/长按弹药详情不盖遮罩；开发面板 / 奖励 / 商店 / 罪孽选择用遮罩
	# v0.4.44：沙盒控制台从上方弹出，不盖遮罩，袋区始终看得见
	var dev_dim: bool = _dev_open and not (state != null and state.sandbox_mode)
	var alley_dim: bool = state != null and state.alley_hold and not _reward_open
	dimmer.visible = dev_dim or _reward_open or _shop_open or _sin_pick_open or alley_dim or _player_paused


func _pwait(sec: float) -> void:
	## v0.3.9：可暂停的等待（绑在本节点的 Tween 间隔）。升级三选一冻结战斗时一并停住，
	## 不像 SceneTreeTimer 那样在暂停期间继续走完。
	var tw := create_tween()
	tw.tween_interval(maxf(sec, 0.0))
	await tw.finished


func is_combat_frozen() -> bool:
	return process_mode == Node.PROCESS_MODE_DISABLED


func _set_combat_frozen(frozen: bool) -> void:
	if frozen:
		_cancel_bullet_hold()
		if _bullet_drag_pointer != -2:
			_abort_bullet_drag()
	## v0.3.9：升级三选一 = 纯暂停遮罩。整个战斗场景（含本节点上的所有 Tween：转盘、弹道、飚血、飘字、
	## 抖动、可暂停等待；弹药袋物理；_process 里的怪滑行/计时）停止处理；只有奖励面板与遮罩照常响应。
	## v0.4.96：模态 CanvasLayer 也必须 ALWAYS。父节点 DISABLED 时，INHERIT 的层可能不再派发 GUI 输入，
	## 垃圾桶翻出升级三选一就会点不中、流程卡死。
	reward_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	dimmer.process_mode = Node.PROCESS_MODE_ALWAYS
	if _modal_canvas != null and is_instance_valid(_modal_canvas):
		_modal_canvas.process_mode = Node.PROCESS_MODE_ALWAYS
	if _modal_root != null and is_instance_valid(_modal_root):
		_modal_root.process_mode = Node.PROCESS_MODE_ALWAYS
	if _pause_panel != null and is_instance_valid(_pause_panel):
		_pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	if _pause_blocker != null and is_instance_valid(_pause_blocker):
		_pause_blocker.process_mode = Node.PROCESS_MODE_ALWAYS
	if _pause_input_hook != null and is_instance_valid(_pause_input_hook):
		_pause_input_hook.process_mode = Node.PROCESS_MODE_ALWAYS
	if btn_pause != null:
		btn_pause.process_mode = Node.PROCESS_MODE_ALWAYS if frozen else Node.PROCESS_MODE_INHERIT
	if btn_menu != null:
		btn_menu.process_mode = Node.PROCESS_MODE_ALWAYS if frozen else Node.PROCESS_MODE_INHERIT
	process_mode = Node.PROCESS_MODE_DISABLED if frozen else Node.PROCESS_MODE_INHERIT


func can_player_pause() -> bool:
	if state == null:
		return false
	if _reward_open or _shop_open or _sin_pick_open:
		return false
	if state.phase == CombatState.Phase.WON or state.phase == CombatState.Phase.LOST:
		return false
	return true


func is_player_paused() -> bool:
	return _player_paused


func player_pause_resume_button() -> Button:
	return _pause_resume_btn


func _on_pause_pressed() -> void:
	set_player_paused(not _player_paused)


func set_player_paused(on: bool) -> void:
	if on:
		if not can_player_pause():
			return
		_player_paused = true
		_set_combat_frozen(true)
		_ensure_pause_overlay()
		if _pause_blocker != null:
			_pause_blocker.visible = true
			_pause_blocker.move_to_front()
		if _pause_panel != null:
			_pause_panel.visible = true
			_pause_panel.move_to_front()
		if btn_pause != null:
			btn_pause.text = "继续"
		_hide_ammo_detail()
		_hide_muzzle_tip()
		_update_dimmer()
		return
	if not _player_paused:
		return
	_clear_player_pause_ui()
	if not _reward_open and not _shop_open:
		_set_combat_frozen(false)
	_update_dimmer()


func _clear_player_pause_ui() -> void:
	_player_paused = false
	if _pause_blocker != null:
		_pause_blocker.visible = false
	if _pause_panel != null:
		_pause_panel.visible = false
	if btn_pause != null:
		btn_pause.text = "暂停"


func _on_player_pause_unhandled(event: InputEvent) -> void:
	if event == null or not event.is_pressed() or event.is_echo():
		return
	var is_back := event.is_action_pressed("ui_cancel")
	if event is InputEventKey and (event as InputEventKey).keycode == KEY_ESCAPE:
		is_back = true
	if not is_back:
		return
	if _reward_open or _shop_open or _sin_pick_open:
		return
	if _player_paused:
		set_player_paused(false)
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()
		return
	if can_player_pause():
		set_player_paused(true)
		if is_inside_tree() and get_viewport() != null:
			get_viewport().set_input_as_handled()


func _ensure_pause_overlay() -> void:
	_ensure_modal_canvas()
	if _pause_input_hook == null or not is_instance_valid(_pause_input_hook):
		var hook := PlayerPauseHook.new()
		hook.name = "PlayerPauseHook"
		hook.ui = self
		hook.process_mode = Node.PROCESS_MODE_ALWAYS
		_modal_canvas.add_child(hook)
		_pause_input_hook = hook
	if _pause_blocker == null or not is_instance_valid(_pause_blocker):
		var blocker := ColorRect.new()
		blocker.name = "PlayerPauseBlocker"
		blocker.visible = false
		blocker.color = UiStyle.DIMMER
		blocker.mouse_filter = Control.MOUSE_FILTER_STOP
		blocker.z_index = Z_MODAL_PANEL + 19
		blocker.process_mode = Node.PROCESS_MODE_ALWAYS
		blocker.set_anchors_preset(Control.PRESET_FULL_RECT)
		_modal_root.add_child(blocker)
		_pause_blocker = blocker
	if _pause_panel != null and is_instance_valid(_pause_panel):
		return
	var panel := PanelContainer.new()
	panel.name = "PlayerPausePanel"
	panel.visible = false
	panel.z_index = Z_MODAL_PANEL + 20
	panel.process_mode = Node.PROCESS_MODE_ALWAYS
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.PANEL_MODAL, 1.0, 8, 14))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	margin.add_child(col)
	var title := Label.new()
	title.name = "PauseTitle"
	title.text = "暂停"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 28)
	UiStyle.apply_label(title, COL_REWARD_TITLE, true)
	col.add_child(title)
	var hint := Label.new()
	hint.text = "游戏已暂停"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiStyle.apply_label(hint, COL_REWARD_HINT, true)
	col.add_child(hint)
	var resume := Button.new()
	resume.name = "PauseResume"
	resume.text = "继续"
	resume.custom_minimum_size = Vector2(200, 48)
	resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiStyle.apply_text_button(resume)
	_apply_light_button_font(resume)
	resume.pressed.connect(_on_pause_pressed)
	col.add_child(resume)
	_modal_root.add_child(panel)
	_pause_panel = panel
	_pause_resume_btn = resume
	_fit_modal(_pause_panel, 420.0, 280.0)


func _set_reward_open(open: bool) -> void:
	if open:
		_cancel_reward_show_delay()
		_clear_player_pause_ui()
	_reward_open = open
	# 先清掉巷事件面板再冻结：_process 冻结后 _sync_alley_prop 不会再跑，
	# 残留的垃圾桶翻找面板会挡住三选一，点不中还会把「继续」锁住。
	_sync_alley_over_reward()
	_set_combat_frozen(open)
	reward_panel.visible = open
	if open:
		_dev_open = false
		dev_panel.visible = false
		_hide_ammo_detail()
		_hide_muzzle_tip()
		_refresh_reward_panel()
		if reward_panel.get_parent() != null:
			reward_panel.move_to_front()
	else:
		# 关面板时若仍在等弹奖，一并取消，避免晚到的 await 再打开
		_cancel_reward_show_delay()
		_sync_alley_over_reward()
	_update_dimmer()


func _sync_alley_over_reward() -> void:
	## 升级三选一盖在巷事件之上时，隐藏并忽略翻找面板输入；关掉后再按巷状态恢复。
	if _alley_panel == null or not is_instance_valid(_alley_panel):
		return
	if _reward_open:
		_alley_panel.visible = false
		_alley_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	_alley_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	if state != null and state.alley_seq == CombatState.ALLEY_HOLD and state.alley_kind != CampaignRules.ALLEY_GUMBALL:
		_alley_panel.visible = true
	else:
		_alley_panel.visible = false



var _blood_stains: Array = []  # 地面血迹，闯关走路时随碎块一起向左移
var _campaign_debris_drift: float = 0.0


func _apply_campaign_presentation() -> void:
	if state == null:
		return
	# 巷景多层视差与碎块共用 drift：近景同速、中远更慢；停步时冻结。店铺房屋仍按序列贴地横移，不跟背景一起被带走。
	var house_walk: bool = (state.shop_house_is_walking() or state.alley_is_walking()) and not _shop_open and not state.alley_hold
	var want_walk: bool = (
		not _shop_open
		and not _reward_open
		and not _player_paused
		and not state.reward_pending
		and not state.campaign_offer_pending
		and not state.alley_hold
		and (
			house_walk
			or (
				state.campaign_mode
				and state.campaign_should_walk()
			)
		)
	)
	if _skel_player != null and is_instance_valid(_skel_player):
		if want_walk:
			var tempo: float = CampaignRules.walk_shop_tempo() if house_walk else state.campaign_walk_tempo()
			_skel_player.set_walk_tempo(tempo)
			_skel_player.set_walking(true)
		elif state.campaign_mode or (not state.sandbox_mode):
			# 闯关非走路阶段停步；rush 保持原待机（进出店除外）。沙盒预览走路不在这里关掉。
			if state.campaign_mode or house_walk:
				_skel_player.set_walking(false)
	var drift: float = 0.0
	if want_walk:
		drift = state.campaign_world_drift_px_per_sec()
	_campaign_debris_drift = drift
	if _gore_layer != null and is_instance_valid(_gore_layer):
		_gore_layer.set_world_drift(drift)


func _refresh_campaign_opening_panel() -> void:
	reward_title.text = "闯关开局 · 三选一加入弹药袋（只加一发）"
	reward_title.add_theme_color_override("font_color", COL_REWARD_TITLE)
	reward_gold_label.text = "当前袋内白板 ×%d · 必须选一发才能开战" % state.bag.size()
	reward_gold_label.add_theme_color_override("font_color", COL_GOLD)
	reward_hint.text = "从下列三发中选一，加入弹药袋一次。不能跳过。"
	reward_hint.add_theme_color_override("font_color", COL_REWARD_HINT)
	_style_reward_action_button(btn_reward_skip)
	_style_reward_action_button(btn_reward_next)
	btn_reward_skip.visible = false
	btn_reward_next.visible = false
	for i in state.campaign_offer_choices.size():
		_add_reward_choice_cell(int(state.campaign_offer_choices[i]), i, false)


func _refresh_reward_panel() -> void:
	for c in reward_choices.get_children():
		c.queue_free()
	if state != null and state.campaign_offer_pending:
		_refresh_campaign_opening_panel()
		return
	var pending := state.can_pick_reward()
	var resolved := false
	var enc_title := state.encounter_label() if state != null else "战斗"
	reward_title.text = ("升级！Lv%d · 选择奖励%s" % [state.level, ("（还有 %d 次）" % (state.pending_levelups - 1)) if state.pending_levelups > 1 else ""]) if pending else "奖励已领取"
	reward_title.add_theme_color_override("font_color", COL_REWARD_TITLE)
	reward_gold_label.text = "当前金币 %d · 选完继续战斗" % state.gold
	reward_gold_label.add_theme_color_override("font_color", COL_GOLD)
	reward_hint.add_theme_color_override("font_color", COL_REWARD_HINT)
	_style_reward_action_button(btn_reward_skip)
	_style_reward_action_button(btn_reward_next)
	if pending:
		if state != null and not state.can_gain_ammo(1):
			reward_hint.text = "%s可放弃换额外金币 +%d。" % [state.ammo_full_hint(), CombatConstants.REWARD_SKIP_EXTRA_GOLD]
		else:
			reward_hint.text = "从下列三发弹药中选一加入弹药袋，或放弃换额外金币 +%d。" % CombatConstants.REWARD_SKIP_EXTRA_GOLD
		btn_reward_skip.visible = true
		btn_reward_skip.text = "放弃三选一 · 换额外金币 +%d" % CombatConstants.REWARD_SKIP_EXTRA_GOLD
		btn_reward_skip.disabled = false
		btn_reward_next.visible = false
		for i in state.reward_choices.size():
			var ammo_id: int = state.reward_choices[i]
			var blocked: bool = state != null and not state.can_gain_ammo(1)
			_add_reward_choice_cell(ammo_id, i, blocked)
	elif resolved:
		reward_hint.text = ""
		btn_reward_skip.visible = false
		btn_reward_next.visible = false
	else:
		reward_hint.text = ""
		btn_reward_skip.visible = false
		btn_reward_next.visible = false



func _on_explosive_detonated(cell: int, n_side: int) -> void:
	if _defer_hit_vfx:
		_pending_hit_vfx.append({"cell": cell, "amount": 0, "kind": "爆炸", "boom": true, "n_side": n_side})
		return
	_spawn_explosion_vfx(cell, n_side)


func _spawn_explosion_vfx(cell: int, n_side: int) -> void:
	## 炸药：大光晕、多层过冲冲击波、几十颗黄橙白火花（带重力烟尾）、屏幕闪白和抖动、焦痕。画在伤害飘字上面。
	if board_row == null or cell < 0 or cell >= board_row.get_child_count():
		return
	var slot: Control = board_row.get_child(cell) as Control
	if slot == null:
		return
	var origin_g := _cell_unit_global_center(cell)
	if origin_g == Vector2.ZERO:
		origin_g = slot.get_global_rect().get_center()
	var span := float(CELL_W) * (3.1 + float(maxi(n_side, 1)) * 0.45)
	var root = ExplosionVfxScript.new()
	root.name = "ExplosionVfx"
	root.z_index = Z_EXPLOSION
	add_child(root)
	root.setup(span)
	root.global_position = origin_g - root.size * 0.5
	# 三个子节点留给旧测试计数；真正的火花在脚本 _draw 里
	for child_name in ["Flash", "Bloom", "Ring"]:
		var marker := ColorRect.new()
		marker.name = child_name
		marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		marker.color = Color(1, 1, 1, 0)
		marker.size = Vector2(4, 4)
		root.add_child(marker)
	_spawn_scorch_mark(slot)
	_screen_flash()
	_screen_punch(1.0 + float(maxi(n_side, 1)) * 0.35)


func _spawn_scorch_mark(slot: Control) -> void:
	var mark := ColorRect.new()
	mark.name = "ScorchMark"
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.z_index = 1
	var w := randf_range(46.0, 78.0)
	var h := randf_range(10.0, 18.0)
	mark.size = Vector2(w, h)
	mark.position = Vector2((slot.size.x - w) * 0.5 + randf_range(-8, 8), slot.size.y - h - 2.0)
	mark.rotation = randf_range(-0.4, 0.4)
	mark.pivot_offset = mark.size * 0.5
	mark.color = Color(0.12, 0.07, 0.04, 0.72)
	slot.add_child(mark)
	var tw := create_tween()
	tw.tween_property(mark, "modulate:a", 0.0, randf_range(2.2, 3.2)).set_delay(0.8)
	tw.tween_callback(mark.queue_free)


func _screen_flash() -> void:
	var flash := ColorRect.new()
	flash.name = "ScreenFlash"
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.z_index = Z_SCREEN_FX
	flash.color = Color(1.0, 0.92, 0.62, 0.55)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.offset_right = 0
	flash.offset_bottom = 0
	add_child(flash)
	var tw := create_tween()
	tw.tween_property(flash, "color:a", 0.0, 0.14)
	tw.tween_callback(flash.queue_free)


func _screen_punch(power: float) -> void:
	_punch_left = 0.22
	_punch_power = maxf(_punch_power, power)


func _tick_screen_punch(delta: float) -> void:
	if board_row == null:
		return
	if _punch_left <= 0.0:
		if absf(board_row.rotation) > 0.0001:
			board_row.rotation = 0.0
		return
	_punch_left = maxf(0.0, _punch_left - delta)
	var k: float = _punch_left / 0.22
	board_row.pivot_offset = board_row.size * 0.5
	board_row.rotation = sin(_punch_left * 78.0) * 0.03 * k * _punch_power
	if _punch_left <= 0.0:
		board_row.rotation = 0.0


## v0.4.28 命中才掉血：逻辑照旧当场结算（确定性/测试不变），画面上的血量、死亡、金币、经验球
## 先「留住」开火前的样子，子弹飞到那一格（命中帧）才放开。
var _hp_hold: Dictionary = {}  # enemy instance id → {"hp": int, "e": EnemyInstance, "t": msec}


## v0.4.29：开火逻辑结算中（snapshot → hold 之间）不清走小动物；结算完按「留住的血」再同步。
var _hp_resolving: bool = false


func _snapshot_enemy_hp() -> Dictionary:
	var out: Dictionary = {}
	if state == null:
		return out
	_hp_resolving = true
	for e in state.enemies:
		if e != null:
			out[e.get_instance_id()] = [e, int(e.hp)]
	return out


func _hold_hp_changes(before: Dictionary) -> void:
	var now: int = Time.get_ticks_msec()
	for eid in before.keys():
		var pair: Array = before[eid]
		var e: EnemyInstance = pair[0]
		if e == null or not is_instance_valid(e):
			continue
		if int(e.hp) < int(pair[1]) and not _hp_hold.has(eid):
			_hp_hold[eid] = {"hp": int(pair[1]), "e": e, "t": now}
	_hp_resolving = false
	_refresh_board()


func display_hp(e: EnemyInstance) -> int:
	## 画面上该显示的血量（命中前仍是开火前的血）。
	if e == null:
		return 0
	var h = _hp_hold.get(e.get_instance_id())
	if h == null:
		return int(e.hp)
	return maxi(int(h["hp"]), int(e.hp))


func has_hp_hold() -> bool:
	return not _hp_hold.is_empty()


func _release_hp_hold_at_cell(cell: int) -> void:
	if _hp_hold.is_empty():
		return
	var hit := false
	for eid in _hp_hold.keys():
		var e: EnemyInstance = _hp_hold[eid]["e"]
		if e == null or not is_instance_valid(e) or int(e.cell) == cell or cell < 0:
			_hp_hold.erase(eid)
			_note_hold_released(e)
			hit = true
	if hit:
		_refresh_board()


func release_all_hp_holds() -> void:
	if _hp_hold.is_empty():
		return
	for eid in _hp_hold.keys():
		_note_hold_released(_hp_hold[eid]["e"])
	_hp_hold.clear()
	_refresh_board()


## v0.4.30：逻辑已死的敌人，小动物只留到子弹画面命中那一刻；命中瞬间直接炸碎块消失，不播死亡动画、不滞留。
var _dying_until: Dictionary = {}  # 兼容旧测试字段；不再用于滞留


func _note_hold_released(_e) -> void:
	## v0.4.30：命中后再决定碎块；这里不再开死亡滞留计时。
	pass


func _skel_keep_offstate(eid: int) -> bool:
	## 只在血量还被「留住」（子弹没飞到）时留着小动物。
	return _hp_hold.has(eid)


func _spawn_hit_event(ev: Dictionary) -> void:
	if ev.has("enemy"):
		_release_hp_hold_for(ev.get("enemy"))
	_release_hp_hold_at_cell(int(ev.get("cell", -1)))
	if ev.has("gold_drop"):
		_spawn_gold_drop_now(int(ev["gold_drop"]), int(ev.get("cell", -1)), int(ev.get("amount", 0)))
		return
	if ev.has("xp_orb"):
		_spawn_xp_orb_now(int(ev.get("cell", -1)), int(ev.get("amount", 0)))
		return
	if bool(ev.get("boom", false)):
		_spawn_explosion_vfx(int(ev.get("cell", -1)), int(ev.get("n_side", 1)))
	var cell: int = int(ev.get("cell", -1))
	var amount: int = int(ev.get("amount", 0))
	if ev.has("enemy"):
		_spawn_enemy_hit_fx(ev.get("enemy"), cell, amount, str(ev.get("kind", "")), bool(ev.get("lethal", false)))
		return
	# 旧事件（无敌人绑定）：该格没有敌人（活的或刚死的尸体）就不喷，避免空中飙血
	if _front_enemy_at_cell(cell) == null and not _enemy_corpse_at_cell(cell):
		air_blood_skipped += 1
		return
	_play_enemy_hurt_visual(cell)
	_spawn_damage_float(cell, amount, str(ev.get("kind", "")))
	_spawn_blood_at_cell(cell, amount, _enemy_corpse_at_cell(cell))


## v0.4.29 命中特效只认「这一发打中的那只」：它在本发命中前已经（画面上）死掉/消失 → 不飙血不飘字（哑火穿过）。
var _visual_dead: Dictionary = {}  # enemy instance id → true（致死那一下已播）
var _enemy_last_hit_g: Dictionary = {}  # enemy instance id → 最后可见位置（敌人已被清掉时兜底）
var air_blood_skipped: int = 0  # 测试/演示：被拦下的「空中飙血」次数
var hit_fx_log: Array = []  # 测试：[{eid, g, lethal}] 每次真的喷了血的位置
var fire_anim_log: Array = []  # v0.4.30 测试：出膛帧 play_shoot [{slot, ms, hits}]
var tracer_log: Array = []  # v0.4.30 测试：每发弹道 [{from, to, hits, pass_through}]


func _release_hp_hold_for(e) -> void:
	if e == null or not is_instance_valid(e):
		return
	var eid: int = (e as EnemyInstance).get_instance_id()
	if _hp_hold.has(eid):
		_hp_hold.erase(eid)
		_note_hold_released(e)
		_refresh_board()


func _enemy_hit_global(e: EnemyInstance) -> Vector2:
	## 这只敌人此刻的受击点（身体中心）。小动物在就用小动物；不在场返回 ZERO。
	if e == null or not is_instance_valid(e):
		return Vector2.ZERO
	var eid: int = e.get_instance_id()
	var sk: SkeletonEnemy = _skel_enemies.get(eid) as SkeletonEnemy
	if sk != null and is_instance_valid(sk) and sk.is_inside_tree() and sk.visible:
		var g: Vector2 = sk.global_position - Vector2(0.0, UNIT_H * 0.5)
		_enemy_last_hit_g[eid] = g
		return g
	if state != null and state.enemies.has(e):
		var g2: Vector2 = Vector2.ZERO
		if state.free_walk:
			g2 = _enemy_foot_global(e) - Vector2(0.0, UNIT_H * 0.5)
		else:
			var slot: Control = board_row.get_child(int(e.cell)) as Control if board_row != null and int(e.cell) >= 0 and int(e.cell) < board_row.get_child_count() else null
			if slot != null:
				g2 = slot.get_global_rect().get_center()
		if g2 != Vector2.ZERO:
			_enemy_last_hit_g[eid] = g2
		return g2
	# 逻辑已清掉但还有最后可见位置（哑火穿过用）
	return _enemy_last_hit_g.get(eid, Vector2.ZERO)


func _instant_gore_kill_visual(e: EnemyInstance) -> void:
	## 任意致死来源的统一画面：血浆+碎块，立刻卸小动物（无趴地动画）。
	if e == null or not is_instance_valid(e):
		return
	var eid: int = e.get_instance_id()
	if _visual_dead.has(eid):
		var sk0: SkeletonEnemy = _skel_enemies.get(eid) as SkeletonEnemy
		if sk0 != null and is_instance_valid(sk0):
			sk0.queue_free()
		_skel_enemies.erase(eid)
		return
	_visual_dead[eid] = true
	var at_g: Vector2 = _enemy_hit_global(e)
	if at_g == Vector2.ZERO:
		at_g = _enemy_last_hit_g.get(eid, Vector2.ZERO)
	if at_g != Vector2.ZERO:
		_spawn_blood_burst(at_g, maxi(1, int(e.max_hp / 4) if e.max_hp > 0 else 3), Vector2.ZERO, true)
		_spawn_gore_for_enemy(e, at_g)
	var sk: SkeletonEnemy = _skel_enemies.get(eid) as SkeletonEnemy
	if sk != null and is_instance_valid(sk):
		sk.queue_free()
	_skel_enemies.erase(eid)
	hit_fx_log.append({"eid": eid, "g": at_g, "lethal": true, "source": "instant"})
	if hit_fx_log.size() > 200:
		hit_fx_log.pop_front()


func _spawn_enemy_hit_fx(e, cell: int, amount: int, kind: String, lethal: bool) -> void:
	if e == null or not is_instance_valid(e):
		air_blood_skipped += 1
		return
	var en: EnemyInstance = e as EnemyInstance
	var eid: int = en.get_instance_id()
	if _visual_dead.has(eid):
		# 目标已在之前某一下的命中里死掉/炸开：这发哑火，不在空气里喷血
		air_blood_skipped += 1
		return
	var at_g: Vector2 = _enemy_hit_global(en)
	if at_g == Vector2.ZERO:
		air_blood_skipped += 1
		return
	if lethal:
		_visual_dead[eid] = true
		if _visual_dead.size() > 512:
			_visual_dead.clear()
			_visual_dead[eid] = true
	var sk: SkeletonEnemy = _skel_enemies.get(eid) as SkeletonEnemy
	if lethal:
		# v0.4.30：命中瞬间碎块爆炸，本体立刻消失（不播死亡动画）
		_spawn_damage_float(cell, amount, kind, at_g)
		if amount > 0:
			_play_pixelfx(PIXELFX_HIT_ID, at_g, PIXELFX_HIT_HEIGHT)
			_spawn_blood_burst(at_g, amount, Vector2.ZERO, true)
		_spawn_gore_for_enemy(en, at_g)
		if sk != null and is_instance_valid(sk):
			sk.queue_free()
		_skel_enemies.erase(eid)
		hit_fx_log.append({"eid": eid, "g": at_g, "lethal": true})
		if hit_fx_log.size() > 200:
			hit_fx_log.pop_front()
		return
	if amount <= 0:
		return
	if sk != null and is_instance_valid(sk) and not sk.is_dead:
		sk.play_hurt()
	_spawn_damage_float(cell, amount, kind, at_g)
	_play_pixelfx(PIXELFX_HIT_ID, at_g, PIXELFX_HIT_HEIGHT)
	var dir := Vector2.ZERO
	if _blood_shot_dir_active and _blood_spray_dir.length_squared() > 0.01:
		dir = _blood_spray_dir
	_spawn_blood_burst(at_g, amount, dir, false)
	hit_fx_log.append({"eid": eid, "g": at_g, "lethal": false})
	if hit_fx_log.size() > 200:
		hit_fx_log.pop_front()


func _on_enemy_damaged(cell: int, amount: int, kind: String = "") -> void:
	var e: EnemyInstance = state.last_damaged_enemy if state != null else null
	var lethal: bool = state.last_damage_lethal if state != null else false
	if _defer_hit_vfx:
		var ev := {"cell": cell, "amount": amount, "kind": kind}
		if e != null:
			ev["enemy"] = e
			ev["lethal"] = lethal
		_pending_hit_vfx.append(ev)
		return
	if e != null:
		_spawn_enemy_hit_fx(e, cell, amount, kind, lethal)
		return
	_play_enemy_hurt_visual(cell)
	_spawn_damage_float(cell, amount, kind)
	# 致死：血浆爆开（怪仍在场）；未死：普通飙血
	if _enemy_corpse_at_cell(cell):
		_spawn_blood_at_cell(cell, amount, true)
	else:
		_spawn_blood_at_cell(cell, amount, false)


func _on_player_damaged(amount: int, kind: String = "") -> void:
	## 抖玩家单位块（格 0）+ 飘字；凡实际掉血都飙血（含愤怒自伤等）。
	_spawn_damage_float(CombatConstants.PLAYER_CELL, amount, kind)
	_spawn_blood_at_cell(CombatConstants.PLAYER_CELL, amount, false)


func _enemy_corpse_at_cell(cell: int) -> bool:
	## 该格是否已有 hp<=0 尸体（尚未 flush）；用于致死血浆。
	if state == null:
		return false
	for e in state.enemies:
		if e != null and int(e.cell) == cell and not e.is_alive():
			return true
	return false


func _spawn_blood_at_cell(cell: int, amount: int, death_plasma: bool = false) -> void:
	## 统一飙血入口：任意实际扣血（子弹/DoT/惩罚）都走这里。
	## 有子弹射入窗口 → 朝子弹来源偏轴喷；否则（流血/燃烧/自伤等）四面八方。
	## 致死血浆强制四面八方爆开。
	if amount <= 0:
		return
	var at_g: Vector2 = _cell_unit_global_center(cell)
	if at_g == Vector2.ZERO:
		return
	var dir := Vector2.ZERO
	if (not death_plasma) and _blood_shot_dir_active and _blood_spray_dir.length_squared() > 0.01:
		dir = _blood_spray_dir
	_spawn_blood_burst(at_g, amount, dir, death_plasma)
	if death_plasma:
		_spawn_gore_for_cell(cell, at_g)


var _gore_layer: GoreLayer = null
var _gore_done: Dictionary = {}  # enemy instance id → true（每只只炸一次）


func _ensure_gore_layer() -> GoreLayer:
	if _gore_layer != null and is_instance_valid(_gore_layer):
		return _gore_layer
	_gore_layer = GoreLayer.new()
	_gore_layer.name = "GoreLayer"
	_gore_layer.z_index = Z_SHOT_VFX - 2
	add_child(_gore_layer)
	return _gore_layer


func _spawn_gore_for_enemy(e: EnemyInstance, at_g: Vector2) -> int:
	if e == null or not is_instance_valid(e):
		return 0
	var eid: int = e.get_instance_id()
	if _gore_done.has(eid):
		return 0
	_gore_done[eid] = true
	if _gore_done.size() > 256:
		_gore_done.clear()
		_gore_done[eid] = true
	var sk: SkeletonEnemy = _skel_enemies.get(eid) as SkeletonEnemy
	if sk == null or not is_instance_valid(sk):
		sk = (load("res://scenes/enemy/skeleton_enemy.tscn") as PackedScene).instantiate() as SkeletonEnemy
		sk.setup(int(e.def_id))
		var pcs0: Array = sk.gore_pieces()
		sk.free()
		return _ensure_gore_layer().spawn(pcs0, at_g, _board_ground_global_y(), _gore_bias())
	return _ensure_gore_layer().spawn(sk.gore_pieces(), at_g, _board_ground_global_y(), _gore_bias())


func _spawn_gore_for_cell(cell: int, at_g: Vector2) -> int:
	## v0.4.27 死亡瞬间：按动物外形飞出耳朵/爪子/尾巴/半个头/肉块（可爱乱飞，不写实）。
	if state == null:
		return 0
	for e in state.enemies:
		if e == null or int(e.cell) != cell or e.is_alive():
			continue
		var eid: int = e.get_instance_id()
		if _gore_done.has(eid):
			return 0
		_gore_done[eid] = true
		if _gore_done.size() > 256:
			_gore_done.clear()
			_gore_done[eid] = true
		var sk: SkeletonEnemy = _skel_enemies.get(eid) as SkeletonEnemy
		if sk == null or not is_instance_valid(sk):
			sk = (load("res://scenes/enemy/skeleton_enemy.tscn") as PackedScene).instantiate() as SkeletonEnemy
			sk.setup(int(e.def_id))
			var pcs0: Array = sk.gore_pieces()
			sk.free()
			return _ensure_gore_layer().spawn(pcs0, at_g, _board_ground_global_y(), _gore_bias())
		return _ensure_gore_layer().spawn(sk.gore_pieces(), at_g, _board_ground_global_y(), _gore_bias())
	return 0


func _gore_bias() -> Vector2:
	if _blood_shot_dir_active and _blood_spray_dir.length_squared() > 0.01:
		return -_blood_spray_dir
	return Vector2.ZERO


func _on_gold_gained(cell: int, amount: int) -> void:
	## 入账飘字（拾取或贪婪）。
	_spawn_damage_float(cell, amount, "金币")


func _ensure_pickup_layer() -> Control:
	if _pickup_layer != null and is_instance_valid(_pickup_layer):
		return _pickup_layer
	_pickup_layer = Control.new()
	_pickup_layer.name = "PickupLayer"
	_pickup_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pickup_layer.z_index = Z_PICKUP
	_pickup_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_pickup_layer)
	return _pickup_layer


func _player_pickup_global() -> Vector2:
	var anchor := player_status_anchor_global()
	if anchor != Vector2.ZERO:
		return anchor + Vector2(0, UNIT_H * 0.55)
	return _cell_unit_global_center(CombatConstants.PLAYER_CELL)


func _xp_target_global() -> Vector2:
	_ensure_xp_bar()
	if _xp_bar_root != null and is_instance_valid(_xp_bar_root):
		return _xp_bar_root.get_global_rect().get_center()
	return Vector2(size.x * 0.5, 36.0)


func _on_gold_drop_spawned(drop_id: int, cell: int, amount: int) -> void:
	## 金币爆出落地，再加速飞向玩家；碰到才入账。波次结束不删，战败可以丢。
	## v0.4.28 射击结算中：等子弹画面上打到那一格再爆金币。
	if amount <= 0:
		return
	if _defer_hit_vfx:
		_pending_hit_vfx.append({"cell": cell, "amount": amount, "gold_drop": drop_id})
		return
	_spawn_gold_drop_now(drop_id, cell, amount)


func _spawn_gold_drop_now(drop_id: int, cell: int, amount: int) -> void:
	if amount <= 0:
		return
	var layer := _ensure_pickup_layer()
	var origin := _cell_unit_global_center(cell)
	if origin == Vector2.ZERO and board_row != null and cell >= 0 and cell < board_row.get_child_count():
		origin = (board_row.get_child(cell) as Control).get_global_rect().get_center()
	var ground := _board_ground_global_y() - 16.0
	var n: int = maxi(amount, 1)
	var each := 1
	var remainder := amount
	for i in n:
		var worth := each
		if i == n - 1:
			worth = remainder
		else:
			remainder -= worth
		var coin = GoldCoinVfxScript.new()
		layer.add_child(coin)
		coin.setup(
			drop_id, worth, ground,
			origin + Vector2(randf_range(-10, 10), randf_range(-6, 6)),
			Callable(self, "_player_pickup_global"),
			Callable(self, "_on_coin_arrived")
		)


func _on_coin_arrived(drop_id: int, worth: int, at: Vector2) -> void:
	if state == null or state.phase == CombatState.Phase.LOST:
		return
	var got: int = state.collect_gold_piece(drop_id, worth, CombatConstants.PLAYER_CELL)
	if got <= 0:
		return
	_spawn_pickup_sparkle(at)


func _spawn_pickup_sparkle(at: Vector2) -> void:
	for i in 6:
		var p := ColorRect.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.z_index = Z_PICKUP + 1
		p.size = Vector2(4, 4)
		p.color = Color(1.0, 0.92, 0.45, 1.0)
		add_child(p)
		p.global_position = at
		var dest := at + Vector2.from_angle(TAU * float(i) / 6.0) * randf_range(10.0, 22.0)
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(p, "global_position", dest, 0.22)
		tw.tween_property(p, "modulate:a", 0.0, 0.22)
		tw.chain().tween_callback(p.queue_free)


func _on_xp_orb_spawned(cell: int, amount: int) -> void:
	## 经验已经入账（升级三选一不会等粒子）。这里只飞向经验条。
	if amount <= 0:
		return
	if _defer_hit_vfx:
		_pending_hit_vfx.append({"cell": cell, "amount": amount, "xp_orb": true})
		return
	_spawn_xp_orb_now(cell, amount)


func _spawn_xp_orb_now(cell: int, amount: int) -> void:
	if amount <= 0:
		return
	var layer := _ensure_pickup_layer()
	var origin := _cell_unit_global_center(cell)
	if origin == Vector2.ZERO:
		return
	var n: int = clampi(int(round(sqrt(float(amount)))), 4, 8)
	for _i in n:
		var orb = XpOrbVfxScript.new()
		layer.add_child(orb)
		orb.setup(origin + Vector2(randf_range(-12, 12), randf_range(-10, 8)), Callable(self, "_xp_target_global"))


func _spawn_damage_float(cell: int, amount: int, kind: String = "", at_g: Vector2 = Vector2.ZERO) -> void:
	## 从敌人格弹出 -N；状态伤（流血/燃烧/导电/汽油）带状态名。二次贝塞尔弧线上升并淡出。
	## v0.4.29：at_g 给定 = 从那只敌人身上弹（自由行走时敌人不在格中心）。
	if amount <= 0 or board_row == null:
		return
	if cell < 0 or cell >= board_row.get_child_count():
		return
	var panel: Control = board_row.get_child(cell) as Control
	if panel == null:
		return
	var anchor: Control = panel.get_node_or_null("UnitBody") as Control
	if anchor == null or not anchor.visible:
		anchor = panel
	var start_g: Vector2 = at_g if at_g != Vector2.ZERO else anchor.get_global_rect().get_center()
	start_g.x += randf_range(-28.0, 28.0)
	start_g.y += randf_range(-18.0, 10.0)
	var lab := Label.new()
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lab.z_index = Z_DMG_FLOAT
	if kind == "金币":
		lab.text = "+%d 金币" % amount
	elif kind == "":
		lab.text = "-%d" % amount
	else:
		lab.text = "%s\n-%d" % [kind, amount]
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font_sz: int = _float_font_size_for(amount, kind != "" and kind != "金币")
	lab.add_theme_font_size_override("font_size", font_sz)
	var col := Color(1.0, 0.42, 0.22)
	match kind:
		"流血":
			col = Color(0.95, 0.2, 0.28)
		"燃烧":
			col = Color(1.0, 0.55, 0.15)
		"导电":
			col = Color(0.95, 0.9, 0.25)
		"汽油":
			col = Color(0.75, 0.95, 0.35)
		"金币":
			col = Color(1.0, 0.84, 0.25)
	lab.add_theme_color_override("font_color", col)
	if kind != "金币":
		_shake_cell_for_damage(cell, amount)
	lab.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.02, 0.95))
	lab.add_theme_constant_override("outline_size", maxi(6, int(round(float(font_sz) * 0.14))))
	lab.modulate = Color(1, 1, 1, 1)
	add_child(lab)
	lab.reset_size()
	var half := lab.size * 0.5
	if half.x < 1.0:
		half = Vector2(18, 12)
	lab.global_position = start_g - half
	var drift_x := randf_range(-64.0, 64.0)
	if absf(drift_x) < 18.0:
		drift_x = 22.0 if randf() > 0.5 else -22.0
	var ctrl := start_g + Vector2(drift_x * 0.55, -DMG_FLOAT_RISE * 0.55)
	var end_g := start_g + Vector2(drift_x, -DMG_FLOAT_RISE)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_method(_damage_float_step.bind(lab, start_g, ctrl, end_g), 0.0, 1.0, DMG_FLOAT_DURATION).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lab, "modulate:a", 0.0, DMG_FLOAT_DURATION).set_delay(0.2)
	tw.chain().tween_callback(lab.queue_free)


func _float_font_size_for(amount: int, has_kind_label: bool) -> int:
	## 飘字整体加大；数值越高整体尺寸越大（曲线更明显）；带状态名略收一档。
	var a: float = float(maxi(amount, 1))
	# 用较陡曲线：小伤也明显变大，高伤更快顶到 MAX
	var t: float = clampf(pow((a - 1.0) / 16.0, 0.72), 0.0, 1.0)
	var base: int = int(round(lerpf(float(DMG_FLOAT_FONT_MIN), float(DMG_FLOAT_FONT_MAX), t)))
	if has_kind_label:
		base = maxi(DMG_FLOAT_FONT_MIN - 2, base - 6)
	return base


func _shake_cell_body(panel: Control) -> Control:
	## 抖单位占位块 UnitBody（不抖整块棋盘/地块）。
	var body: Control = panel.get_node_or_null("UnitBody") as Control
	if body == null:
		body = panel.get_node_or_null("VBox") as Control
	if body == null:
		body = panel
	return body


func _reset_cell_shake_offsets(body: Control) -> void:
	## 抖完必须回到贴地休息位；勿清 offset_*（会把无锚点 Panel 甩到 0,0）。
	if not is_instance_valid(body):
		return
	body.position = _unit_rest_position_for_cell(_body_cell_index(body))


func _shake_cell_for_damage(cell: int, amount: int) -> void:
	## 仅被击中的单位块抖动（怪或玩家）；振幅随伤害放大（小伤也明显）。不抖整盘。
	if board_row == null or amount <= 0:
		return
	if cell < 0 or cell >= board_row.get_child_count():
		return
	var panel: Control = board_row.get_child(cell) as Control
	if panel == null:
		return
	var body: Control = _shake_cell_body(panel)
	# 伤害曲线：小伤也有下限可见度，约 12 伤即接近最大
	var t: float = clampf(0.22 + float(amount) / 14.0, 0.22, 1.0)
	var amp: float = lerpf(SHAKE_MIN_PX, SHAKE_MAX_PX, t)
	if _cell_shake_tweens.has(cell):
		var old_tw: Tween = _cell_shake_tweens[cell] as Tween
		if old_tw != null:
			old_tw.kill()
	_reset_cell_shake_offsets(body)
	var tw := create_tween()
	_cell_shake_tweens[cell] = tw
	tw.finished.connect(func():
		_cell_shake_tweens.erase(cell)
		_reset_cell_shake_offsets(body)
	)
	var steps := 7
	for i in steps:
		var fall: float = 1.0 - float(i) / float(steps)
		var ox := randf_range(-amp, amp) * fall
		# 纵向振幅收一点，且不把底边抖到地面线以下太多
		var oy := randf_range(-amp * 0.45, amp * 0.25) * fall
		tw.tween_callback(_apply_cell_offsets.bind(body, ox, oy))
		tw.tween_interval(SHAKE_DURATION / float(steps))
	tw.tween_callback(_reset_cell_shake_offsets.bind(body))


func _apply_cell_offsets(body: Control, ox: float, oy: float) -> void:
	if not is_instance_valid(body):
		return
	body.position = _unit_rest_position_for_cell(_body_cell_index(body)) + Vector2(ox, oy)


func _damage_float_step(t: float, lab: Label, start_g: Vector2, ctrl: Vector2, end_g: Vector2) -> void:
	if not is_instance_valid(lab):
		return
	var u := 1.0 - t
	var p := u * u * start_g + 2.0 * u * t * ctrl + t * t * end_g
	var h := lab.size * 0.5
	if h.x < 1.0:
		h = Vector2(18, 12)
	lab.global_position = p - h


func _build_rush_shop_panel() -> void:
	if _shop_panel != null:
		return
	_shop_panel = PanelContainer.new()
	_shop_panel.name = "RushShopPanel"
	_shop_panel.visible = false
	_shop_panel.z_index = Z_MODAL_PANEL
	_shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	_shop_panel.offset_left = -380.0
	_shop_panel.offset_top = -300.0
	_shop_panel.offset_right = 380.0
	_shop_panel.offset_bottom = 300.0
	_shop_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.PANEL_MODAL, 1.0, 8, 14))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 4)
	margin.add_theme_constant_override("margin_right", 4)
	margin.add_theme_constant_override("margin_top", 2)
	margin.add_theme_constant_override("margin_bottom", 2)
	_shop_panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)
	_shop_title = Label.new()
	_shop_title.text = "rush! 商店"
	_shop_title.add_theme_font_size_override("font_size", 22)
	UiStyle.apply_label(_shop_title, COL_REWARD_TITLE, true)
	root.add_child(_shop_title)
	_shop_gold_label = Label.new()
	_shop_gold_label.add_theme_color_override("font_color", COL_GOLD)
	root.add_child(_shop_gold_label)
	_shop_hint = Label.new()
	_shop_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_shop_hint, COL_REWARD_HINT, true)
	root.add_child(_shop_hint)
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	root.add_child(cols)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 6)
	cols.add_child(left)
	var stock_title := Label.new()
	stock_title.text = "库存"
	left.add_child(stock_title)
	var stock_scroll := ScrollContainer.new()
	stock_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stock_scroll.custom_minimum_size = Vector2(0, 220)
	left.add_child(stock_scroll)
	_shop_stock = VBoxContainer.new()
	_shop_stock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stock_scroll.add_child(_shop_stock)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 6)
	cols.add_child(right)
	var bag_title := Label.new()
	bag_title.text = "袋内可删"
	right.add_child(bag_title)
	var bag_scroll := ScrollContainer.new()
	bag_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bag_scroll.custom_minimum_size = Vector2(0, 220)
	right.add_child(bag_scroll)
	_shop_bag_list = VBoxContainer.new()
	_shop_bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bag_scroll.add_child(_shop_bag_list)
	_shop_msg = Label.new()
	_shop_msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shop_msg.add_theme_color_override("font_color", Color(0.85, 0.9, 1.0))
	root.add_child(_shop_msg)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	root.add_child(actions)
	_btn_shop_reroll = Button.new()
	_btn_shop_reroll.custom_minimum_size = Vector2(220, 40)
	_btn_shop_reroll.pressed.connect(_on_rush_shop_reroll)
	_style_reward_action_button(_btn_shop_reroll)
	actions.add_child(_btn_shop_reroll)
	_btn_shop_leave = Button.new()
	_btn_shop_leave.text = "离开商店"
	_btn_shop_leave.custom_minimum_size = Vector2(220, 40)
	_btn_shop_leave.pressed.connect(_on_rush_shop_leave)
	_style_reward_action_button(_btn_shop_leave)
	actions.add_child(_btn_shop_leave)
	add_child(_shop_panel)


func _open_rush_shop() -> void:
	## v0.4.0：地图商店碰到玩家后打开（复用旧 ShopState；货架池稍后重做）。
	## v0.4.72：须等走进门口之后才开界面；进店过程中不开。
	if state == null:
		return
	if _shop_open:
		return
	if state.shop_house_seq == CombatState.SHOP_HOUSE_APPROACH:
		return
	if state.shop_house_seq == CombatState.SHOP_HOUSE_EXITING:
		return
	if _shop_panel == null:
		_build_rush_shop_panel()
	_set_reward_open(false)
	_dev_open = false
	dev_panel.visible = false
	_hide_ammo_detail()
	var seed_v: int = int(state.elapsed_sec) * 9973 + state.gold * 13 + 17 + state.shop_spawn_count * 131
	_shop_temps.clear()
	state._sync_temp_arrays()
	for i in state.bag.size():
		_shop_temps.append(state.bag_temp[i] if i < state.bag_temp.size() else 0.0)
	_shop_disc_temps.clear()
	for i in state.discard.size():
		_shop_disc_temps.append(state.discard_temp[i] if i < state.discard_temp.size() else 0.0)
	var cap := 0 if state.sandbox_mode else CombatConstants.OWNED_AMMO_CAP
	var held := maxi(0, state.owned_live_ammo_count() - state.bag.size())
	_shop.begin(state.gold, state.bag.duplicate(), state.shop_spawn_count, seed_v, state.discard.duplicate(), held, cap)
	_clear_player_pause_ui()
	_shop_open = true
	state.shop_hold = true
	_shop_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	if dimmer != null:
		dimmer.process_mode = Node.PROCESS_MODE_ALWAYS
	_shop_panel.visible = true
	if is_inside_tree():
		get_tree().paused = true
	state.acknowledge_shop_touch()
	_refresh_rush_shop_panel()
	_update_dimmer()


func _refresh_rush_shop_panel() -> void:
	if _shop_panel == null or not _shop.open:
		return
	_shop_title.text = "闯关商店" if state != null and state.campaign_mode else "地图商店"
	_shop_gold_label.text = "金币 %d" % _shop.gold
	_shop_hint.text = "购买：单价 %d 金/发。重随：免费 %d 次，之后每次 %d 金。移除：本店递增（%d、再 +%d…），离店重置；罪孽弹药不可去除。" % [
		ShopConstants.AMMO_PRICE,
		ShopConstants.FREE_REROLLS,
		ShopConstants.REROLL_COST,
		ShopConstants.REMOVE_BASE_COST,
		ShopConstants.REMOVE_COST_STEP,
	]
	var rc: int = _shop.reroll_cost_now()
	if rc <= 0:
		_btn_shop_reroll.text = "重随库存（免费剩余 %d）" % _shop.free_rerolls_left
	else:
		_btn_shop_reroll.text = "重随库存（%d 金）" % rc
	_btn_shop_reroll.disabled = not _shop.can_reroll()
	_shop_msg.text = _shop.last_message
	_refresh_rush_shop_stock()
	_refresh_rush_shop_bag()


func _refresh_rush_shop_stock() -> void:
	for c in _shop_stock.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "库存（随机）"
	_shop_stock.add_child(title)
	for i in _shop.stock.size():
		var ammo_id: int = _shop.stock[i]
		var def: Dictionary = DataRegistry.get_ammo(ammo_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		row.add_child(make_ammo_chip(ammo_id))
		var info := Label.new()
		var price: int = _shop.ammo_price(ammo_id)
		if _shop.sold[i]:
			info.text = "%s · 已售出" % str(def.get("name", ammo_id))
			info.add_theme_color_override("font_color", Color(0.55, 0.55, 0.6))
		else:
			info.text = "%s · %d 金" % [str(def.get("name", ammo_id)), price]
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var btn := Button.new()
		btn.text = "购买"
		btn.custom_minimum_size = Vector2(88, 36)
		btn.disabled = not _shop.can_buy(i)
		if btn.disabled and not _shop.sold[i] and state != null and not state.can_gain_ammo(1):
			btn.tooltip_text = state.ammo_full_hint()
		var idx := i
		btn.pressed.connect(func(): _on_rush_shop_buy(idx))
		row.add_child(btn)
		_shop_stock.add_child(row)


func _refresh_rush_shop_bag() -> void:
	## v0.4.29：袋内 + 弃牌堆一起列出，各自一行、各自删（删哪堆就从哪堆扣）。
	for c in _shop_bag_list.get_children():
		c.queue_free()
	var title := Label.new()
	title.name = "ShopRemoveTitle"
	title.text = "可删（袋内 + 弃牌堆 · 下次移除 %d 金 · 本店已删 %d 次）· 袋 %d 发 · 弃 %d 发" % [
		_shop.next_remove_cost(), _shop.removes_done, _shop.bag.size(), _shop.discard.size()
	]
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shop_bag_list.add_child(title)
	if _shop.bag.is_empty() and _shop.discard.is_empty():
		var empty := Label.new()
		empty.text = "（空）"
		_shop_bag_list.add_child(empty)
		return
	for pile in ["bag", "discard"]:
		var arr: Array[int] = _shop.pile_array(pile)
		if arr.is_empty():
			continue
		var counts: Dictionary = {}
		var order: Array = []
		for ammo_id in arr:
			var idv: int = int(ammo_id)
			if not counts.has(idv):
				order.append(idv)
				counts[idv] = 0
			counts[idv] = int(counts[idv]) + 1
		for ammo_id in order:
			var def: Dictionary = DataRegistry.get_ammo(int(ammo_id))
			var row := HBoxContainer.new()
			row.name = "RemoveRow_%s_%d" % [pile, int(ammo_id)]
			row.add_theme_constant_override("separation", 8)
			row.add_child(make_ammo_chip(int(ammo_id)))
			var info := Label.new()
			info.text = "[%s] %s ×%d" % ["袋" if pile == "bag" else "弃", str(def.get("name", ammo_id)), int(counts[ammo_id])]
			if pile == "discard":
				info.add_theme_color_override("font_color", Color(0.78, 0.8, 0.88))
			info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(info)
			var btn := Button.new()
			var aid: int = int(ammo_id)
			var idx := arr.find(aid)
			var pl: String = pile
			if DataRegistry.is_sin_ammo(aid):
				btn.text = "不可去除"
				btn.disabled = true
			else:
				btn.text = "移除 %d 金" % _shop.next_remove_cost()
				btn.disabled = not _shop.can_remove_from(pl, idx)
				btn.pressed.connect(func(): _on_rush_shop_remove(aid, pl))
			btn.custom_minimum_size = Vector2(120, 36)
			row.add_child(btn)
			_shop_bag_list.add_child(row)


func shop_remove_rows() -> Array:
	## 测试/演示：当前商店删除列表 [{pile, id, count}]。
	var out: Array = []
	if _shop_bag_list == null:
		return out
	for row in _shop_bag_list.get_children():
		if row.is_queued_for_deletion() or not str(row.name).begins_with("RemoveRow_"):
			continue
		var parts: PackedStringArray = str(row.name).split("_")
		out.append({"pile": parts[1], "id": int(parts[2])})
	return out


func _on_rush_shop_buy(slot: int) -> void:
	if _shop.buy(slot):
		_shop_temps.append(0.0)
		_refresh_rush_shop_panel()


func _on_rush_shop_remove(ammo_id: int, pile: String = "bag") -> void:
	var arr: Array[int] = _shop.pile_array(pile)
	var idx := arr.find(ammo_id)
	if idx < 0:
		return
	if _shop.remove_from(pile, idx):
		var temps: Array = _shop_disc_temps if pile == "discard" else _shop_temps
		if idx < temps.size():
			temps.remove_at(idx)
		_refresh_rush_shop_panel()


func _on_rush_shop_reroll() -> void:
	if _shop.reroll():
		_refresh_rush_shop_panel()


func _on_rush_shop_leave() -> void:
	if not _shop.open:
		return
	var payload: Dictionary = _shop.end_session()
	if is_inside_tree() and get_tree().paused:
		get_tree().paused = false
	if state != null:
		state.shop_hold = false
		state.apply_shop_session(
			payload.get("bag", []), _shop_temps, int(payload.get("gold", state.gold)),
			payload.get("discard", []), _shop_disc_temps
		)
		if state.campaign_mode:
			state.campaign_on_shop_left()
		else:
			state.conclude_shop_visit()
	_shop_temps.clear()
	_shop_disc_temps.clear()
	_shop_open = false
	if dimmer != null and not _reward_open:
		dimmer.process_mode = Node.PROCESS_MODE_INHERIT
	if _shop_panel != null:
		_shop_panel.visible = false
	_update_dimmer()
	_refresh()


func _apply_light_button_font(btn: Button) -> void:
	btn.add_theme_color_override("font_color", COL_REWARD_BTN)
	btn.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0))
	btn.add_theme_color_override("font_pressed_color", Color(0.95, 0.96, 1.0))
	btn.add_theme_color_override("font_focus_color", COL_REWARD_BTN)
	btn.add_theme_color_override("font_disabled_color", Color(0.78, 0.8, 0.85, 0.85))


func _style_reward_action_button(btn: Button) -> void:
	UiStyle.apply_text_button(btn)


func reward_choice_buttons() -> Array:
	## 三选一方格里的可点按钮（格子可能包在比例容器里）。
	var out: Array = []
	if reward_choices == null:
		return out
	for c in reward_choices.get_children():
		var btn: Button = c as Button
		if btn == null:
			btn = c.find_child("ChoiceButton", true, false) as Button
		if btn != null:
			out.append(btn)
	return out


func _reward_italic_ui_font() -> Font:
	if _reward_italic_font != null:
		return _reward_italic_font
	var base: Font = get_theme_default_font()
	var fv := FontVariation.new()
	fv.base_font = base
	# 伪斜体：UI 字库没有独立斜体字重，用剪切让游戏内描述做成斜体。
	fv.variation_transform = Transform2D(Vector2(1.0, 0.22), Vector2(0.0, 1.0), Vector2.ZERO)
	_reward_italic_font = fv
	return fv


func _on_reward_bullet_draw(ci: Control) -> void:
	if ci == null:
		return
	var h := 56.0
	var pos: Vector2 = ci.size * 0.5
	var fill: Color = ci.get_meta("fill", Color(0.85, 0.85, 0.88))
	BagPhysicsBox.stamp_bag_bullet(ci, pos, h, 0.0, fill)
	var glyph: String = str(ci.get_meta("glyph", ""))
	var font: Font = get_theme_default_font()
	if glyph.is_empty() or font == null:
		return
	var fg: Color = ci.get_meta("fg", Color(0.1, 0.1, 0.1))
	var fsize: int = BagPhysicsBox.label_font_size_for_height(h)
	var ts: Vector2 = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
	var text_pos := Vector2(-ts.x * 0.5, -ts.y * 0.5 + font.get_ascent(fsize))
	ci.draw_set_transform(pos, 0.0, Vector2.ONE)
	var oc := Color(0.08, 0.08, 0.1, 0.7) if fg.r + fg.g + fg.b > 1.6 else Color(1, 1, 1, 0.35)
	ci.draw_string_outline(font, text_pos, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 2, oc)
	ci.draw_string(font, text_pos, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fg)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _add_reward_choice_cell(ammo_id: int, index: int, disabled: bool) -> void:
	## 左中右正方形格子：中间画子弹，下面基础伤害，再换行斜体游戏内描述（完整可换行，不省略号截断）。
	var colors := _ammo_colors(ammo_id)
	var wrap := AspectRatioContainer.new()
	wrap.name = "RewardChoice_%d" % index
	wrap.ratio = 1.0
	wrap.stretch_mode = AspectRatioContainer.STRETCH_WIDTH_CONTROLS_HEIGHT
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	wrap.custom_minimum_size = Vector2(200, 200)
	var btn := Button.new()
	btn.name = "ChoiceButton"
	btn.clip_contents = false
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_style_reward_choice_button(btn, colors["bg"])
	if disabled:
		btn.disabled = true
		if state != null:
			btn.tooltip_text = state.ammo_full_hint()
	var idx := index
	btn.pressed.connect(func(): _on_reward_pick(idx))
	var margin := MarginContainer.new()
	margin.name = "ChoiceMargin"
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	var col := VBoxContainer.new()
	col.name = "ChoiceCol"
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 6)
	var ball := Control.new()
	ball.name = "RewardBullet"
	ball.custom_minimum_size = Vector2(64, 64)
	ball.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ball.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ball.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ball.set_meta("ammo_id", ammo_id)
	ball.set_meta("fill", colors.get("bg", Color(0.85, 0.85, 0.88)))
	ball.set_meta("fg", colors.get("fg", Color(0.1, 0.1, 0.1)))
	ball.set_meta("glyph", _ammo_bag_glyph(ammo_id))
	ball.draw.connect(_on_reward_bullet_draw.bind(ball))
	var dmg := Label.new()
	dmg.name = "RewardDamage"
	dmg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dmg.autowrap_mode = TextServer.AUTOWRAP_OFF
	dmg.clip_text = false
	dmg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dmg.text = DataRegistry.format_ammo_base_damage_line(ammo_id)
	dmg.add_theme_font_size_override("font_size", 15)
	dmg.add_theme_color_override("font_color", Color(0.95, 0.93, 0.88))
	var desc := Label.new()
	desc.name = "RewardDesc"
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	desc.clip_text = false
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var game_desc: String = DataRegistry.ammo_game_description(ammo_id)
	desc.text = game_desc if not game_desc.is_empty() else DataRegistry.DEFAULT_AMMO_GAME_DESCRIPTION
	desc.add_theme_font_size_override("font_size", 13)
	desc.add_theme_font_override("font", _reward_italic_ui_font())
	desc.add_theme_color_override("font_color", Color(0.88, 0.90, 0.93))
	desc.set_meta("reward_desc_italic", true)
	col.add_child(ball)
	col.add_child(dmg)
	col.add_child(desc)
	margin.add_child(col)
	btn.add_child(margin)
	wrap.add_child(btn)
	reward_choices.add_child(wrap)


func _style_reward_choice_button(btn: Button, ammo_bg: Color) -> void:
	_apply_light_button_font(btn)
	# 深色底上用近白字；弹药色只做底色染色，避免沿用深色 fg 导致看不清
	var base := Color(
		clampf(ammo_bg.r * 0.35 + 0.12, 0.0, 1.0),
		clampf(ammo_bg.g * 0.35 + 0.12, 0.0, 1.0),
		clampf(ammo_bg.b * 0.35 + 0.14, 0.0, 1.0),
		1.0
	)
	var normal := StyleBoxFlat.new()
	normal.bg_color = base
	normal.set_border_width_all(2)
	normal.border_color = Color(
		clampf(ammo_bg.r * 0.55 + 0.35, 0.0, 1.0),
		clampf(ammo_bg.g * 0.55 + 0.35, 0.0, 1.0),
		clampf(ammo_bg.b * 0.55 + 0.4, 0.0, 1.0),
		1.0
	)
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 12
	normal.content_margin_right = 12
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := normal.duplicate()
	hover.bg_color = Color(
		clampf(base.r + 0.1, 0.0, 1.0),
		clampf(base.g + 0.1, 0.0, 1.0),
		clampf(base.b + 0.12, 0.0, 1.0),
		1.0
	)
	var pressed := normal.duplicate()
	pressed.bg_color = Color(
		clampf(base.r - 0.04, 0.0, 1.0),
		clampf(base.g - 0.04, 0.0, 1.0),
		clampf(base.b - 0.04, 0.0, 1.0),
		1.0
	)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)


func _on_reward_pick(index: int) -> void:
	if state != null and state.campaign_offer_pending:
		if state.campaign_pick_opening(index):
			_set_reward_open(false)
			_refresh()
		return
	if state.pick_reward_ammo(index):
		_after_levelup_reward_choice()


func _on_reward_skip() -> void:
	if state != null and state.campaign_offer_pending:
		return
	if state.skip_reward_for_gold():
		_after_levelup_reward_choice()


func _after_levelup_reward_choice() -> void:
	## v0.3.8：还有排队的升级 → 换新三选一；否则关面板继续战斗。
	if state.reward_pending:
		_refresh_reward_panel()
	else:
		_set_reward_open(false)
	_refresh()


func _bag_inventory_fingerprint(inv: Dictionary) -> String:
	var keys: Array = inv.keys()
	keys.sort()
	var parts: PackedStringArray = PackedStringArray()
	for k in keys:
		var e: Dictionary = inv[k]
		parts.append("%s:%s/%s/%s" % [
			str(k), str(e.get("bag", 0)), str(e.get("mag", 0)), str(e.get("discard", 0))
		])
	return "%s|g%d|t%d" % ["|".join(parts), state.gold, state.count_temporary_in_bag()]



func _hand_physics_pile_active() -> bool:
	return _bag_physics != null and is_instance_valid(_bag_physics) and _bag_physics.catch_body_count() > 0


func _reconcile_hand_catch_bodies() -> void:
	if _bag_physics == null or not is_instance_valid(_bag_physics) or state == null:
		return
	state._sync_hand_arrays()
	var live := {}
	for uid in state.hand_uid:
		live[int(uid)] = true
	_bag_physics.remove_catch_bodies_not_in(live)
	if _bag_physics.catch_body_count() > 0:
		_apply_hand_catcher()
		_bag_physics.clip_contents = false
		_bag_physics.z_index = 40


func _hand_index_at_catch_body(global_pos: Vector2) -> int:
	if not _hand_physics_pile_active() or state == null:
		return -1
	var rec: Dictionary = _bag_physics.catch_body_at_global(global_pos)
	if rec.is_empty():
		return -1
	var uid: int = int(rec.get("hand_uid", -1))
	state._sync_hand_arrays()
	for i in state.hand_uid.size():
		if int(state.hand_uid[i]) == uid:
			return i
	return -1


func _hold_hand_catch_for_drag(hand_index: int) -> void:
	if not _hand_physics_pile_active() or state == null:
		return
	if hand_index < 0 or hand_index >= state.hand_uid.size():
		return
	_bag_physics.set_catch_body_held(int(state.hand_uid[hand_index]), true)


func _release_or_drop_held_catch(global_pos: Vector2) -> void:
	if _bag_physics == null or not is_instance_valid(_bag_physics):
		return
	# 已装进膛或退回袋的先收掉，免得闪一下；仍在手里的放回落点继续受重力。
	state._sync_hand_arrays()
	var live := {}
	for uid in state.hand_uid:
		live[int(uid)] = true
	_bag_physics.remove_catch_bodies_not_in(live)
	_bag_physics.drop_held_catch_bodies_at_global(global_pos)
	_apply_hand_catcher()


func _refresh_hand_list() -> void:
	if _dump_pouring or _hand_physics_pile_active():
		# 倒出中以及倒完后：手区由物理球显示，不建会重排、也没有重力的卡片。
		_reconcile_hand_catch_bodies()
		if hand_header_label != null and state != null:
			hand_header_label.text = "手 · %d/%d" % [state.hand.size(), CombatConstants.HAND_SIZE]
		for p in _hand_slot_panels:
			if is_instance_valid(p):
				p.visible = false
		return
	## 刷新「手」区：子弹随机散落，不整齐排列。倒出落地的位置保持不变。
	if hand_slots == null or state == null:
		return
	if hand_header_label != null:
		hand_header_label.text = "手 · %d/%d" % [state.hand.size(), CombatConstants.HAND_SIZE]
	state._sync_hand_arrays()
	var prev_sig := _hand_scatter_sig
	_ensure_hand_scatter_positions(state.hand.size())
	var same: bool = prev_sig == _hand_scatter_sig and prev_sig != ""
	if same and _hand_slot_panels.size() == state.hand.size():
		var all_ok := true
		for p in _hand_slot_panels:
			if p == null or not is_instance_valid(p):
				all_ok = false
				break
		if all_ok:
			_layout_hand_scatter()
			return
	for c in hand_slots.get_children():
		c.queue_free()
	_hand_slot_panels.clear()
	for i in state.hand.size():
		var panel := _make_hand_ball_panel(i, int(state.hand[i]))
		hand_slots.add_child(panel)
		_hand_slot_panels.append(panel)
	# 空手也可接收拖入：整块区域可点（不建占位格）
	hand_slots.mouse_filter = Control.MOUSE_FILTER_STOP
	if not hand_slots.gui_input.is_connected(_on_hand_area_gui_input):
		hand_slots.gui_input.connect(_on_hand_area_gui_input)
	if not hand_slots.resized.is_connected(_layout_hand_scatter):
		hand_slots.resized.connect(_layout_hand_scatter)
	# 已有落点时立刻摆上，避免等一帧闪到别的位置
	_layout_hand_scatter()
	call_deferred("_layout_hand_scatter")


func _hand_bullet_wh(h: float) -> Vector2:
	var hh := maxf(h, 8.0)
	return Vector2(hh + 2.0, hh + 2.0)


func _make_hand_ball_panel(hand_index: int, aid: int) -> Control:
	## 手里用和袋里同一套外形、单色、字始终正向；弹仓仍是圆。
	var panel := HandBulletView.new()
	panel.name = "HandBall%d" % hand_index
	var h: float = _hand_ball_px if _hand_ball_px > 8.0 else HAND_BALL_SIZE
	var sz: Vector2 = _hand_bullet_wh(h)
	panel.custom_minimum_size = sz
	panel.size = sz
	var is_temp: bool = state != null and state.is_hand_index_temporary(hand_index)
	panel.setup(aid, _ammo_colors(aid), _ammo_bag_glyph(aid), is_temp)
	panel.gui_input.connect(_on_hand_slot_gui_input.bind(hand_index))
	return panel


func _ensure_hand_scatter_positions(n: int) -> void:
	## 只记录当前手序签名。位置按 hand_uid 保留；不要因为少了一发就整手重撒。
	state._sync_hand_arrays()
	var ids := PackedStringArray()
	for i in n:
		var uid := int(state.hand_uid[i]) if i < state.hand_uid.size() else i
		ids.append("%d:%d" % [uid, int(state.hand[i])])
	_hand_scatter_sig = "%d|%s" % [n, "|".join(ids)]
	_hand_scatter_multi = _hand_scatter_sig


func _hand_grid_capacity(avail: Vector2, h: float) -> int:
	var wh := _hand_bullet_wh(h)
	if wh.x <= 0.5 or wh.y <= 0.5:
		return 9999
	return int(floor(avail.x / wh.x)) * int(floor(avail.y / wh.y))


func _largest_hand_ball(avail: Vector2, n: int) -> float:
	var hi := minf(HAND_BALL_SIZE, avail.y)
	hi = minf(hi, maxf(8.0, (avail.x - 2.0) / maxf(1.0, 0.1)))
	if n <= 1:
		return hi
	if _hand_grid_capacity(avail, hi) >= n:
		return hi
	var lo := 8.0
	if _hand_grid_capacity(avail, lo) < n:
		var cols: int = maxi(1, int(ceil(sqrt(float(n) * avail.x / maxf(avail.y * 1.0, 1.0)))))
		var rows: int = maxi(1, int(ceil(float(n) / float(cols))))
		var max_w: float = avail.x / float(cols)
		return maxf(4.0, minf((max_w - 2.0) / maxf(1.0, 0.1), avail.y / float(rows)))
	var best := lo
	for _i in 18:
		var mid := (lo + hi) * 0.5
		if _hand_grid_capacity(avail, mid) >= n:
			best = mid
			lo = mid
		else:
			hi = mid
	return best


func _compute_hand_scatter(n: int, area: Vector2, seed: int) -> Dictionary:
	## Shuffled cells plus jitter: random, inside the area, slim shapes never overlap.
	var pad := 3.0
	var avail := Vector2(maxf(area.x - pad * 2.0, 4.0), maxf(area.y - pad * 2.0, 4.0))
	if n <= 0:
		return {"ball": HAND_BALL_SIZE, "points": []}
	var fitted := _largest_hand_ball(avail, n)
	var ball := fitted
	var guard := 0
	while guard < 14 and ball > maxf(16.0, fitted * 0.72):
		var wh0: Vector2 = _hand_bullet_wh(ball)
		var cols0 := int(floor(avail.x / maxf(wh0.x, 1.0)))
		var rows0 := int(floor(avail.y / maxf(wh0.y, 1.0)))
		var spare := cols0 * rows0 - n
		var slack_x := avail.x / float(maxi(cols0, 1)) - wh0.x
		var slack_y := avail.y / float(maxi(rows0, 1)) - wh0.y
		if spare >= 1 or (slack_x >= 6.0 and slack_y >= 4.0):
			break
		ball = maxf(16.0, ball - 2.0)
		guard += 1
	if _hand_grid_capacity(avail, ball) < n:
		ball = fitted
	var wh: Vector2 = _hand_bullet_wh(ball)
	var cols := maxi(1, int(floor(avail.x / maxf(wh.x, 1.0))))
	var rows := maxi(1, int(floor(avail.y / maxf(wh.y, 1.0))))
	if cols * rows < n:
		cols = n
		rows = 1
	var cell_w := avail.x / float(cols)
	var cell_h := avail.y / float(rows)
	if cell_h < ball:
		ball = cell_h
		wh = _hand_bullet_wh(ball)
	if wh.x > cell_w:
		ball = maxf(8.0, (cell_w - 2.0) / maxf(1.0, 0.1))
		wh = _hand_bullet_wh(ball)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(seed) & 0x7fffffff
	var slots: Array[Vector2i] = []
	for r in rows:
		for c in cols:
			slots.append(Vector2i(c, r))
	for i in range(slots.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := slots[i]
		slots[i] = slots[j]
		slots[j] = tmp
	var pts: Array = []
	for i in n:
		var s: Vector2i = slots[i]
		var slack_x2 := maxf(cell_w - wh.x, 0.0)
		var slack_y2 := maxf(cell_h - wh.y, 0.0)
		var x := pad + float(s.x) * cell_w + rng.randf() * slack_x2
		var y := pad + float(s.y) * cell_h + rng.randf() * slack_y2
		x = clampf(x, pad, pad + avail.x - wh.x)
		y = clampf(y, pad, pad + avail.y - wh.y)
		pts.append(Vector2(x, y))
	return {"ball": ball, "points": pts}


func _layout_hand_scatter() -> void:
	if hand_slots == null or not is_instance_valid(hand_slots):
		return
	var n: int = _hand_slot_panels.size()
	var area: Vector2 = hand_slots.size
	if area.x < 8.0 or area.y < 8.0:
		area = hand_slots.get_rect().size
	if area.x < 8.0 or area.y < 8.0:
		return
	state._sync_hand_arrays()
	var uids: Array[int] = []
	var known := 0
	for i in n:
		var uid := int(state.hand_uid[i]) if i < state.hand_uid.size() else i
		uids.append(uid)
		if _hand_pos_by_uid.has(uid):
			known += 1
	# 倒出（dirty）或这一手全是新子弹才整手重撒。
	# 拖走一发 / 仓弹回到手：旧坐标不动。手区变小到装不下时才重排，避免画出界。
	var overflow := false
	if known > 0 and not _hand_scatter_dirty and not _hand_from_pour:
		for uid_k in uids:
			if not _hand_pos_by_uid.has(uid_k):
				continue
			var pp: Vector2 = _hand_pos_by_uid[uid_k]
			var box: Vector2 = _hand_bullet_wh(_hand_ball_px)
			if pp.x < -1.0 or pp.y < -1.0 or pp.x + box.x > area.x + 1.0 or pp.y + box.y > area.y + 1.0:
				overflow = true
				break
	var full := (_hand_scatter_dirty or known == 0 or overflow) and not _hand_from_pour
	if full:
		var seed_src := ""
		for uid in uids:
			seed_src += "%d|" % uid
		var packed: Dictionary = _compute_hand_scatter(n, area, hash(seed_src if seed_src != "" else str(n)))
		_hand_ball_px = float(packed["ball"])
		var pts: Array = packed["points"]
		_hand_pos_by_uid.clear()
		for i in n:
			_hand_pos_by_uid[uids[i]] = pts[i]
		_hand_scatter_dirty = false
		_hand_layout_area = area
	else:
		for i in n:
			var uid2: int = uids[i]
			if _hand_pos_by_uid.has(uid2):
				continue
			var taken: Array = []
			for uid3 in uids:
				if _hand_pos_by_uid.has(uid3):
					taken.append(_hand_pos_by_uid[uid3])
			_hand_pos_by_uid[uid2] = _find_free_hand_spot(area, _hand_ball_px, taken, uid2)
		var keep := {}
		for uid4 in uids:
			keep[uid4] = _hand_pos_by_uid[uid4]
		_hand_pos_by_uid = keep
	_hand_scatter_positions.clear()
	var ball := _hand_ball_px
	for i in n:
		var panel: Control = _hand_slot_panels[i]
		var pos: Vector2 = _hand_pos_by_uid[uids[i]]
		_hand_scatter_positions.append(pos)
		if panel == null or not is_instance_valid(panel):
			continue
		var psz: Vector2 = _hand_bullet_wh(ball)
		panel.custom_minimum_size = psz
		panel.size = psz
		panel.position = pos
		if panel is HandBulletView:
			panel.queue_redraw()


func _hand_spot_overlaps(p: Vector2, taken: Array, h: float) -> bool:
	var wh := _hand_bullet_wh(h)
	var gap := 0.75
	var ra := Rect2(p, wh).grow(-gap * 0.5)
	for q in taken:
		if ra.intersects(Rect2(q as Vector2, wh).grow(-gap * 0.5)):
			return true
	return false


func _find_free_hand_spot(area: Vector2, h: float, taken: Array, salt: int) -> Vector2:
	## 在现有子弹不动的前提下，找一个落在手区内且不重叠的左上角。
	var pad := 3.0
	var avail := Vector2(maxf(area.x - pad * 2.0, 4.0), maxf(area.y - pad * 2.0, 4.0))
	var h_use := minf(maxf(h, 4.0), avail.y)
	var wh := _hand_bullet_wh(h_use)
	if wh.x > avail.x:
		h_use = maxf(8.0, (avail.x - 2.0) / maxf(1.0, 0.1))
		wh = _hand_bullet_wh(h_use)
	var cols := maxi(1, int(floor(avail.x / maxf(wh.x, 1.0))))
	var rows := maxi(1, int(floor(avail.y / maxf(wh.y, 1.0))))
	if cols * rows < taken.size() + 1:
		cols = maxi(cols, int(ceil(sqrt(float(taken.size() + 1)))))
		rows = maxi(1, int(ceil(float(taken.size() + 1) / float(cols))))
	var cell_w := avail.x / float(cols)
	var cell_h := avail.y / float(rows)
	if cell_h < h_use:
		h_use = cell_h
		wh = _hand_bullet_wh(h_use)
	if wh.x > cell_w:
		h_use = maxf(8.0, (cell_w - 2.0) / maxf(1.0, 0.1))
		wh = _hand_bullet_wh(h_use)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(salt) & 0x7fffffff
	var slots: Array[Vector2i] = []
	for r in rows:
		for c in cols:
			slots.append(Vector2i(c, r))
	for i in range(slots.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := slots[i]
		slots[i] = slots[j]
		slots[j] = tmp
	var best := Vector2(pad, pad)
	var best_d := -1.0
	for s in slots:
		var slack_x := maxf(cell_w - wh.x, 0.0)
		var slack_y := maxf(cell_h - wh.y, 0.0)
		var x := pad + float(s.x) * cell_w + rng.randf() * slack_x
		var y := pad + float(s.y) * cell_h + rng.randf() * slack_y
		x = clampf(x, pad, maxf(pad, pad + avail.x - wh.x))
		y = clampf(y, pad, maxf(pad, pad + avail.y - wh.y))
		var p := Vector2(x, y)
		if not _hand_spot_overlaps(p, taken, h_use):
			return p
		var md := 99999.0
		for q in taken:
			md = minf(md, p.distance_to(q as Vector2))
		if taken.is_empty():
			md = 99999.0
		if md > best_d:
			best_d = md
			best = p
	return best


func _bullet_event_pointer(event: InputEvent) -> int:
	if event is InputEventMouseButton:
		return -1 if event.button_index == MOUSE_BUTTON_LEFT else -2
	if event is InputEventMouseMotion:
		return -1
	if (event is InputEventScreenTouch or event is InputEventScreenDrag) and _use_screen_pointer():
		return event.index
	return -2


func _bullet_hold_blocked() -> bool:
	return state == null or _busy() or is_shooting() or _dev_open or _reward_open or _shop_open or (state != null and (state.shop_hold or state.alley_hold or state.reward_pending))


func _start_bullet_hold(kind: String, ammo_id: int, key: int, event: InputEvent, host: Control) -> void:
	if _bullet_hold_blocked() or _drag_active or not _pointer_down(event) or _bullet_hold_kind != "":
		return
	_cancel_long_press(true)
	_hide_ammo_detail()
	_bullet_hold_kind = kind
	_bullet_hold_ammo = ammo_id
	_bullet_hold_key = key
	_bullet_hold_pointer = _bullet_event_pointer(event)
	_bullet_hold_origin = _pointer_global(event, host)
	_bullet_hold_elapsed = 0.0


func _cancel_bullet_hold() -> void:
	if _bullet_hold_kind == "":
		return
	_bullet_hold_kind = ""
	_bullet_hold_pointer = -2
	_hide_ammo_detail()


func _bullet_hold_input(event: InputEvent) -> bool:
	if _bullet_hold_kind == "" or _bullet_event_pointer(event) != _bullet_hold_pointer:
		return false
	if _bullet_hold_blocked():
		_cancel_bullet_hold()
		return false  # A modal gets its own input, never the underlying bullet.
	if _pointer_up(event) or (event is InputEventScreenTouch and event.canceled):
		_cancel_bullet_hold()
		return true  # Release cannot click a control underneath the noninteractive popup.
	if not _pointer_move(event):
		return false
	# _input events are already in viewport coordinates (unlike gui_input touch events).
	var pos: Vector2 = event.position
	if pos.distance_to(_bullet_hold_origin) <= BULLET_HOLD_MOVE_PX:
		return false
	var kind := _bullet_hold_kind
	var key := _bullet_hold_key
	var pointer := _bullet_hold_pointer
	_cancel_bullet_hold()  # Never re-arm, even if the finger moves back to the origin.
	if kind == "chamber":
		_bullet_drag_pointer = pointer
		_drag_begin("chamber", key, pos)
		return true
	return false


func _tick_bullet_hold(delta: float) -> void:
	if _drag_active and _bullet_drag_pointer != -2 and _bullet_hold_blocked():
		_abort_bullet_drag()
	if _bullet_hold_kind == "":
		return
	if _bullet_hold_blocked():
		_cancel_bullet_hold()
		return
	var anchor := Vector2.ZERO
	if _bullet_hold_kind == "bag":
		if not is_instance_valid(_bag_physics):
			_cancel_bullet_hold()
			return
		var ball: Dictionary = _bag_physics.detail_ball(_bullet_hold_key)
		if ball.is_empty() or int(ball["id"]) != _bullet_hold_ammo:
			_cancel_bullet_hold()
			return
		anchor = _bag_physics.get_global_transform() * Vector2(ball["pos"])
	else:
		if state.magazine == null or _bullet_hold_key < 0 or _bullet_hold_key >= state.magazine.slots.size() or state.magazine.slots[_bullet_hold_key] != _bullet_hold_ammo:
			_cancel_bullet_hold()
			return
		anchor = chamber_visual_center(_bullet_hold_key)
	_bullet_hold_elapsed += maxf(delta, 0.0)
	if _bullet_hold_elapsed < LONG_PRESS_SEC:
		return
	if not _detail_open:
		_show_ammo_detail(_bullet_hold_ammo, null, false, true)
		_ammo_detail_body.text = _bullet_hold_detail_text(_bullet_hold_ammo)
	_position_bullet_hold_detail(anchor)


func _bullet_hold_detail_text(ammo_id: int) -> String:
	if ammo_id == CombatConstants.INVALID_AMMO_ID:
		return DataRegistry.format_ammo_detail_text(ammo_id)
	var def: Dictionary = DataRegistry.get_ammo(ammo_id)
	var damage = def.get("base_damage", null)
	var mode := str(def.get("base_damage_mode", ""))
	var damage_text := str(damage) if damage != null else ""
	if mode == "previous_actual" or (mode == "formula" and (damage == null or damage == 0)):
		damage_text = "X"
	var description := str(def.get("game_description", "")).strip_edges()
	var effect := str(def.get("special", "")).strip_edges()
	return "基础伤害：%s\n\n%s\n\n效果：%s" % [damage_text, description, effect if effect != "" else "无"]


func _position_bullet_hold_detail(anchor: Vector2) -> void:
	var viewport_rect: Rect2 = get_viewport().get_visible_rect()
	var panel_size := Vector2(minf(DETAIL_PANEL_W, viewport_rect.size.x - 16.0), minf(DETAIL_PANEL_H, viewport_rect.size.y - 16.0))
	_ammo_detail_panel.size = panel_size
	var pos := anchor - Vector2(panel_size.x * 0.5, panel_size.y + 32.0)
	pos.x = clampf(pos.x, viewport_rect.position.x + 8.0, maxf(viewport_rect.position.x + 8.0, viewport_rect.end.x - panel_size.x - 8.0))
	pos.y = clampf(pos.y, viewport_rect.position.y + 8.0, maxf(viewport_rect.position.y + 8.0, viewport_rect.end.y - panel_size.y - 8.0))
	_ammo_detail_panel.global_position = pos


func _abort_bullet_drag() -> void:
	_drag_active = false
	_drag_kind = ""
	_drag_index = -1
	_bullet_drag_pointer = -2
	_drag_snap_chamber = -1
	_drag_snap_hand = false
	_set_snap_highlight(-1)
	if is_instance_valid(_drag_ghost):
		_drag_ghost.queue_free()
	_drag_ghost = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_cancel_bullet_hold()
		if _bullet_drag_pointer != -2:
			_abort_bullet_drag()


func _use_screen_pointer() -> bool:
	return not bool(ProjectSettings.get_setting("input_devices/pointing/emulate_mouse_from_touch", true))


func _pointer_global(event: InputEvent, host: Control) -> Vector2:
	## Mouse global_position already includes parent rotation and scale.
	## Screen events in gui_input are local; map them through the same transform as the hole.
	if event is InputEventMouse:
		return (event as InputEventMouse).global_position
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if host != null and is_instance_valid(host):
			return host.get_global_transform() * event.position
		return event.position
	return Vector2.ZERO


func _pointer_down(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed
	if event is InputEventScreenTouch and _use_screen_pointer():
		return (event as InputEventScreenTouch).pressed
	return false


func _pointer_up(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		return mb.button_index == MOUSE_BUTTON_LEFT and not mb.pressed
	if event is InputEventScreenTouch and _use_screen_pointer():
		return not (event as InputEventScreenTouch).pressed
	return false


func _pointer_move(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		return true
	if event is InputEventScreenDrag and _use_screen_pointer():
		return true
	return false


func _on_hand_area_gui_input(event: InputEvent) -> void:
	## 点在手区：物理堆上的球可拖去装膛；空白处的释放仍走全局 _input。
	if _hand_physics_pile_active() and not _busy() and not is_shooting():
		var gpos: Vector2 = _pointer_global(event, hand_slots)
		if _pointer_down(event):
			var idx: int = _hand_index_at_catch_body(gpos)
			if idx >= 0:
				_hold_hand_catch_for_drag(idx)
				_drag_begin("hand", idx, gpos)
				accept_event()
				return
		elif _pointer_up(event) and _drag_active:
			_drag_end(gpos)
			accept_event()
			return
		elif _pointer_move(event) and _drag_active:
			_drag_move(gpos)
			accept_event()
			return
	if _pointer_up(event) and _drag_active:
		_drag_end(_pointer_global(event, hand_slots))
		accept_event()


func _on_hand_slot_gui_input(event: InputEvent, hand_index: int) -> void:
	if _busy() or is_shooting():
		return
	var host: Control = _hand_slot_panels[hand_index] if hand_index >= 0 and hand_index < _hand_slot_panels.size() else hand_slots
	if _pointer_down(event):
		if hand_index < 0 or hand_index >= state.hand.size():
			return
		_drag_begin("hand", hand_index, _pointer_global(event, host))
		accept_event()
	elif _pointer_up(event) and _drag_active:
		_drag_end(_pointer_global(event, host))
		accept_event()
	elif _pointer_move(event) and _drag_active:
		_drag_move(_pointer_global(event, host))
		accept_event()


func _on_chamber_gui_input(event: InputEvent, slot_i: int) -> void:
	if _busy() or is_shooting() or _loading or _wheel_animating:
		return
	var host: Control = _chamber_panels[slot_i] if slot_i >= 0 and slot_i < _chamber_panels.size() else null
	if _pointer_down(event):
		# 只从有弹的仓开始拖
		if state.magazine == null or state.magazine.slots[slot_i] == Magazine.EMPTY:
			return
		_start_bullet_hold("chamber", state.magazine.slots[slot_i], slot_i, event, host)
		accept_event()
	elif _pointer_up(event) and _drag_active:
		_drag_end(_pointer_global(event, host))
		accept_event()
	elif _pointer_move(event) and _drag_active:
		_drag_move(_pointer_global(event, host))
		accept_event()


func chamber_visual_center(slot_i: int) -> Vector2:
	## Center of the rendered hole. Parent disk rotation is in the global transform;
	## get_global_rect() ignores that rotation and drifts after the cylinder turns.
	if slot_i < 0 or slot_i >= _chamber_panels.size():
		return Vector2.ZERO
	var panel: Control = _chamber_panels[slot_i]
	if panel == null or not is_instance_valid(panel):
		return Vector2.ZERO
	return panel.get_global_transform() * (panel.size * 0.5)


func _control_contains_global(c: Control, global_pos: Vector2) -> bool:
	if c == null or not is_instance_valid(c):
		return false
	var xf := c.get_global_transform()
	if absf(xf.determinant()) < 0.000001:
		return false
	var local: Vector2 = xf.affine_inverse() * global_pos
	return Rect2(Vector2.ZERO, c.size).grow(1.0).has_point(local)


func _chamber_snap_limit(panel: Control, generous: bool) -> float:
	var half: float = panel.get_global_transform().basis_xform(Vector2(panel.size.x * 0.5, 0.0)).length()
	if half < 1.0:
		half = panel.size.x * 0.5
	if generous:
		return maxf(half * 1.45, 16.0)
	return maxf(half * 0.8, 10.0)


func _set_snap_highlight(slot: int) -> void:
	for i in _chamber_panels.size():
		var panel: Control = _chamber_panels[i]
		if panel == null or not is_instance_valid(panel):
			continue
		var ring := panel.get_node_or_null("SnapHighlight") as Panel
		var on := i == slot
		if on and ring == null:
			ring = Panel.new()
			ring.name = "SnapHighlight"
			ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			ring.offset_left = -4.0
			ring.offset_top = -4.0
			ring.offset_right = 4.0
			ring.offset_bottom = 4.0
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0, 0, 0, 0)
			style.set_border_width_all(3)
			style.border_color = Color(1.0, 0.92, 0.35, 0.95)
			style.set_corner_radius_all(999)
			ring.add_theme_stylebox_override("panel", style)
			panel.add_child(ring)
		if ring != null:
			ring.visible = on


func _drag_begin(kind: String, index: int, global_pos: Vector2) -> void:
	_drag_kind = kind
	_drag_index = index
	_drag_active = true
	_drag_snap_chamber = -1
	_drag_snap_hand = false
	_set_snap_highlight(-1)
	if _drag_ghost != null and is_instance_valid(_drag_ghost):
		_drag_ghost.queue_free()
	var aid := Magazine.EMPTY
	if kind == "hand" and index < state.hand.size():
		aid = int(state.hand[index])
	elif kind == "chamber":
		aid = state.magazine.slots[index]
	if kind == "hand" and aid != Magazine.EMPTY:
		# 从手里拖出：外形跟手里一样，弹仓拖影仍是圆。
		var ghost := HandBulletView.new()
		var h: float = _hand_ball_px if _hand_ball_px > 8.0 else 44.0
		var sz: Vector2 = _hand_bullet_wh(h)
		ghost.name = "DragGhost"
		ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost.z_index = 200
		ghost.custom_minimum_size = sz
		ghost.size = sz
		var ghost_temp: bool = state.is_hand_index_temporary(index)
		ghost.setup(aid, _ammo_colors(aid), _ammo_bag_glyph(aid), ghost_temp)
		# 拖影略透明；临时弹保持半透明观感，不要被拖影透明度盖成实心。
		if not ghost_temp:
			ghost.modulate = Color(1, 1, 1, 0.85)
		_drag_ghost = ghost
	else:
		var ghost_p := Panel.new()
		ghost_p.name = "DragGhost"
		ghost_p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ghost_p.z_index = 200
		ghost_p.custom_minimum_size = Vector2(44, 44)
		ghost_p.size = Vector2(44, 44)
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(999)
		style.set_border_width_all(2)
		style.border_color = Color(1, 1, 1, 0.9)
		if aid != Magazine.EMPTY:
			style.bg_color = _ammo_colors(aid)["bg"]
		else:
			style.bg_color = Color(0.5, 0.5, 0.5)
		ghost_p.add_theme_stylebox_override("panel", style)
		ghost_p.modulate = Color(1, 1, 1, 0.85)
		_drag_ghost = ghost_p
	add_child(_drag_ghost)
	_drag_move(global_pos)


func _drag_move(global_pos: Vector2) -> void:
	if _drag_ghost == null or not is_instance_valid(_drag_ghost):
		return
	_update_drag_snap(global_pos)
	if _drag_snap_chamber >= 0 and _drag_snap_chamber < _chamber_panels.size():
		var c: Vector2 = chamber_visual_center(_drag_snap_chamber)
		_drag_ghost.global_position = c - _drag_ghost.size * 0.5
		_drag_ghost.modulate = Color(1.15, 1.15, 0.85, 1.0)
		return
	if _drag_snap_hand and hand_slots != null:
		var hc: Vector2 = hand_slots.get_global_transform() * (hand_slots.size * 0.5)
		_drag_ghost.global_position = hc - _drag_ghost.size * 0.5
		_drag_ghost.modulate = Color(0.85, 1.15, 1.0, 1.0)
		return
	_drag_ghost.modulate = Color(1, 1, 1, 0.85)
	_drag_ghost.global_position = global_pos - _drag_ghost.size * 0.5


func _update_drag_snap(global_pos: Vector2) -> void:
	_drag_snap_chamber = -1
	_drag_snap_hand = false
	var best_d := INF
	# 优先吸附空仓；仓对调时也吸附任意仓。距离用转盘后的圆心，不用轴对齐包围盒。
	for i in _chamber_panels.size():
		var panel: Control = _chamber_panels[i]
		if panel == null or not is_instance_valid(panel):
			continue
		var empty: bool = state.magazine != null and state.magazine.slots[i] == Magazine.EMPTY
		var generous: bool = empty or _drag_kind == "chamber"
		var c: Vector2 = chamber_visual_center(i)
		var d: float = c.distance_to(global_pos)
		var lim: float = _chamber_snap_limit(panel, generous)
		if d <= lim and d < best_d:
			best_d = d
			_drag_snap_chamber = i
	_set_snap_highlight(_drag_snap_chamber)
	if _drag_snap_chamber >= 0:
		return
	# 仓→手：靠近手区空白吸附
	if _drag_kind == "chamber" and hand_slots != null and state.hand.size() < CombatConstants.HAND_SIZE:
		if _control_contains_global(hand_slots, global_pos) or _control_contains_global(hand_panel, global_pos):
			_drag_snap_hand = true


func _drag_end(global_pos: Vector2) -> void:
	_bullet_drag_pointer = -2
	if not _drag_active:
		return
	var kind := _drag_kind
	var index := _drag_index
	var snap_ch := _drag_snap_chamber
	var snap_hand := _drag_snap_hand
	_drag_active = false
	_drag_kind = ""
	_drag_index = -1
	_drag_snap_chamber = -1
	_drag_snap_hand = false
	_set_snap_highlight(-1)
	if _drag_ghost != null and is_instance_valid(_drag_ghost):
		_drag_ghost.queue_free()
		_drag_ghost = null
	var chamber_hit: int = snap_ch if snap_ch >= 0 else _chamber_index_at(global_pos)
	var hand_area_hit: bool = snap_hand or _hand_area_contains(global_pos)
	if kind == "hand":
		if chamber_hit >= 0:
			state.load_hand_index_into_chamber(index, chamber_hit)
			_release_or_drop_held_catch(global_pos)
			_refresh()
			return
		if _hand_physics_pile_active() or (_bag_physics != null and is_instance_valid(_bag_physics) and _bag_physics.has_held_catch_body()):
			# 放回手区物理堆，保持重力碰撞，不改排。
			_release_or_drop_held_catch(global_pos)
			_refresh()
			return
		# 手内换位：落在另一颗球上（无物理堆的卡片手区）
		var hand_hit: int = _hand_index_at(global_pos)
		if hand_hit >= 0 and hand_hit != index and hand_hit < state.hand.size():
			var a = state.hand[index]
			var at = state.hand_temp[index] if index < state.hand_temp.size() else 0.0
			var ae = state.hand_envy_copy[index] if index < state.hand_envy_copy.size() else false
			state.hand[index] = state.hand[hand_hit]
			if index < state.hand_temp.size() and hand_hit < state.hand_temp.size():
				state.hand_temp[index] = state.hand_temp[hand_hit]
				state.hand_temp[hand_hit] = at
			if index < state.hand_envy_copy.size() and hand_hit < state.hand_envy_copy.size():
				state.hand_envy_copy[index] = state.hand_envy_copy[hand_hit]
				state.hand_envy_copy[hand_hit] = ae
			state.hand[hand_hit] = a
			state._sync_hand_arrays()
			if index < state.hand_uid.size() and hand_hit < state.hand_uid.size():
				var uid_tmp: int = int(state.hand_uid[index])
				state.hand_uid[index] = state.hand_uid[hand_hit]
				state.hand_uid[hand_hit] = uid_tmp
			state._emit()
			_refresh()
	elif kind == "chamber":
		if chamber_hit >= 0 and chamber_hit != index:
			state.swap_magazine_slots(index, chamber_hit)
			_refresh()
			return
		if hand_area_hit and state.hand.size() < CombatConstants.HAND_SIZE:
			if state.magazine.slots[index] != Magazine.EMPTY:
				var aid2: int = state.magazine.slots[index]
				var t2 = state.magazine.slot_temp_life(index)
				var e2: bool = state.magazine.is_slot_envy_copy(index)
				var pile_live: bool = _hand_physics_pile_active()
				state.magazine.set_slot(index, Magazine.EMPTY, 0.0, false)
				state._hand_append(aid2, t2, e2)
				state._sync_hand_arrays()
				if pile_live and _bag_physics != null and is_instance_valid(_bag_physics) and not state.hand_uid.is_empty():
					_apply_hand_catcher()
					_bag_physics.spawn_hand_catch_body(aid2, t2, e2, int(state.hand_uid[state.hand_uid.size() - 1]), global_pos)
				state._emit()
				_refresh()


func _chamber_index_at(global_pos: Vector2) -> int:
	var best := -1
	var best_d := INF
	for i in _chamber_panels.size():
		var panel: Control = _chamber_panels[i]
		if not _control_contains_global(panel, global_pos):
			continue
		var d: float = chamber_visual_center(i).distance_to(global_pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func _hand_index_at(global_pos: Vector2) -> int:
	for i in _hand_slot_panels.size():
		var panel: Control = _hand_slot_panels[i]
		if panel != null and is_instance_valid(panel) and panel.get_global_rect().has_point(global_pos):
			return i
	return -1


func _hand_area_contains(global_pos: Vector2) -> bool:
	if hand_slots != null and is_instance_valid(hand_slots) and hand_slots.get_global_rect().has_point(global_pos):
		return true
	if hand_panel != null and is_instance_valid(hand_panel) and hand_panel.get_global_rect().has_point(global_pos):
		return true
	return false


func _refresh_bag_list() -> void:
	var inv: Dictionary = state.ammo_inventory_by_id()
	var fp := _bag_inventory_fingerprint(inv)
	var bag_n: int = state.bag.size()
	var mag_n: int = state.magazine.loaded_count() if state.magazine != null else 0
	var disc_n: int = state.discard.size()
	var total_n: int = bag_n + mag_n + disc_n
	if state != null and state.sandbox_bag_view_epoch != _sb_bag_view_epoch:
		_sb_bag_view_epoch = state.sandbox_bag_view_epoch
		if _bag_physics != null and is_instance_valid(_bag_physics):
			_bag_physics.clear_balls()
		_bag_inv_fingerprint = ""
	if bag_header_label != null:
		bag_header_label.visible = false
	_clear_bag_area_chrome()
	# 结构只建一次：统计 + 物理盒 + 提示
	if _bag_physics == null or not is_instance_valid(_bag_physics):
		_bag_refreshing = true
		for c in bag_list.get_children():
			c.queue_free()
		_bag_physics = BagPhysicsBox.new()
		_bag_physics.name = "BagPhysicsBox"
		_bag_physics.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_bag_physics.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_bag_physics.custom_minimum_size = Vector2(0, 0)
		_bag_physics.color_lookup = Callable(self, "_ammo_colors")
		_bag_physics.name_lookup = Callable(self, "_ammo_bag_glyph")
		_bag_physics.ball_hover.connect(_on_bag_physics_hover)
		_bag_physics.ball_hover_exit.connect(_on_bag_physics_hover_exit)
		_bag_physics.ball_detail_press.connect(_on_bag_detail_press)
		bag_list.add_child(_bag_physics)
		_bag_refreshing = false
	var stats: Label = bag_list.get_node_or_null("BagStatsLabel") as Label
	if stats != null:
		stats.visible = false
	if _dump_pouring:
		# 倒出过程中球正在出袋，state.bag 往往还没扣。这时 sync 会按袋内存货再生成一轮，随后又删掉。
		return
	if fp == _bag_inv_fingerprint and _bag_physics != null and _bag_physics.bag_body_count() == bag_n:
		return
	_bag_inv_fingerprint = fp
	# 物理盒只同步「袋」内每发；膛/弃仍在统计行可见
	var ids: Array = []
	var temps: Array = []
	var envies: Array = []
	state._sync_temp_arrays()
	for i in state.bag.size():
		ids.append(int(state.bag[i]))
		temps.append(state.is_bag_index_temporary(i))
		envies.append(bool(state.bag_envy_copy[i]) if i < state.bag_envy_copy.size() else false)
	_bag_physics.sync_ammo_ids(ids, temps, envies)
	_update_temp_sin_timers()
	if _detail_open and _hover_ammo_id >= 0:
		_show_ammo_detail(_hover_ammo_id, _bag_physics, true, false)


func _update_temp_sin_timers() -> void:
	## v0.4.36：袋/转轮 TTL 球都画圆形倒计时环，不写秒数；打出即毁临时无环。
	if state == null:
		return
	if _bag_physics != null:
		_bag_physics.temp_full_life = CombatConstants.GHOST_TTL_SEC
		_bag_physics.temp_full_life_by_id = {
			FireResolver.ID_GHOST: CombatConstants.GHOST_TTL_SEC,
			FireResolver.ID_PEBBLE: CombatConstants.PEBBLE_TTL_SEC,
		}
		var by_id: Dictionary = {}
		var lifes: Array = state.temp_lifetimes_in_bag()
		for i in state.bag.size():
			var lv: float = float(lifes[i]) if i < lifes.size() else 0.0
			if lv <= 0.0:
				continue
			var aid: int = int(state.bag[i])
			if not by_id.has(aid):
				by_id[aid] = []
			by_id[aid].append(lv)
		_bag_physics.set_temp_lifetimes(by_id)
	if state.magazine == null:
		return
	for s in mini(_chamber_panels.size(), state.magazine.slots.size()):
		var panel: Control = _chamber_panels[s]
		if panel == null or not is_instance_valid(panel):
			continue
		var envy_mark: ColorRect = panel.get_node_or_null("EnvyCopyMark") as ColorRect
		if state.magazine.is_slot_envy_copy(s):
			if envy_mark == null:
				envy_mark = ColorRect.new()
				envy_mark.name = "EnvyCopyMark"
				envy_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
				envy_mark.color = Color(0.25, 0.95, 0.45, 0.95)
				envy_mark.size = Vector2(10, 10)
				envy_mark.position = Vector2(panel.size.x - 14, 2)
				panel.add_child(envy_mark)
			envy_mark.visible = true
			envy_mark.position = Vector2(maxi(panel.size.x - 14, 16), 2)
		elif envy_mark != null:
			envy_mark.visible = false
		# 去掉旧秒数文字
		var lab: Label = panel.get_node_or_null("TempLife") as Label
		if lab != null:
			lab.visible = false
		var life: float = state.magazine.slot_temp_life(s)
		var ring: Control = panel.get_node_or_null("TempLifeRing") as Control
		if life <= 0.0:
			if ring != null:
				ring.visible = false
			continue
		if ring == null:
			ring = _make_chamber_temp_ring()
			panel.add_child(ring)
		ring.visible = true
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var full: float = CombatConstants.GHOST_TTL_SEC
		var aid: int = state.magazine.slots[s]
		if aid == FireResolver.ID_PEBBLE:
			full = CombatConstants.PEBBLE_TTL_SEC
		elif aid == FireResolver.ID_GHOST:
			full = CombatConstants.GHOST_TTL_SEC
		ring.set_meta("frac", clampf(life / maxf(full, 0.01), 0.0, 1.0))
		ring.set_meta("low", life <= full * 0.25)
		ring.queue_redraw()


func _make_chamber_temp_ring() -> Control:
	var ring := Control.new()
	ring.name = "TempLifeRing"
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.z_index = 4
	ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ring.draw.connect(_draw_chamber_temp_ring.bind(ring))
	return ring


func _draw_chamber_temp_ring(ring: Control) -> void:
	## 与袋内球相同：从 12 点顺时针缩短的寿命环，不写数字。
	var frac: float = float(ring.get_meta("frac", 0.0))
	if frac <= 0.0:
		return
	var low: bool = bool(ring.get_meta("low", false))
	var col := Color(1.0, 0.3, 0.25, 0.95) if low else Color(1.0, 0.95, 0.8, 0.9)
	var c: Vector2 = ring.size * 0.5
	var r: float = mini(ring.size.x, ring.size.y) * 0.48
	ring.draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * frac, 28, col, 2.6, false)


func _consume_expired_temp_events() -> void:
	## 临时罪孽到期：转轮仓闪一下再变空；袋内球由物理盒「啵」掉（sync 时）。
	if state == null or state.expired_temp_events.is_empty():
		return
	for ev in state.expired_temp_events:
		if str(ev.get("where", "")) != "mag":
			continue
		var s: int = int(ev.get("slot", -1))
		if s < 0 or s >= _chamber_panels.size():
			continue
		var panel: Control = _chamber_panels[s]
		if panel == null or not is_instance_valid(panel):
			continue
		var tw := create_tween()
		panel.modulate = Color(1.6, 1.3, 1.2, 1.0)
		tw.tween_property(panel, "modulate", Color(1, 1, 1, 1), 0.35)
	state.expired_temp_events.clear()


func make_ammo_chip(ammo_id: int, side: float = 30.0) -> Panel:
	## v0.4.27 小弹药片（商店/沙盒列表用）：弹药底色圆片 + 首字 + 稀有度特效。
	var chip := Panel.new()
	chip.custom_minimum_size = Vector2(side, side)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var colors := _ammo_colors(ammo_id)
	var st := StyleBoxFlat.new()
	st.bg_color = colors.get("bg", Color(0.8, 0.8, 0.8))
	st.set_corner_radius_all(999)
	st.set_border_width_all(2)
	st.border_color = Color(0.12, 0.12, 0.14)
	chip.add_theme_stylebox_override("panel", st)
	var lb := Label.new()
	lb.name = "Info"
	lb.text = _ammo_bag_glyph(ammo_id)
	lb.set_anchors_preset(Control.PRESET_FULL_RECT)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lb.add_theme_font_size_override("font_size", int(side * 0.5))
	lb.add_theme_color_override("font_color", colors.get("fg", Color(0.1, 0.1, 0.1)))
	chip.add_child(lb)
	RarityFx.attach(chip, ammo_id, st.bg_color, 999.0)
	return chip


func _ammo_bag_glyph(ammo_id: int) -> String:
	if ammo_id == CombatConstants.INVALID_AMMO_ID:
		return "无"
	var def: Dictionary = DataRegistry.get_ammo(ammo_id)
	var full_name: String = str(def.get("name", "#%d" % ammo_id))
	var short := full_name.replace("子弹", "").replace("弹药", "")
	if short.is_empty():
		return str(ammo_id)
	return short.substr(0, 1)


func _on_bag_physics_hover(_ammo_id: int) -> void:
	pass  # Details are held, never hover-opened.


func _on_bag_physics_hover_exit(_ammo_id: int) -> void:
	pass  # Rolling balls must not retarget/cancel a stationary press.


func _on_bag_physics_press(_ammo_id: int) -> void:
	pass  # Legacy signal intentionally does not open a second tooltip.


func _on_bag_detail_press(ammo_id: int, ball_uid: int, event: InputEvent) -> void:
	_start_bullet_hold("bag", ammo_id, ball_uid, event, _bag_physics)


func _on_bag_cell_hover_enter(ammo_id: int, cell: Control) -> void:
	_hover_ammo_id = ammo_id
	_show_ammo_detail(ammo_id, cell, true, false)


func _on_bag_cell_hover_exit(ammo_id: int) -> void:
	if _bag_refreshing:
		return
	if _hover_ammo_id == ammo_id:
		_hover_ammo_id = -1
	if _detail_from_hover and not _detail_from_long_press and _detail_ammo_id == ammo_id:
		_hide_ammo_detail()


func _on_bag_cell_input(event: InputEvent, ammo_id: int, cell: Control) -> void:
	# 触屏长按：按下开始计时，抬起结束；桌面仍以悬停为主
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_begin_long_press(ammo_id, cell)
		else:
			_cancel_long_press(true)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		# 仅在触控仿真 / 无悬停设备时用按住当长按；普通鼠标点击不钉住
		if mb.pressed:
			if DisplayServer.is_touchscreen_available() and _hover_ammo_id < 0:
				_begin_long_press(ammo_id, cell)
		else:
			if _detail_from_long_press:
				_cancel_long_press(true)


func _begin_long_press(ammo_id: int, cell: Control) -> void:
	_cancel_bullet_hold()
	_ensure_long_press_timer()
	_ensure_enemy_auto_timer()
	_long_press_kind = "ammo"
	_long_press_ammo_id = ammo_id
	_long_press_timer.stop()
	_long_press_timer.start(LONG_PRESS_SEC)
	# 记下锚定控件，timeout 时再弹
	_long_press_timer.set_meta("cell", cell)


func _cancel_long_press(hide_if_long: bool) -> void:
	if _long_press_timer != null:
		_long_press_timer.stop()
	_long_press_ammo_id = -1
	if hide_if_long and _detail_from_long_press:
		_hide_ammo_detail()


func _on_long_press_timeout() -> void:
	if _long_press_kind == "muzzle":
		_show_muzzle_tip(false, true)
		return
	var ammo_id := _long_press_ammo_id
	if ammo_id < 0:
		return
	var cell: Control = null
	if _long_press_timer != null and _long_press_timer.has_meta("cell"):
		cell = _long_press_timer.get_meta("cell")
	_show_ammo_detail(ammo_id, cell, false, true)


func _build_ammo_detail_panel() -> void:
	_ammo_detail_panel = PanelContainer.new()
	_ammo_detail_panel.name = "AmmoDetailPanel"
	_ammo_detail_panel.visible = false
	_ammo_detail_panel.z_index = 14
	_ammo_detail_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_detail_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_ammo_detail_panel.offset_left = 0.0
	_ammo_detail_panel.offset_top = 0.0
	_ammo_detail_panel.offset_right = DETAIL_PANEL_W
	_ammo_detail_panel.offset_bottom = DETAIL_PANEL_H
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.14, 0.19, 0.98)
	style.set_border_width_all(2)
	style.border_color = Color(0.42, 0.53, 0.64, 0.95)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_ammo_detail_panel.add_theme_stylebox_override("panel", style)
	var vbox := VBoxContainer.new()
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 8)
	_ammo_detail_title = Label.new()
	_ammo_detail_title.name = "DetailTitle"
	_ammo_detail_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_detail_title.text = "弹药详情"
	_ammo_detail_title.add_theme_font_size_override("font_size", 20)
	_ammo_detail_title.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	_ammo_detail_body = RichTextLabel.new()
	_ammo_detail_body.name = "DetailBody"
	_ammo_detail_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ammo_detail_body.scroll_active = false
	_ammo_detail_body.bbcode_enabled = false
	_ammo_detail_body.fit_content = false
	_ammo_detail_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_ammo_detail_body.custom_minimum_size = Vector2.ZERO
	_ammo_detail_body.add_theme_font_size_override("normal_font_size", 15)
	_ammo_detail_body.add_theme_color_override("default_color", Color(0.96, 0.94, 0.88))
	vbox.add_child(_ammo_detail_title)
	vbox.add_child(_ammo_detail_body)
	_ammo_detail_panel.add_child(vbox)
	add_child(_ammo_detail_panel)


func _build_muzzle_tip_panel() -> void:
	if _muzzle_tip_panel != null:
		return
	_muzzle_tip_panel = PanelContainer.new()
	_muzzle_tip_panel.name = "MuzzleTipPanel"
	_muzzle_tip_panel.visible = false
	_muzzle_tip_panel.z_index = 15
	_muzzle_tip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_muzzle_tip_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.1, 0.08, 0.98)
	style.set_border_width_all(2)
	style.border_color = Color(1.0, 0.7, 0.3, 0.95)
	style.set_corner_radius_all(10)
	style.content_margin_left = 14
	style.content_margin_right = 14
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_muzzle_tip_panel.add_theme_stylebox_override("panel", style)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	var title := Label.new()
	title.text = "枪口伤害修正"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1.0, 0.9, 0.5))
	_muzzle_tip_body = RichTextLabel.new()
	_muzzle_tip_body.name = "MuzzleTipBody"
	_muzzle_tip_body.bbcode_enabled = false
	_muzzle_tip_body.fit_content = true
	_muzzle_tip_body.scroll_active = false
	_muzzle_tip_body.custom_minimum_size = Vector2(300, 0)
	_muzzle_tip_body.add_theme_font_size_override("normal_font_size", 15)
	_muzzle_tip_body.add_theme_color_override("default_color", Color(0.96, 0.94, 0.88))
	vbox.add_child(title)
	vbox.add_child(_muzzle_tip_body)
	_muzzle_tip_panel.add_child(vbox)
	add_child(_muzzle_tip_panel)


func _refresh_muzzle_tip_body() -> void:
	if _muzzle_tip_body == null or state == null:
		return
	_muzzle_tip_body.text = state.muzzle_damage_tip_text()


func _position_muzzle_tip() -> void:
	if _muzzle_tip_panel == null or _muzzle_panel == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var r := _muzzle_panel.get_global_rect()
	_muzzle_tip_panel.reset_size()
	var sz := _muzzle_tip_panel.size
	if sz.x < 10.0:
		sz = Vector2(320, 220)
	var pos := Vector2(r.position.x, r.end.y + 8.0)
	if pos.x + sz.x > vp.x - 8.0:
		pos.x = maxf(8.0, vp.x - sz.x - 8.0)
	if pos.y + sz.y > vp.y - 8.0:
		pos.y = maxf(8.0, r.position.y - sz.y - 8.0)
	_muzzle_tip_panel.global_position = pos


func _show_muzzle_tip(from_hover: bool = false, from_long_press: bool = false) -> void:
	if _muzzle_tip_panel == null or state == null or _reward_open or _shop_open or _sin_pick_open:
		return
	_hide_ammo_detail()
	_muzzle_tip_from_hover = from_hover
	_muzzle_tip_from_long_press = from_long_press
	_muzzle_tip_open = true
	_refresh_muzzle_tip_body()
	_muzzle_tip_panel.visible = true
	_position_muzzle_tip()


func _hide_muzzle_tip() -> void:
	_muzzle_tip_open = false
	_muzzle_tip_from_hover = false
	_muzzle_tip_from_long_press = false
	if _muzzle_tip_panel != null:
		_muzzle_tip_panel.visible = false


func _on_muzzle_hover_enter() -> void:
	_show_muzzle_tip(true, false)


func _on_muzzle_hover_exit() -> void:
	if _muzzle_tip_from_hover and not _muzzle_tip_from_long_press:
		_hide_muzzle_tip()


func _on_muzzle_gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin_muzzle_long_press()
			_show_muzzle_tip(true, false)
		else:
			_cancel_muzzle_long_press()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			if DisplayServer.is_touchscreen_available():
				_begin_muzzle_long_press()
			_show_muzzle_tip(true, false)
		else:
			_cancel_muzzle_long_press()


func _begin_muzzle_long_press() -> void:
	_ensure_long_press_timer()
	_ensure_enemy_auto_timer()
	_long_press_kind = "muzzle"
	_long_press_ammo_id = -1
	_long_press_timer.stop()
	_long_press_timer.start(LONG_PRESS_SEC)


func _cancel_muzzle_long_press() -> void:
	if _long_press_timer != null and _long_press_kind == "muzzle":
		_long_press_timer.stop()
	_long_press_kind = ""
	if _muzzle_tip_from_long_press:
		_hide_muzzle_tip()


func _hide_ammo_detail() -> void:
	_detail_open = false
	_detail_ammo_id = -1
	_detail_from_hover = false
	_detail_from_long_press = false
	if _ammo_detail_panel != null:
		_ammo_detail_panel.visible = false
	_update_dimmer()


func _position_ammo_detail_near(cell: Control) -> void:
	if _ammo_detail_panel == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var pos := Vector2(24, 80)
	if cell != null and is_instance_valid(cell):
		pos = cell.get_global_rect().position + Vector2(-DETAIL_PANEL_W - 12, 0)
		if pos.x < 8:
			pos.x = cell.get_global_rect().end.x + 12
		if pos.y + DETAIL_PANEL_H > vp.y - 8:
			pos.y = maxf(8.0, vp.y - DETAIL_PANEL_H - 8.0)
		if pos.x + DETAIL_PANEL_W > vp.x - 8:
			pos.x = maxf(8.0, vp.x - DETAIL_PANEL_W - 8.0)
	_ammo_detail_panel.global_position = pos
	_ammo_detail_panel.size = Vector2(DETAIL_PANEL_W, DETAIL_PANEL_H)


func _show_ammo_detail(ammo_id: int, cell: Control = null, from_hover: bool = false, from_long_press: bool = false) -> void:
	if _ammo_detail_body == null or _reward_open:
		return
	_hide_muzzle_tip()
	_detail_ammo_id = ammo_id
	_detail_from_hover = from_hover
	_detail_from_long_press = from_long_press
	_detail_open = true
	var title_name := "弹药详情"
	if ammo_id == CombatConstants.INVALID_AMMO_ID:
		title_name = CombatConstants.INVALID_AMMO_NAME
	else:
		var def: Dictionary = DataRegistry.get_ammo(ammo_id)
		title_name = str(def.get("name", "弹药详情"))
	if _ammo_detail_title != null:
		_ammo_detail_title.text = title_name
	_ammo_detail_body.text = DataRegistry.format_ammo_detail_text(ammo_id)
	_ammo_detail_panel.visible = true
	_position_ammo_detail_near(cell)
	_update_dimmer()


func _build_sin_pick_panel() -> void:
	if _sin_panel != null:
		return
	_sin_panel = PanelContainer.new()
	_sin_panel.name = "SinPickPanel"
	_sin_panel.visible = false
	_sin_panel.z_index = Z_MODAL_PANEL + 2
	_sin_panel.set_anchors_preset(Control.PRESET_CENTER)
	_sin_panel.offset_left = -320.0
	_sin_panel.offset_top = -220.0
	_sin_panel.offset_right = 320.0
	_sin_panel.offset_bottom = 220.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.1, 0.09, 0.14, 0.98)
	style.set_border_width_all(2)
	style.border_color = Color(0.85, 0.55, 0.35, 0.95)
	style.set_corner_radius_all(12)
	_sin_panel.add_theme_stylebox_override("panel", style)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	_sin_panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)
	var title := Label.new()
	title.text = "选择你的罪孽"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	vbox.add_child(title)
	var hint := Label.new()
	var white_nm: String = DataRegistry.ammo_display_name(CombatConstants.BAIBAN_AMMO_ID)
	var clear_nms: PackedStringArray = PackedStringArray()
	for cid in CombatConstants.starter_clearing_ids():
		clear_nms.append(DataRegistry.ammo_display_name(int(cid)))
	hint.text = "开局弹药袋：%s ×%d，%s各 ×%d" % [white_nm, CombatConstants.STARTER_WHITE_COUNT, "、".join(clear_nms), CombatConstants.STARTER_CLEARING_EACH]
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.8, 0.82, 0.9))
	vbox.add_child(hint)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	vbox.add_child(row)
	_sin_add_choice_btn(row, "愤怒", "伤3 · 枪口愤怒叠伤\n装≥3自伤6", FireResolver.ID_WRATH, Color(0.75, 0.18, 0.18))
	_sin_add_choice_btn(row, "傲慢", "伤2 · 枪口傲慢12s\n装≥3拉近敌人", FireResolver.ID_PRIDE, Color(0.55, 0.35, 0.85))
	_sin_add_choice_btn(row, "贪婪", "伤2 · 枪口贪婪掉金\n装≥3金币-6", FireResolver.ID_GREED, Color(0.2, 0.65, 0.35))
	_sin_add_choice_btn(row, "色欲", "伤2 · 枪口混乱\n装≥3自混乱自伤", FireResolver.ID_LUST, Color(0.85, 0.25, 0.55))
	var row2 := HBoxContainer.new()
	row2.alignment = BoxContainer.ALIGNMENT_CENTER
	row2.add_theme_constant_override("separation", 8)
	vbox.add_child(row2)
	_sin_add_choice_btn(row2, "嫉妒", "伤2 · 命中25%复制\n装≥3弃2永久", FireResolver.ID_ENVY, Color(0.25, 0.7, 0.45))
	_sin_add_choice_btn(row2, "暴食", "伤2 · 击杀回血\n装≥3持续掉血", FireResolver.ID_GLUTTONY, Color(0.75, 0.45, 0.15))
	_sin_add_choice_btn(row2, "懒惰", "伤2 · 命中减速\n装≥3射速窗", FireResolver.ID_SLOTH, Color(0.45, 0.55, 0.75))
	add_child(_sin_panel)


func _sin_add_choice_btn(parent: Control, title: String, blurb: String, ammo_id: int, accent: Color) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(140, 120)
	b.text = "%s\n%s" % [title, blurb]
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(accent.r * 0.35, accent.g * 0.35, accent.b * 0.35, 0.95)
	sb.set_border_width_all(2)
	sb.border_color = accent
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	var sb2 := sb.duplicate()
	sb2.bg_color = Color(accent.r * 0.5, accent.g * 0.5, accent.b * 0.5, 0.98)
	b.add_theme_stylebox_override("hover", sb2)
	b.pressed.connect(func(id := ammo_id): _on_sin_picked(id))
	parent.add_child(b)


func _open_sin_pick() -> void:
	_sin_pick_open = true
	if _sin_panel != null:
		_sin_panel.visible = true
	_update_dimmer()


func _on_sin_picked(sin_ammo_id: int) -> void:
	_sin_pick_open = false
	if _sin_panel != null:
		_sin_panel.visible = false
	_update_dimmer()
	state.start_rush(0, sin_ammo_id)
	state.pace_after_fire = true
	_refresh()


func _wire_dev_buttons() -> void:
	%DevClose.pressed.connect(func(): _toggle_dev())
	_rebuild_dev_tool_body()
	# 竖屏：三列挤在 690 宽内（_fit_modals_portrait 统一定尺寸）


func _rebuild_dev_tool_body() -> void:
	## rush：三列常规/袋/敌人；沙盒走顶部弹药控制台。
	if state != null and state.sandbox_mode:
		_rebuild_sandbox_tool_body()
		return
	var tabs_n: Control = get_node_or_null("DevPanel/DevMargin/DevVBox/SandboxTabs") as Control
	if tabs_n != null:
		tabs_n.visible = false
	var inner: VBoxContainer = get_node_or_null("%DevInner") as VBoxContainer
	if inner == null and dev_panel != null:
		inner = dev_panel.get_node_or_null("DevMargin/DevVBox/DevScroll/DevInner") as VBoxContainer
	if inner == null:
		push_error("DevInner missing; skip rebuild_dev_tool_body")
		return
	for c in inner.get_children():
		inner.remove_child(c)
		c.free()
	var cols := HBoxContainer.new()
	cols.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	inner.add_child(cols)
	var col_general := _dev_make_column("常规")
	var col_ammo := _dev_make_column("弹药袋")
	var col_enemy := _dev_make_column("敌人")
	cols.add_child(col_general["root"])
	cols.add_child(col_ammo["root"])
	cols.add_child(col_enemy["root"])
	# —— 常规 ——
	_dev_add_btn(col_general["box"], "金币 +10", func(): state.dev_add_gold(10))
	_dev_add_btn(col_general["box"], "玩家 HP +5", func(): state.dev_set_player_hp(state.player_hp + 5))
	_dev_add_btn(col_general["box"], "玩家 HP -5", func(): state.dev_set_player_hp(state.player_hp - 5))
	_dev_add_btn(col_general["box"], "前敌 HP→1", func(): state.dev_set_front_enemy_hp(1))
	_dev_add_btn(col_general["box"], "强制装 6 白板", func():
		var ids: Array[int] = [
			CombatConstants.WHITE_AMMO_ID, CombatConstants.WHITE_AMMO_ID,
			CombatConstants.WHITE_AMMO_ID, CombatConstants.WHITE_AMMO_ID,
			CombatConstants.WHITE_AMMO_ID, CombatConstants.WHITE_AMMO_ID
		]
		state.dev_force_load(ids)
	)
	_dev_add_btn(col_general["box"], "跳过怪回合", func(): state.dev_skip_enemy_turn())
	# —— 弹药（仅 enabled_in_combat；老子弹不暴露）——
	_dev_add_btn(col_ammo["box"], "清空弹药袋", func(): state.dev_clear_bag())
	var ammo_items: Array = DataRegistry.all_ammo().duplicate()
	ammo_items.sort_custom(func(a, b): return int(a.get("id", 0)) < int(b.get("id", 0)))
	for item in ammo_items:
		var aid: int = int(item.get("id", 0))
		if not DataRegistry.is_ammo_runtime_visible(aid):
			continue
		var aname: String = str(item.get("name", aid))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		col_ammo["box"].add_child(row)
		var lab := Label.new()
		lab.text = aname
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.clip_text = true
		row.add_child(lab)
		var b_add := Button.new()
		b_add.text = "+"
		b_add.custom_minimum_size = Vector2(36, 28)
		b_add.pressed.connect(func(id := aid): state.dev_add_ammo(id, 1))
		row.add_child(b_add)
		var b_sub := Button.new()
		b_sub.text = "-"
		b_sub.custom_minimum_size = Vector2(36, 28)
		b_sub.pressed.connect(func(id := aid): state.dev_remove_ammo(id, 1))
		row.add_child(b_sub)
	# —— 敌人（仅 enabled_in_combat：平民/强盗/熊/僵尸/超级僵尸）——
	_dev_add_btn(col_enemy["box"], "一键杀敌", func(): state.dev_kill_all_enemies())
	_dev_add_btn(col_enemy["box"], "瞬移邻近", func(): state.dev_teleport_front_enemy(1))
	_dev_add_btn(col_enemy["box"], "瞬移远端", func(): state.dev_teleport_front_enemy(CombatConstants.BOARD_SIZE - 1))
	var enemy_items: Array = DataRegistry.all_enemies().duplicate()
	enemy_items.sort_custom(func(a, b): return int(a.get("id", 0)) < int(b.get("id", 0)))
	for item in enemy_items:
		if not bool(item.get("enabled_in_combat", false)):
			continue
		var eid: int = int(item.get("id", 0))
		var ename: String = str(item.get("name", eid))
		_dev_add_btn(col_enemy["box"], "添加%s" % ename, func(id := eid): state.dev_spawn_enemy(id))



func _rebuild_sandbox_tool_body() -> void:
	## v0.4.44：列出所有已入库子弹，袋/手加减。大按钮，可上下滑。
	var inner: VBoxContainer = get_node_or_null("%DevInner") as VBoxContainer
	if inner == null and dev_panel != null:
		inner = dev_panel.get_node_or_null("DevMargin/DevVBox/DevScroll/DevInner") as VBoxContainer
	if inner == null:
		push_error("DevInner missing; skip rebuild_sandbox_tool_body")
		return
	_prepare_sandbox_console_chrome()
	var scroll := inner.get_parent() as ScrollContainer
	var keep_y: int = scroll.scroll_vertical if scroll != null else 0
	for c in inner.get_children():
		inner.remove_child(c)
		c.free()
	inner.add_theme_constant_override("separation", SB_GAP)
	_sb_count_nodes.clear()
	_ensure_sandbox_bag_preset_btns(inner)
	if state == null:
		return
	var ids: Array[int] = state.sandbox_enabled_ammo_ids()
	if ids.is_empty():
		_sb_label(inner, "没有已入库的子弹", 0.0, true)
	for aid in ids:
		_sb_build_ammo_row(inner, aid)
	_refresh_sandbox_console_counts()
	if scroll != null:
		scroll.scroll_vertical = keep_y


func _prepare_sandbox_console_chrome() -> void:
	if dev_panel == null:
		return
	# 不透明底板，避免顶栏 HP/菜单字透出来
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.11, 0.16, 1.0)
	style.set_border_width_all(2)
	style.border_color = Color(0.45, 0.55, 0.75, 0.9)
	style.set_corner_radius_all(10)
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	dev_panel.add_theme_stylebox_override("panel", style)
	dev_panel.z_index = 80
	var vbox: VBoxContainer = dev_panel.get_node_or_null("DevMargin/DevVBox") as VBoxContainer
	if vbox == null:
		return
	var tabs: Control = vbox.get_node_or_null("SandboxTabs") as Control
	if tabs != null:
		tabs.visible = false
	var title := dev_panel.get_node_or_null("DevMargin/DevVBox/DevHeader/DevTitle") as Label
	if title != null:
		title.text = "沙盒控制台"
		title.add_theme_font_size_override("font_size", SB_FONT)
	var close := get_node_or_null("%DevClose") as Button
	if close != null:
		close.text = "收起"
		close.custom_minimum_size = Vector2(150, SB_TOUCH_H)
		close.add_theme_font_size_override("font_size", SB_FONT)
	var scroll2 := vbox.get_node_or_null("DevScroll") as ScrollContainer
	if scroll2 != null:
		scroll2.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_ensure_sandbox_clear_bag_btn(vbox, scroll2)
	dev_panel.z_index = 80
	dev_panel.mouse_filter = Control.MOUSE_FILTER_STOP


func _ensure_sandbox_clear_bag_btn(vbox: VBoxContainer, scroll: ScrollContainer) -> void:
	## 钉在滚动区上方：一键只清袋，手和弹仓不动；袋会保持空直到再加弹。
	var btn := vbox.get_node_or_null("SandboxClearBag") as Button
	if btn == null:
		btn = Button.new()
		btn.name = "SandboxClearBag"
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if scroll != null:
			vbox.add_child(btn)
			vbox.move_child(btn, scroll.get_index())
		else:
			vbox.add_child(btn)
		_sb_bind_scroll_drag(btn, Callable(self, "_on_sandbox_clear_bag"))
	btn.text = "清空弹药袋"
	btn.custom_minimum_size = Vector2(0, SB_AMMO_BTN_H)
	btn.add_theme_font_size_override("font_size", SB_AMMO_BTN_FONT)
	btn.disabled = state == null or state.bag.is_empty()
	btn.tooltip_text = "只清空弹药袋，手里和弹仓里的子弹不动"


func _sandbox_type_color(ammo_id: int) -> Color:
	var tag := FireResolver.type_tag(ammo_id)
	if tag != "" and AmmoColors.TAG_DEFAULTS.has(tag):
		return AmmoColors.TAG_DEFAULTS[tag]["bg"]
	return Color(0.55, 0.58, 0.64)


func _sb_build_ammo_row(parent: Control, ammo_id: int) -> void:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := StyleBoxFlat.new()
	var col: Color = _sandbox_type_color(ammo_id)
	sb.bg_color = Color(0.10, 0.11, 0.15, 0.96)
	sb.border_width_left = 8
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = col
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	card.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	card.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	var name_l := Label.new()
	var tag := FireResolver.type_tag(ammo_id)
	var tag_txt := ("[%s] " % tag) if tag != "" else ""
	name_l.text = tag_txt + str(DataRegistry.get_ammo(ammo_id).get("name", ammo_id))
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.clip_text = true
	name_l.add_theme_font_size_override("font_size", SB_FONT)
	name_l.add_theme_color_override("font_color", col.lightened(0.15))
	head.add_child(name_l)
	var bag_lab := Label.new()
	bag_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bag_lab.custom_minimum_size = Vector2(90, 0)
	bag_lab.add_theme_font_size_override("font_size", SB_FONT_SMALL)
	head.add_child(bag_lab)
	var hand_lab := Label.new()
	hand_lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hand_lab.custom_minimum_size = Vector2(90, 0)
	hand_lab.add_theme_font_size_override("font_size", SB_FONT_SMALL)
	head.add_child(hand_lab)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", SB_GAP)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(row)
	var b_bag_plus := _sb_console_btn(row, "袋+", func(id := ammo_id):
		if state != null:
			state.sandbox_add_ammo(id, CombatConstants.SANDBOX_BAG_ADD_PER_TAP, 0.0)
			_refresh()
	)
	var b_bag_minus := _sb_console_btn(row, "袋-", func(id := ammo_id):
		if state != null:
			state.sandbox_remove_ammo_from_bag(id, 1)
			_refresh()
	)
	var b_hand_plus := _sb_console_btn(row, "手+", func(id := ammo_id):
		if state != null:
			state.sandbox_add_to_hand(id, 1)
			_refresh()
	)
	var b_hand_minus := _sb_console_btn(row, "手-", func(id := ammo_id):
		if state != null:
			state.sandbox_remove_from_hand(id, 1)
			_refresh()
	)
	_sb_count_nodes[ammo_id] = {
		"bag": bag_lab,
		"hand": hand_lab,
		"bag_plus": b_bag_plus,
		"bag_minus": b_bag_minus,
		"hand_plus": b_hand_plus,
		"hand_minus": b_hand_minus,
	}
	parent.add_child(card)
	_sb_bind_scroll_drag(card)


func _sb_find_scroll(node: Node) -> ScrollContainer:
	## 先沿父节点找滚动区；钉在滚动区上方的按钮（清空袋等）再在同一控制台里找列表。
	var n: Node = node
	while n != null:
		if n is ScrollContainer:
			return n
		n = n.get_parent()
	n = node
	while n != null:
		if n is VBoxContainer:
			var named := n.find_child("DevScroll", true, false) as ScrollContainer
			if named != null:
				return named
			for c in n.get_children():
				if c is ScrollContainer:
					return c as ScrollContainer
		n = n.get_parent()
	if dev_panel != null:
		return dev_panel.find_child("DevScroll", true, false) as ScrollContainer
	return null


func _sb_bind_scroll_drag(ctrl: Control, on_tap: Callable = Callable()) -> void:
	ctrl.set_meta("_sb_scroll_tap", on_tap)
	if bool(ctrl.get_meta("_sb_scroll_bound", false)):
		return
	ctrl.set_meta("_sb_scroll_bound", true)
	# 禁用钮在 Godot 4 仍会发 gui_input 信号（只是自身不再处理按下），这样灰掉的还原也不会变成拖不动的死区。
	ctrl.gui_input.connect(func(event: InputEvent):
		var tap = ctrl.get_meta("_sb_scroll_tap")
		_sb_on_scroll_gui_input(ctrl, event, tap if tap is Callable else Callable())
	)


func _sb_on_scroll_gui_input(ctrl: Control, event: InputEvent, on_tap: Callable) -> void:
	var scroll := _sb_find_scroll(ctrl)
	var pos := Vector2.ZERO
	var is_press := false
	var is_release := false
	var is_drag := false
	var rel_y := 0.0
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		is_press = event.pressed
		is_release = not event.pressed
	elif event is InputEventScreenTouch:
		pos = event.position
		is_press = event.pressed
		is_release = not event.pressed
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		pos = event.position
		is_drag = true
		rel_y = event.relative.y
	elif event is InputEventScreenDrag:
		pos = event.position
		is_drag = true
		rel_y = event.relative.y
	else:
		return
	if is_press:
		ctrl.set_meta("_sb_press_pos", pos)
		ctrl.set_meta("_sb_dragging", false)
		# 同一次按下可能同时来鼠标和触屏事件，只允许触发一次点按。
		ctrl.set_meta("_sb_tap_armed", true)
		return
	if is_drag and ctrl.has_meta("_sb_press_pos"):
		var origin: Vector2 = ctrl.get_meta("_sb_press_pos")
		if not bool(ctrl.get_meta("_sb_dragging", false)) and pos.distance_to(origin) >= SB_TAP_MAX_PX:
			ctrl.set_meta("_sb_dragging", true)
			ctrl.set_meta("_sb_tap_armed", false)
			if ctrl is BaseButton:
				(ctrl as BaseButton).set_pressed_no_signal(false)
		if bool(ctrl.get_meta("_sb_dragging", false)) and scroll != null:
			scroll.scroll_vertical -= int(round(rel_y))
			ctrl.accept_event()
		return
	if is_release:
		var dragging: bool = bool(ctrl.get_meta("_sb_dragging", false))
		var armed: bool = bool(ctrl.get_meta("_sb_tap_armed", false))
		ctrl.set_meta("_sb_dragging", false)
		ctrl.set_meta("_sb_tap_armed", false)
		if ctrl.has_meta("_sb_press_pos"):
			ctrl.remove_meta("_sb_press_pos")
		if dragging:
			if ctrl is BaseButton:
				(ctrl as BaseButton).set_pressed_no_signal(false)
			ctrl.accept_event()
			return
		if armed and on_tap.is_valid() and not (ctrl is BaseButton and (ctrl as BaseButton).disabled):
			on_tap.call()
			ctrl.accept_event()


func _sb_console_btn(parent: Control, label: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(SB_AMMO_BTN_MIN_W, SB_AMMO_BTN_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", SB_AMMO_BTN_FONT)
	_sb_bind_scroll_drag(b, cb)
	parent.add_child(b)
	return b


func _refresh_sandbox_console_counts() -> void:
	var clear_btn := dev_panel.get_node_or_null("DevMargin/DevVBox/SandboxClearBag") as Button if dev_panel != null else null
	if clear_btn != null:
		clear_btn.disabled = state == null or state.bag.is_empty()
	if state == null or _sb_count_nodes.is_empty():
		return
	for aid in _sb_count_nodes.keys():
		var nodes: Dictionary = _sb_count_nodes[aid]
		var bag_n: int = state.count_ammo_in_bag(int(aid))
		var hand_n: int = state.count_ammo_in_hand(int(aid))
		(nodes["bag"] as Label).text = "袋 %d" % bag_n
		(nodes["hand"] as Label).text = "手 %d" % hand_n
		(nodes["bag_minus"] as Button).disabled = bag_n <= 0
		(nodes["hand_minus"] as Button).disabled = hand_n <= 0
		(nodes["hand_plus"] as Button).disabled = state.hand.size() >= CombatConstants.HAND_SIZE


func _ensure_sandbox_tabs() -> void:
	## 旧页签已删除；若场景里还留着就藏起来。
	_prepare_sandbox_console_chrome()


func _sandbox_select_tab(_idx: int) -> void:
	## 兼容旧测试/截图脚本：不再有页签，只刷新控制台。
	_rebuild_dev_tool_body()


func _fit_sandbox_panel() -> void:
	## 从画面上方弹出，约占屏高三分之一，且下沿不盖住弹药袋/手区。
	if dev_panel == null:
		return
	var vp := get_viewport_rect().size if is_inside_tree() else Vector2(720, 1280)
	var top_y: float = 8.0
	var want_bottom: float = vp.y * SB_CONSOLE_FRAC
	var bag_limit: float = vp.y * 0.62
	if bag_panel != null and bag_panel.is_visible_in_tree() and bag_panel.get_global_rect().position.y > 80.0:
		bag_limit = minf(bag_limit, bag_panel.get_global_rect().position.y - 8.0)
	if hand_panel != null and hand_panel.is_visible_in_tree() and hand_panel.get_global_rect().position.y > 80.0:
		bag_limit = minf(bag_limit, hand_panel.get_global_rect().position.y - 8.0)
	var mid := get_node_or_null("Margin/RootVBox/MidPanel") as Control
	if mid != null and mid.get_global_rect().position.y > 80.0:
		bag_limit = minf(bag_limit, mid.get_global_rect().position.y - 8.0)
	var bottom_y: float = minf(want_bottom, bag_limit)
	if bottom_y - top_y < 160.0:
		bottom_y = top_y + 160.0
	dev_panel.custom_minimum_size = Vector2(0, 0)
	dev_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	dev_panel.offset_left = 8.0
	dev_panel.offset_right = -8.0
	dev_panel.offset_top = top_y
	dev_panel.offset_bottom = -(vp.y - bottom_y)
	dev_panel.z_index = 80


func _sandbox_panel_top() -> float:
	## 仍给统计 HUD 定位用：控制台打开时取控制台下沿，否则用默认偏上位置。
	if _dev_open and dev_panel != null and dev_panel.visible:
		return dev_panel.get_global_rect().end.y + 4.0
	return 8.0


# —— 大号控件 ——

func _sb_btn(parent: Control, label: String, cb: Callable, min_w: float = 0.0) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(min_w, SB_TOUCH_H)
	b.add_theme_font_size_override("font_size", SB_FONT)
	if min_w <= 0.0:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _sb_label(parent: Control, text: String, min_w: float = 0.0, expand: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(min_w, 0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", SB_FONT_SMALL)
	l.clip_text = true
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l


func _sb_row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", SB_GAP)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(r)
	return r


# —— v0.4.20 伤害统计 HUD（v0.4.67 起放在转轮下方左侧空位，下方面板按钮恢复高度）——

func _ensure_sandbox_stats_hud() -> void:
	if _sb_stats_panel != null:
		return
	_sb_stats_panel = PanelContainer.new()
	_sb_stats_panel.name = "SandboxStatsHud"
	# 进下方面板布局，不再浮在战斗区上，也不拦截袋/手/转轮/操作键。
	_sb_stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb_stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_stats_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.1, 0.9)
	sb.set_border_width_all(2)
	sb.border_color = Color(0.92, 0.72, 0.35, 0.9)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 8
	sb.content_margin_right = 6
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	_sb_stats_panel.add_theme_stylebox_override("panel", sb)
	var outer := VBoxContainer.new()
	outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_theme_constant_override("separation", 0)
	_sb_stats_panel.add_child(outer)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	outer.add_child(row)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	_sb_stats_main = Label.new()
	_sb_stats_main.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb_stats_main.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sb_stats_main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_stats_main.add_theme_font_size_override("font_size", 18)
	_sb_stats_main.add_theme_color_override("font_color", Color(1.0, 0.92, 0.55))
	col.add_child(_sb_stats_main)
	_sb_stats_sub = Label.new()
	_sb_stats_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb_stats_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sb_stats_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_stats_sub.add_theme_font_size_override("font_size", 15)
	_sb_stats_sub.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
	col.add_child(_sb_stats_sub)
	_sb_stats_mod = Label.new()
	_sb_stats_mod.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sb_stats_mod.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sb_stats_mod.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_stats_mod.add_theme_font_size_override("font_size", 15)
	_sb_stats_mod.add_theme_color_override("font_color", Color(0.95, 0.82, 0.55))
	# 修正行单独全宽，避免被右侧「清零」挤窄后提前换行撑高。
	outer.add_child(_sb_stats_mod)
	var clear := Button.new()
	clear.name = "StatsClear"
	clear.text = "清零"
	clear.focus_mode = Control.FOCUS_NONE
	clear.mouse_filter = Control.MOUSE_FILTER_STOP
	clear.custom_minimum_size = Vector2(88, SB_TOUCH_H)
	clear.add_theme_font_size_override("font_size", 21)
	clear.pressed.connect(func():
		if state != null:
			state.damage_stats_reset()
			_refresh()
	)
	row.add_child(clear)
	_place_sandbox_stats_hud()


func _restore_bottom_action_space() -> void:
	## v0.4.66 曾把统计条插进下方面板并压矮按钮；现已移走，恢复操作区。
	var section := get_node_or_null("Margin/RootVBox/BottomPanel/BottomSection") as VBoxContainer
	if section != null:
		section.add_theme_constant_override("separation", 10)
	for raw in [btn_manual_load, btn_auto_load, btn_fire]:
		var btn := raw as Button
		if btn != null:
			var m: Vector2 = btn.custom_minimum_size
			btn.custom_minimum_size = Vector2(m.x, maxf(m.y, 160.0))
	if _sb_fire_split != null and is_instance_valid(_sb_fire_split):
		var sm: Vector2 = _sb_fire_split.custom_minimum_size
		_sb_fire_split.custom_minimum_size = Vector2(sm.x, maxf(sm.y, 160.0))


func _place_sandbox_stats_hud() -> void:
	if _sb_stats_panel == null:
		return
	_restore_bottom_action_space()
	var mag_col: VBoxContainer = get_node_or_null("Margin/RootVBox/MidPanel/MidSection/MagCol") as VBoxContainer
	var parent := _sb_stats_panel.get_parent()
	if mag_col != null and parent != mag_col:
		if parent != null:
			parent.remove_child(_sb_stats_panel)
		mag_col.add_child(_sb_stats_panel)
		var speed: Node = mag_col.get_node_or_null("CombatSpeedRow")
		var wheel: Node = mag_col.get_node_or_null("MagWheel")
		if speed != null:
			mag_col.move_child(_sb_stats_panel, speed.get_index() + 1)
		elif wheel != null:
			mag_col.move_child(_sb_stats_panel, wheel.get_index() + 1)
	_sb_stats_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sb_stats_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_fit_sandbox_stats_hud_height()


func _fit_sandbox_stats_hud_height() -> void:
	if _sb_stats_panel == null:
		return
	var mag_col: Control = get_node_or_null("Margin/RootVBox/MidPanel/MidSection/MagCol") as Control
	var mid: Control = get_node_or_null("Margin/RootVBox/MidPanel") as Control
	var mid_bottom: float = mid.get_global_rect().end.y if mid != null else 952.0
	var col_w: float = mag_col.size.x if mag_col != null and mag_col.size.x > 8.0 else MUZZLE_SLOT_W
	var text_w: float = maxf(col_w - 24.0, 160.0)
	if _sb_stats_mod != null and _sb_stats_mod.size.x >= 32.0:
		text_w = _sb_stats_mod.size.x
	var want: float = 96.0
	var extra: float = 0.0
	for lab in [_sb_stats_main, _sb_stats_sub, _sb_stats_mod]:
		if lab == null or lab.text.is_empty():
			continue
		var font: Font = lab.get_theme_font("font")
		var fs: int = lab.get_theme_font_size("font_size")
		if font == null:
			continue
		extra += font.get_multiline_string_size(lab.text, HORIZONTAL_ALIGNMENT_LEFT, text_w, fs).y
	want = maxf(want, extra + 16.0)
	# 留在中段下沿之内，不要伸进下方操作区或盖住转轮。
	var top_y: float = _sb_stats_panel.get_global_rect().position.y
	if top_y > 8.0:
		want = minf(want, maxf(72.0, mid_bottom - top_y - 6.0))
	else:
		want = minf(want, 200.0)
	_sb_stats_panel.custom_minimum_size = Vector2(0.0, want)
	_sb_stats_panel.visible = state != null and state.sandbox_mode and state.phase != CombatState.Phase.LOST




func sandbox_stats_text() -> Dictionary:
	## UI/测试：DPS 两行 + 实时伤害修正（倍率与固定加伤分开写，不把固定加伤叫成倍率）。
	var w: int = int(CombatConstants.SANDBOX_DPS_WINDOW_SEC)
	var mod: String = "伤害修正：无"
	if state != null:
		mod = state.sandbox_damage_modifiers_text()
	return {
		"main": "DPS(近%d秒) %.1f   单次最大 %d" % [w, state.damage_stats_dps(), state.damage_stats_recent_max_hit()],
		"sub": "总伤害 %d · 历史单次最大 %d · 结算 %d 次" % [state.dmg_stats_total, state.dmg_stats_peak_hit, state.dmg_stats_hits],
		"mod": mod,
	}


func _update_sandbox_stats_hud() -> void:
	if state == null or not state.sandbox_mode:
		if _sb_stats_panel != null:
			_sb_stats_panel.visible = false
			_place_sandbox_stats_hud()
		return
	_ensure_sandbox_stats_hud()
	if _dev_open and dev_panel != null and absf(dev_panel.offset_top - _sandbox_panel_top()) > 1.0:
		_fit_sandbox_panel()
	_sb_stats_panel.visible = state.phase != CombatState.Phase.LOST
	var t := sandbox_stats_text()
	_sb_stats_main.text = str(t["main"])
	_sb_stats_sub.text = str(t["sub"])
	if _sb_stats_mod != null:
		_sb_stats_mod.text = str(t.get("mod", "伤害修正：无"))
	_place_sandbox_stats_hud()


func _dev_make_column(title: String) -> Dictionary:
	var root := VBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 6)
	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45))
	root.add_child(t)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(200, 760)
	root.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 4)
	scroll.add_child(box)
	return {"root": root, "box": box}


func _dev_add_btn(parent: Control, label: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = label
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)


func _cancel_reward_show_delay() -> void:
	_reward_delay_token += 1
	_reward_delaying = false


func _open_reward_panel_now() -> void:
	if state == null or _reward_open:
		return
	if not state.reward_pending and not state.campaign_offer_pending:
		return
	if state.phase == CombatState.Phase.LOST:
		return
	_reward_delaying = false
	_set_reward_open(true)
	if result_label != null:
		if state.campaign_offer_pending:
			result_label.text = "开局自选：从三发子弹中选一加入弹药袋"
		else:
			result_label.text = "升级！Lv%d · 请选择奖励" % state.level
		result_label.visible = true


func _start_reward_show_delay() -> void:
	## 怪死/清场后等 REWARD_SHOW_DELAY_SEC 再弹奖励面板。
	## 延迟为 0 时同一帧打开（v0.3.9「立即弹出」），避免 SceneTreeTimer(0) 再等一帧。
	if _reward_open or state == null or not state.reward_pending:
		return
	if REWARD_SHOW_DELAY_SEC <= 0.0:
		_open_reward_panel_now()
		return
	_reward_delaying = true
	_reward_delay_token += 1
	var token: int = _reward_delay_token
	await get_tree().create_timer(REWARD_SHOW_DELAY_SEC).timeout
	if not is_inside_tree():
		return
	if token != _reward_delay_token:
		return
	_reward_delaying = false
	_open_reward_panel_now()


func _ensure_wave_banner() -> void:
	if (
		_wave_banner_label != null and is_instance_valid(_wave_banner_label)
		and _wave_banner_dimmer != null and is_instance_valid(_wave_banner_dimmer)
	):
		return
	if _wave_banner_dimmer == null or not is_instance_valid(_wave_banner_dimmer):
		var dim := ColorRect.new()
		dim.name = "WaveBannerDimmer"
		dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dim.color = Color(0.02, 0.02, 0.05, 0.62)
		dim.z_index = Z_WAVE_BANNER_DIMMER
		dim.visible = false
		dim.modulate = Color(1, 1, 1, 0)
		add_child(dim)
		_wave_banner_dimmer = dim
	if _wave_banner_label == null or not is_instance_valid(_wave_banner_label):
		var lab := Label.new()
		lab.name = "WaveBanner"
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lab.add_theme_font_size_override("font_size", WAVE_BANNER_FONT_SIZE)
		lab.add_theme_color_override("font_color", Color(1.0, 0.94, 0.62, 1.0))
		lab.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 0.92))
		lab.add_theme_constant_override("outline_size", 14)
		lab.z_index = Z_WAVE_BANNER
		lab.visible = false
		lab.modulate = Color(1, 1, 1, 0)
		add_child(lab)
		_wave_banner_label = lab
	else:
		_wave_banner_label.add_theme_font_size_override("font_size", WAVE_BANNER_FONT_SIZE)
		_wave_banner_label.add_theme_constant_override("outline_size", 14)


func _play_wave_banner(wave_n: int) -> void:
	## rush!：每波开战前大字居中「第N波」+ 背景遮罩，渐显→停→渐隐。
	_ensure_wave_banner()
	_wave_bannering = true
	_wave_banner_label.text = "第%d波" % wave_n
	_wave_banner_label.visible = true
	_wave_banner_label.modulate = Color(1, 1, 1, 0)
	if _wave_banner_dimmer != null and is_instance_valid(_wave_banner_dimmer):
		_wave_banner_dimmer.visible = true
		_wave_banner_dimmer.modulate = Color(1, 1, 1, 0)
	_refresh_hud_only()
	var tw_in := create_tween()
	tw_in.set_parallel(true)
	tw_in.tween_property(_wave_banner_label, "modulate:a", 1.0, WAVE_BANNER_FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _wave_banner_dimmer != null and is_instance_valid(_wave_banner_dimmer):
		tw_in.tween_property(_wave_banner_dimmer, "modulate:a", 1.0, WAVE_BANNER_FADE_IN).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tw_in.finished
	var tw_hold := create_tween()
	tw_hold.tween_interval(WAVE_BANNER_HOLD)
	await tw_hold.finished
	var tw_out := create_tween()
	tw_out.set_parallel(true)
	tw_out.tween_property(_wave_banner_label, "modulate:a", 0.0, WAVE_BANNER_FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	if _wave_banner_dimmer != null and is_instance_valid(_wave_banner_dimmer):
		tw_out.tween_property(_wave_banner_dimmer, "modulate:a", 0.0, WAVE_BANNER_FADE_OUT).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await tw_out.finished
	if is_instance_valid(_wave_banner_label):
		_wave_banner_label.visible = false
	if _wave_banner_dimmer != null and is_instance_valid(_wave_banner_dimmer):
		_wave_banner_dimmer.visible = false
	_wave_bannering = false
	_refresh()


func _refresh() -> void:
	_update_sandbox_stats_hud()
	if state != null and state.sandbox_mode and _dev_open:
		_refresh_sandbox_console_counts()
	phase_label.text = "阶段：%s" % state.phase_name()
	phase_label.add_theme_color_override("font_color", COL_PHASE)
	hp_label.text = "HP %d / %d" % [state.player_hp, state.player_max_hp]
	var hp_ratio := float(state.player_hp) / float(maxi(state.player_max_hp, 1))
	hp_label.add_theme_color_override("font_color", COL_HP_LOW if hp_ratio <= 0.35 else COL_HP_OK)
	bag_label.text = "袋 %d" % state.bag.size()
	bag_label.add_theme_color_override("font_color", COL_BAG)
	discard_label.text = "弃 %d" % state.discard.size()
	discard_label.add_theme_color_override("font_color", COL_DISCARD)
	gold_label.text = "金币 %d" % state.gold
	gold_label.add_theme_color_override("font_color", COL_GOLD)
	turn_label.text = _status_line_text()
	turn_label.add_theme_color_override("font_color", COL_TURN)
	# 动画/射击中才锁按钮；手装会话进行中不锁，以便继续手装或中途开火
	var busy := _busy() or state.is_busy_firing()
	btn_manual_load.disabled = busy or is_magazine_interaction_locked() or not state.can_dump_to_hand()
	if btn_auto_load != null:
		btn_auto_load.disabled = busy or is_magazine_interaction_locked() or not state.can_auto_load_from_hand()
	btn_fire.disabled = _fire_blocked() or not state.can_fire()
	_refresh_sandbox_fire_buttons()
	_refresh_sandbox_preset_buttons()
	btn_next_wave.disabled = state.phase != CombatState.Phase.LOST
	_refresh_board()
	if not _wheel_animating:
		_refresh_mag()
	_reconcile_hand_catch_bodies()
	_refresh_bag_list()
	_refresh_hand_list()
	_refresh_muzzle_hud()
	_refresh_xp_bar()
	match state.phase:
		CombatState.Phase.LOST:
			_cancel_reward_show_delay()
			_drop_uncollected_pickups()
			if state.lose_reason == CombatState.LoseReason.AMMO_EXHAUSTED:
				result_label.text = "失败：弹药耗尽"
			else:
				result_label.text = "失败：血量归零"
			result_label.visible = true
			btn_next_wave.visible = true
			if state.campaign_mode:
				btn_next_wave.text = "重新开始闯关"
			elif state.sandbox_mode:
				btn_next_wave.text = "重新开始沙盒"
			else:
				btn_next_wave.text = "重新开始 rush!"
			btn_next_wave.disabled = false
			if _reward_open:
				_set_reward_open(false)
			_apply_campaign_presentation()
		CombatState.Phase.WON:
			_cancel_reward_show_delay()
			if state.campaign_mode:
				result_label.text = "闯关胜利！"
				result_label.visible = true
				btn_next_wave.visible = true
				btn_next_wave.text = "重新开始闯关"
				btn_next_wave.disabled = false
			else:
				result_label.visible = false
				btn_next_wave.visible = false
			if _reward_open:
				_set_reward_open(false)
			_apply_campaign_presentation()
		_:
			btn_next_wave.visible = false
			if state.campaign_offer_pending:
				result_label.text = "开局自选：从三发子弹中选一加入弹药袋"
				result_label.visible = true
				_cancel_reward_show_delay()
				if _reward_open:
					_refresh_reward_panel()
				else:
					_open_reward_panel_now()
			elif state.reward_pending:
				result_label.text = "升级！Lv%d · 请选择奖励" % state.level
				result_label.visible = true
				if _reward_open:
					_refresh_reward_panel()
				elif not _reward_delaying:
					_start_reward_show_delay()
			else:
				_cancel_reward_show_delay()
				result_label.visible = false
				if _reward_open:
					_set_reward_open(false)
			_apply_campaign_presentation()


func _status_line_text() -> String:
	## v0.3.8：无波次 → 显示等级 / 经验 / 存活时间（不再显示回合与第 N 波）。
	var sec: int = int(state.elapsed_sec)
	if state.campaign_mode:
		return "Lv%d · XP %d/%d · %s" % [state.level, state.xp, state.xp_needed(), state.campaign_progress_text()]
	var tag: String = "Boss!" if state.encounter_kind == CombatState.EncounterKind.BOSS else "rush!"
	return "Lv%d · XP %d/%d · %d:%02d · %s" % [state.level, state.xp, state.xp_needed(), sec / 60, sec % 60, tag]


func _ensure_xp_bar() -> void:
	## 战斗区（上 1/3）底部一条细经验条，放在 BoardRow 之后。
	if _xp_bar_root != null and is_instance_valid(_xp_bar_root):
		return
	if board_row == null or board_row.get_parent() == null:
		return
	var parent: Node = board_row.get_parent()
	_xp_bar_root = Control.new()
	_xp_bar_root.name = "XpBar"
	_xp_bar_root.custom_minimum_size = Vector2(0, 16)
	_xp_bar_root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_xp_bar_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := ColorRect.new()
	bg.name = "XpBg"
	bg.color = Color(0.0, 0.0, 0.0, 0.55)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.offset_top = 5
	bg.offset_bottom = -3
	_xp_bar_root.add_child(bg)
	_xp_bar_fill = ColorRect.new()
	_xp_bar_fill.name = "XpFill"
	_xp_bar_fill.color = Color(0.35, 0.85, 1.0, 0.95)
	_xp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar_fill.anchor_left = 0.0
	_xp_bar_fill.anchor_top = 0.0
	_xp_bar_fill.anchor_bottom = 1.0
	_xp_bar_fill.anchor_right = 0.0
	_xp_bar_fill.offset_top = 5
	_xp_bar_fill.offset_bottom = -3
	_xp_bar_root.add_child(_xp_bar_fill)
	_xp_bar_label = Label.new()
	_xp_bar_label.name = "XpLabel"
	_xp_bar_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_xp_bar_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_xp_bar_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_bar_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_xp_bar_label.add_theme_font_size_override("font_size", 11)
	_xp_bar_label.add_theme_color_override("font_color", Color(0.92, 0.97, 1.0))
	_xp_bar_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_xp_bar_label.add_theme_constant_override("outline_size", 4)
	_xp_bar_root.add_child(_xp_bar_label)
	parent.add_child(_xp_bar_root)
	parent.move_child(_xp_bar_root, board_row.get_index() + 1)


func _refresh_xp_bar() -> void:
	_ensure_xp_bar()
	if _xp_bar_fill == null or state == null:
		return
	var need: int = maxi(1, state.xp_needed())
	_xp_bar_fill.anchor_right = clampf(float(state.xp) / float(need), 0.0, 1.0)
	_xp_bar_label.text = "Lv%d  经验 %d / %d" % [state.level, state.xp, need]


func _drop_uncollected_pickups() -> void:
	## 战败：没捡到的金币可以消失。经验粒子一并清掉。
	if state != null:
		state.abandon_pending_gold()
	if _pickup_layer != null and is_instance_valid(_pickup_layer):
		for c in _pickup_layer.get_children():
			c.queue_free()


func _ensure_campaign_backdrop() -> void:
	if _campaign_backdrop != null and is_instance_valid(_campaign_backdrop):
		return
	_campaign_backdrop = CampaignBackdropScript.new()
	_campaign_backdrop.name = "CampaignBackdrop"
	_campaign_backdrop.z_as_relative = true
	_campaign_backdrop.z_index = 0
	_campaign_backdrop.show_behind_parent = false
	add_child(_campaign_backdrop)
	move_child(_campaign_backdrop, 0)
	var bg := get_node_or_null("Bg") as ColorRect
	if bg != null:
		bg.color = Color(0, 0, 0, 0)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# 让巷景画在纯色底之上、UI 之下
		if bg.get_index() < _campaign_backdrop.get_index():
			move_child(_campaign_backdrop, bg.get_index())
	_sync_campaign_backdrop()


func _sync_campaign_backdrop() -> void:
	_ensure_campaign_backdrop()
	var vs: Vector2 = size if size.x > 8.0 else Vector2(720, 1280)
	if is_inside_tree():
		vs = get_viewport_rect().size
	var gy_g: float = _board_ground_global_y()
	var bleft := 20.0
	var bright := vs.x - 20.0
	if board_row != null and board_row.get_child_count() > 0:
		var a: Control = board_row.get_child(0) as Control
		var b: Control = board_row.get_child(board_row.get_child_count() - 1) as Control
		if a != null:
			bleft = a.global_position.x
		if b != null:
			bright = b.global_position.x + b.size.x
	var inv := get_global_transform().affine_inverse()
	var local_gy: float = (inv * Vector2(0.0, gy_g)).y
	var local_l: float = (inv * Vector2(bleft, gy_g)).x
	var local_r: float = (inv * Vector2(bright, gy_g)).x
	_campaign_backdrop.position = Vector2.ZERO
	_campaign_backdrop.configure(vs, local_gy, local_l, local_r)



func _ensure_alley_props() -> void:
	clip_contents = true
	if _gumball_machine == null or not is_instance_valid(_gumball_machine):
		_gumball_machine = GumballMachineScript.new()
		_gumball_machine.name = "GumballMachine"
		_gumball_machine.z_as_relative = false
		_gumball_machine.z_index = 8
		add_child(_gumball_machine)
	if _trash_can == null or not is_instance_valid(_trash_can):
		_trash_can = TrashCanScript.new()
		_trash_can.name = "TrashCan"
		_trash_can.z_as_relative = false
		_trash_can.z_index = 8
		add_child(_trash_can)


func _hide_alley_props() -> void:
	if _gumball_machine != null:
		_gumball_machine.set_prop_visible(false)
	if _trash_can != null:
		_trash_can.set_prop_visible(false)
	if _alley_panel != null:
		_alley_panel.visible = false
	if _gumball_closeup != null:
		_gumball_closeup.close()


func _sync_alley_prop() -> void:
	_ensure_alley_props()
	if state == null or state.sandbox_mode or not state.alley_active():
		_hide_alley_props()
		return
	var cat_x: float = _player_foot_global_x()
	var gy_g: float = _board_ground_global_y()
	var left_g: float = state.alley_left_at(cat_x)
	var inv: Transform2D = get_global_transform().affine_inverse()
	var local_p: Vector2 = inv * Vector2(left_g, gy_g)
	var kind: String = state.alley_kind
	if kind == CampaignRules.ALLEY_GUMBALL:
		if _trash_can != null:
			_trash_can.set_prop_visible(false)
		_gumball_machine.set_grounded(local_p.x, local_p.y)
		_gumball_machine.set_prop_visible(true)
	else:
		if _gumball_machine != null:
			_gumball_machine.set_prop_visible(false)
		_trash_can.set_grounded(local_p.x, local_p.y)
		_trash_can.set_prop_visible(true)
	if state.alley_seq == CombatState.ALLEY_HOLD and kind == CampaignRules.ALLEY_GUMBALL:
		# 购买特写占满交互层：隐藏街上的小机器和中间模态，避免挡住出球口。
		if _gumball_machine != null:
			_gumball_machine.set_prop_visible(false)
		if _alley_panel != null:
			_alley_panel.visible = false
		_ensure_gumball_closeup()
		if _gumball_closeup != null and not _gumball_closeup.has_session():
			_gumball_closeup.color_lookup = Callable(self, "_ammo_colors")
			_gumball_closeup.name_lookup = Callable(self, "_ammo_bag_glyph")
			_gumball_closeup.begin_session(state.rng)
		_refresh_gumball_closeup()
		if _gumball_closeup != null:
			_gumball_closeup.present()
	elif state.alley_seq == CombatState.ALLEY_HOLD:
		if _gumball_closeup != null:
			_gumball_closeup.close()
		_ensure_alley_panel()
		_refresh_alley_panel()
		if _alley_panel != null:
			_alley_panel.visible = not _reward_open
	else:
		if _gumball_closeup != null:
			_gumball_closeup.close()
		if _alley_panel != null:
			_alley_panel.visible = false


func _tick_alley_anim(dt: float) -> void:
	if _gumball_machine != null and _gumball_machine.visible:
		_gumball_machine.tick_anim(dt)
	if _trash_can != null and _trash_can.visible:
		_trash_can.tick_anim(dt)
	if _gumball_closeup != null and _gumball_closeup.visible:
		_gumball_closeup.tick(dt)
		_refresh_gumball_closeup()


func _ensure_modal_canvas() -> void:
	if _modal_canvas != null:
		return
	_modal_canvas = CanvasLayer.new()
	_modal_canvas.name = "ModalCanvas"
	_modal_canvas.layer = 100
	add_child(_modal_canvas)
	_modal_root = Control.new()
	_modal_root.name = "ModalRoot"
	_modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_modal_canvas.add_child(_modal_root)
	_modal_root.size = size
	resized.connect(func(): _modal_root.size = size)


func _ensure_alley_panel() -> void:
	if _alley_panel != null and is_instance_valid(_alley_panel):
		return
	_alley_panel = PanelContainer.new()
	_alley_panel.name = "AlleyEventPanel"
	_alley_panel.visible = false
	_alley_panel.z_index = Z_MODAL_PANEL
	_alley_panel.set_anchors_preset(Control.PRESET_CENTER)
	_alley_panel.offset_left = -250.0
	_alley_panel.offset_top = -210.0
	_alley_panel.offset_right = 250.0
	_alley_panel.offset_bottom = 210.0
	_alley_panel.add_theme_stylebox_override("panel", UiStyle.panel_box(UiStyle.PANEL_MODAL, 1.0, 8, 14))
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_alley_panel.add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)
	_alley_title = Label.new()
	_alley_title.add_theme_font_size_override("font_size", 22)
	UiStyle.apply_label(_alley_title, COL_REWARD_TITLE, true)
	root.add_child(_alley_title)
	_alley_gold = Label.new()
	_alley_gold.add_theme_color_override("font_color", COL_GOLD)
	root.add_child(_alley_gold)
	_alley_hint = Label.new()
	_alley_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_alley_hint, COL_REWARD_HINT, true)
	root.add_child(_alley_hint)
	_alley_result = Label.new()
	_alley_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiStyle.apply_label(_alley_result, Color(0.86, 0.90, 0.93), true)
	root.add_child(_alley_result)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	root.add_child(actions)
	_alley_use_btn = Button.new()
	_alley_use_btn.custom_minimum_size = Vector2(180, 44)
	_alley_use_btn.pressed.connect(_on_alley_use)
	UiStyle.apply_text_button(_alley_use_btn)
	actions.add_child(_alley_use_btn)
	_alley_leave_btn = Button.new()
	_alley_leave_btn.custom_minimum_size = Vector2(160, 44)
	_alley_leave_btn.pressed.connect(_on_alley_leave)
	UiStyle.apply_text_button(_alley_leave_btn)
	actions.add_child(_alley_leave_btn)
	_modal_root.add_child(_alley_panel)


func _refresh_alley_panel() -> void:
	if _alley_panel == null or state == null:
		return
	var kind: String = state.alley_kind
	var title: String = CampaignRules.alley_event_title(kind)
	if _alley_title != null:
		_alley_title.text = title
	if _alley_gold != null:
		_alley_gold.text = "金币：%d" % state.gold
	var used: bool = state.alley_used
	if _alley_hint != null:
		if kind == CampaignRules.ALLEY_GUMBALL:
			var price: int = CampaignRules.gumball_price()
			if used:
				_alley_hint.text = "已经摇过一次。看完结果后可以继续赶路。"
			elif state.gold >= price:
				_alley_hint.text = "花 %d 金摇一次，随机得到一发奖励池子弹，加入弹药袋。也可以不花金币离开。" % price
			else:
				_alley_hint.text = "要 %d 金才能摇一次，现在不够。可以先离开，不扣金币。" % price
		else:
			if used:
				_alley_hint.text = "已经翻找过一次。看完结果后可以继续赶路。"
			else:
				_alley_hint.text = "免费翻找一次，可能找到子弹、金币或大量经验。也可以不翻直接离开。"
	if _alley_result != null:
		if not used:
			_alley_result.text = ""
		elif state.alley_award_kind == "bullet":
			var nm: String = _ammo_bag_glyph(state.alley_awarded_id) if has_method("_ammo_bag_glyph") else str(state.alley_awarded_id)
			var full: String = ""
			if state.has_method("_ammo_name"):
				full = state._ammo_name(state.alley_awarded_id)
			_alley_result.text = "得到子弹：%s" % (full if not full.is_empty() else nm)
		elif state.alley_award_kind == "gold":
			_alley_result.text = "得到金币：%d" % state.alley_award_amount
		elif state.alley_award_kind == "xp":
			_alley_result.text = "得到大量经验：+%d" % state.alley_award_amount
			if state.reward_pending or state.pending_levelups > 0:
				_alley_result.text += "（请先选完升级奖励）"
		else:
			_alley_result.text = ""
	if _alley_use_btn != null:
		if kind == CampaignRules.ALLEY_GUMBALL:
			_alley_use_btn.text = "投币购买（%d金）" % CampaignRules.gumball_price()
			_alley_use_btn.disabled = used or state.gold < CampaignRules.gumball_price()
		else:
			_alley_use_btn.text = "翻找"
			_alley_use_btn.disabled = used
		_alley_use_btn.visible = not used
	if _alley_leave_btn != null:
		_alley_leave_btn.text = "继续" if used else "离开"
		_alley_leave_btn.disabled = state.reward_pending or state.pending_levelups > 0


func _ensure_gumball_closeup() -> void:
	if _gumball_closeup != null and is_instance_valid(_gumball_closeup):
		return
	_gumball_closeup = GumballCloseupScript.new()
	_gumball_closeup.name = "GumballCloseup"
	_gumball_closeup.z_as_relative = false
	_gumball_closeup.z_index = Z_MODAL_PANEL + 2
	_gumball_closeup.use_pressed.connect(_on_alley_use)
	_gumball_closeup.leave_pressed.connect(_on_alley_leave)
	_gumball_closeup.lever_commit_requested.connect(_on_gumball_lever_commit)
	_gumball_closeup.ball_dispensed.connect(_on_gumball_ball_dispensed)
	_gumball_closeup.color_lookup = Callable(self, "_ammo_colors")
	_gumball_closeup.name_lookup = Callable(self, "_ammo_bag_glyph")
	_modal_root.add_child(_gumball_closeup)


func _refresh_gumball_closeup() -> void:
	if _gumball_closeup == null or state == null:
		return
	var price: int = CampaignRules.gumball_price()
	var used: bool = state.alley_used
	var hint := ""
	var result := ""
	if used and state.alley_awarded_id <= 0:
		hint = "已经拉过一次。等罩里那发从出球口掉下来。"
		result = "正在出球…"
	elif used:
		hint = "已经拉过一次。看球掉下来停住后，再继续赶路。"
		if state.alley_award_kind == "bullet":
			var full: String = state._ammo_name(state.alley_awarded_id) if state.has_method("_ammo_name") else _ammo_bag_glyph(state.alley_awarded_id)
			result = "得到子弹：%s" % full
	elif not state.can_gain_ammo(1):
		hint = state.ammo_full_hint() + "可以先离开，不扣金币。"
	elif state.gold >= price:
		hint = "向下拉杆到头才扣 %d 金，罩里已有的球会掉出一发。拉不到头不扣钱。也可以先离开。" % price
	else:
		hint = "要 %d 金才能拉杆出球，现在不够。可以先离开，不扣金币。" % price
	var leave_enabled: bool = state.alley_can_leave()
	if used:
		leave_enabled = leave_enabled and (state.alley_award_granted or _gumball_closeup.can_collect())
	_gumball_closeup.set_copy(
		CampaignRules.alley_event_title(CampaignRules.ALLEY_GUMBALL),
		"金币：%d" % state.gold,
		hint,
		result,
		"投币购买（%d金）" % price,
		not used,
		(not used) and state.gold >= price and state.can_gain_ammo(1),
		"继续" if used else "离开",
		leave_enabled
	)


func _on_gumball_lever_commit() -> void:
	if state == null or _gumball_closeup == null:
		return
	if _gumball_closeup.is_commit_accepted():
		return
	if state.alley_used:
		return
	if not state.alley_commit_pull():
		_gumball_closeup.reject_commit()
		_refresh_gumball_closeup()
		return
	_gumball_closeup.accept_commit()
	_refresh()
	_refresh_gumball_closeup()
	_update_dimmer()


func _on_gumball_ball_dispensed(aid: int) -> void:
	if state == null:
		return
	state.alley_note_dispensed(aid)
	_refresh()
	_refresh_gumball_closeup()


func _on_alley_use() -> void:
	if state == null:
		return
	if state.alley_used:
		return
	# 糖果机购买只能拉拉杆；这里只处理垃圾桶翻找。
	if state.alley_kind == CampaignRules.ALLEY_GUMBALL:
		return
	var ok: bool = state.alley_try_use()
	if ok and state.alley_kind == CampaignRules.ALLEY_TRASH:
		if _trash_can != null:
			_trash_can.play_rummage(state.alley_award_kind)
	_refresh()
	_refresh_alley_panel()
	_sync_alley_over_reward()
	_update_dimmer()


func _on_alley_leave() -> void:
	if state == null:
		return
	# 糖果机：球还没停稳时不能带走或跳过发奖。
	if state.alley_kind == CampaignRules.ALLEY_GUMBALL and state.alley_has_pending_grant():
		if _gumball_closeup == null or not _gumball_closeup.can_collect():
			return
		state.alley_collect_award()
	if not state.alley_skip():
		return
	if _alley_panel != null:
		_alley_panel.visible = false
	if _gumball_closeup != null:
		_gumball_closeup.close()
	if _gumball_machine != null:
		_gumball_machine.reset_anim()
	if _trash_can != null:
		_trash_can.reset_anim()
	_update_dimmer()
	_refresh()


func _ensure_shop_house() -> void:
	# 房子从右缘外进来、从左缘离开，由战斗视口自然裁切，不穿到窗外。
	clip_contents = true
	if _shop_house != null and is_instance_valid(_shop_house):
		return
	_shop_house = ShopHouseScript.new()
	_shop_house.name = "ShopHouse"
	_shop_house.z_as_relative = false
	_shop_house.z_index = 0
	# 挂在 Combat 根上，避免进 VBox 把板面挤乱；和 UnitBody 一样靠绝对 z 比先后。
	add_child(_shop_house)
	# 顶栏字和按钮仍压在房子上面，避免被屋顶挡住。
	for path in [
		"Margin/RootVBox/TopPanel/TopSection/TopButtons",
		"Margin/RootVBox/TopPanel/TopSection/TopBarPad",
	]:
		var chrome := get_node_or_null(path) as Control
		if chrome != null:
			chrome.z_index = 40


func _player_slot() -> Control:
	if board_row == null or board_row.get_child_count() <= CombatConstants.PLAYER_CELL:
		return null
	return board_row.get_child(CombatConstants.PLAYER_CELL) as Control


func _player_unit_body() -> Control:
	if board_row == null or board_row.get_child_count() <= CombatConstants.PLAYER_CELL:
		return null
	return board_row.get_child(CombatConstants.PLAYER_CELL).get_node_or_null("UnitBody") as Control


func _player_foot_global_x() -> float:
	if _skel_player != null and is_instance_valid(_skel_player):
		return _skel_player.global_position.x
	if board_row != null and board_row.get_child_count() > CombatConstants.PLAYER_CELL:
		var slot: Control = board_row.get_child(CombatConstants.PLAYER_CELL) as Control
		if slot != null:
			var rest: Vector2 = _unit_rest_position()
			return slot.global_position.x + rest.x + UNIT_W * 0.5
	return 80.0


func _sync_shop_house() -> void:
	_ensure_shop_house()
	if state == null or not state.shop_house_active() or state.sandbox_mode:
		if _shop_house != null:
			_shop_house.set_house_visible(false)
		_set_cat_house_hidden(false)
		return
	var cat_x: float = _player_foot_global_x()
	var gy_g: float = _board_ground_global_y()
	var left_g: float = state.shop_house_left_at(cat_x)
	var unit := _player_unit_body()
	if unit != null:
		_shop_house.attach_layers(unit)
	var host: CanvasItem = unit if unit != null else self
	var inv: Transform2D = host.get_global_transform().affine_inverse()
	var local_p: Vector2 = inv * Vector2(left_g, gy_g)
	# 先贴地再显示，避免一帧画在原点上造成「凭空出现」。
	_shop_house.set_grounded(local_p.x, local_p.y)
	_shop_house.set_house_visible(true)
	_shop_house.set_lit(_shop_open or state.shop_house_seq == CombatState.SHOP_HOUSE_INSIDE)
	var occ: String = state.shop_house_occlusion_at(cat_x)
	_apply_shop_house_occlusion(occ)


func _apply_shop_house_occlusion(occ: String) -> void:
	## 用前墙门洞挡住小猫，不要 visible 开关造成瞬间消失/出现。
	_cat_hidden_in_house = occ == "inside"
	# 前后墙与骨骼同在 UnitBody 内：街上骨骼 z>前墙，进门后骨骼 z<前墙。
	var house_on := state != null and state.shop_house_active()
	var door_z := occ != "outside"
	if _skel_player != null and is_instance_valid(_skel_player):
		_skel_player.visible = true
		_skel_player.z_as_relative = true
		if house_on:
			# 骨骼内部零件相对 z 最高约 4～5，进门后整只猫要低于前墙 20。
			_skel_player.z_index = 1 if door_z else 30
		else:
			_skel_player.z_index = 0
	# 格子上的血量字不要穿出墙面
	var unit := _player_unit_body()
	if unit != null:
		var info := unit.get_node_or_null("VBox") as CanvasItem
		if info != null:
			info.visible = (not house_on) or (occ == "outside")
	# 环不要穿出墙外或门楣；出屋后由 _update_player_status_rings 恢复。
	if _player_rings != null and is_instance_valid(_player_rings) and occ != "outside":
		_player_rings.visible = false


func _set_cat_house_hidden(hidden: bool) -> void:
	# 兼容旧调用：hidden 只表示「整只猫已在墙后」，不再隐藏猫本身。
	_apply_shop_house_occlusion("inside" if hidden else "outside")


func _ensure_shop_overlay() -> Panel:

	if _shop_overlay != null and is_instance_valid(_shop_overlay):
		return _shop_overlay
	_shop_overlay = Panel.new()
	_shop_overlay.name = "MapShopOverlay"
	_shop_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop_overlay.size = Vector2(UNIT_W, UNIT_H)
	_shop_overlay.top_level = true
	_shop_overlay.z_index = 6
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(8)
	style.bg_color = Color(0.85, 0.7, 0.2, 0.98)
	style.border_color = Color(1.0, 0.92, 0.45)
	style.set_border_width_all(3)
	_shop_overlay.add_theme_stylebox_override("panel", style)
	var lab := Label.new()
	lab.text = "商店"
	lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lab.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lab.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lab.add_theme_color_override("font_color", Color(0.15, 0.1, 0.0))
	lab.add_theme_font_size_override("font_size", 15)
	lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shop_overlay.add_child(lab)
	add_child(_shop_overlay)
	_shop_overlay.visible = false
	return _shop_overlay


func map_shop_global_x() -> float:
	## 商店块左上角全局 x（由逻辑连续格坐标纯函数算出；同一帧多次调用结果一致）。-1 = 不在场。
	if state == null or board_row == null or state.shop_cell < 0:
		return -1.0
	var i: int = state.shop_cell
	if i < 0 or i >= board_row.get_child_count():
		return -1.0
	var slot: Control = board_row.get_child(i) as Control
	if slot == null:
		return -1.0
	var rest := _unit_rest_position()
	var rest_g: Vector2 = slot.get_global_transform() * rest - slot.get_global_transform() * Vector2.ZERO
	var pitch := float(CELL_W) * slot.get_global_transform().get_scale().x
	if i + 1 < board_row.get_child_count():
		var nxt: Control = board_row.get_child(i + 1) as Control
		if nxt != null:
			var dx: float = nxt.global_position.x - slot.global_position.x
			if absf(dx) > 1.0:
				pitch = dx
	elif i > 0:
		var prv: Control = board_row.get_child(i - 1) as Control
		if prv != null:
			var dx2: float = slot.global_position.x - prv.global_position.x
			if absf(dx2) > 1.0:
				pitch = dx2
	return slot.global_position.x + rest_g.x - state.shop_glide_fraction() * pitch


func _position_map_shop() -> void:
	## v0.4.26：商店是独立覆盖块，位置只由 shop_cell + 本格滑行比例决定（幂等）。
	## _process 每帧调，_refresh_board 也调 → 任意时刻刷新棋盘都不会把它弹回格心。
	var ov: Panel = _ensure_shop_overlay()
	var gx: float = map_shop_global_x()
	if gx < 0.0 or _shop_open:
		ov.visible = false
		return
	var slot: Control = board_row.get_child(state.shop_cell) as Control
	ov.visible = true
	ov.size = Vector2(UNIT_W, UNIT_H)
	var rest_y: Vector2 = slot.get_global_transform() * Vector2(0.0, _unit_rest_position().y) - slot.get_global_transform() * Vector2.ZERO
	ov.global_position = Vector2(gx, slot.global_position.y + rest_y.y)


func _acquire_burn_vfx() -> Node2D:
	var fx: Node2D = null
	while not _burn_vfx_pool.is_empty():
		fx = _burn_vfx_pool.pop_back() as Node2D
		if fx != null and is_instance_valid(fx):
			break
		fx = null
	if fx == null:
		fx = BurnVfxScript.new()
		fx.name = "BurnVfx"
	return fx


func _release_burn_vfx(fx: Node2D) -> void:
	if fx == null or not is_instance_valid(fx):
		return
	if fx.get_parent() != null:
		fx.get_parent().remove_child(fx)
	if fx.has_method("set_burn_active"):
		fx.call("set_burn_active", false)
	fx.visible = false
	if _burn_vfx_pool.size() < 12:
		_burn_vfx_pool.append(fx)
	else:
		fx.queue_free()


func _tick_enemy_bleed_visuals(delta_sec: float) -> void:
	## 持续滴血只跟战斗钟走；不改既有命中飙血/碎块池上限。
	if delta_sec <= 0.0:
		return
	for sk in _skel_enemies.values():
		if sk != null and is_instance_valid(sk) and sk.has_method("tick_bleed_visual"):
			sk.tick_bleed_visual(delta_sec)


func _update_burn_vfx() -> void:
	## v0.4.34：全身火+烟，优先挂 SkeletonEnemy，随走位；池化复用。
	if state == null:
		return
	var live := {}
	for e in state.enemies:
		if e == null or not e.is_alive() or e.burn_stacks <= 0:
			continue
		var eid: int = e.get_instance_id()
		live[eid] = e
		var fx: Node2D = _burn_vfx_by_eid.get(eid) as Node2D
		var sk: SkeletonEnemy = _skel_enemies.get(eid) as SkeletonEnemy
		var host: Node = null
		var scale_mul := 1.0
		if sk != null and is_instance_valid(sk) and not sk.is_dead:
			host = sk
			scale_mul = sk.scale.x if sk.scale.x > 0.01 else 1.0
		elif board_row != null and e.cell >= 0 and e.cell < board_row.get_child_count():
			var slot: Control = board_row.get_child(e.cell) as Control
			if slot != null:
				host = slot.get_node_or_null("UnitBody")
		if host == null:
			continue
		if fx == null or not is_instance_valid(fx):
			fx = _acquire_burn_vfx()
			_burn_vfx_by_eid[eid] = fx
		if fx.get_parent() != host:
			if fx.get_parent() != null:
				fx.get_parent().remove_child(fx)
			host.add_child(fx)
		fx.visible = true
		if fx.has_method("set_burn_active"):
			fx.call("set_burn_active", true)
		if fx.has_method("configure"):
			var bw: float = UNIT_W if host is Control else 56.0
			var bh: float = UNIT_H if host is Control else 100.0
			if sk != null and is_instance_valid(sk):
				bw = 56.0
				bh = 110.0 if sk.is_boss else 96.0
			fx.call("configure", bw, bh, scale_mul)
		# 脚底对齐骨骼原点附近
		fx.position = Vector2.ZERO
	# 回收已熄灭/死亡的
	for eid2 in _burn_vfx_by_eid.keys():
		if live.has(eid2):
			continue
		var oldfx: Node2D = _burn_vfx_by_eid[eid2] as Node2D
		_burn_vfx_by_eid.erase(eid2)
		_release_burn_vfx(oldfx)


func _update_player_status_rings() -> void:
	## 环的底边贴在 player_status_anchor_global() 上，骨骼小人换锚点时不用改这里。
	if state == null:
		return
	if _player_rings == null or not is_instance_valid(_player_rings):
		_player_rings = EnemyStatusRings.new()
		_player_rings.name = "PlayerStatusRings"
		_player_rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_player_rings.z_index = 6
		add_child(_player_rings)
	var entries: Array = state.player_status_ring_entries()
	_player_rings.set_entries(entries)
	var hide_rings := _cat_hidden_in_house
	if state.shop_house_active() and _shop_house != null and _shop_house.visible:
		var occ_r: String = state.shop_house_occlusion_at(_player_foot_global_x())
		hide_rings = occ_r != "outside"
	_player_rings.visible = (not entries.is_empty()) and (not hide_rings)
	if entries.is_empty():
		return
	var cols: int = mini(entries.size(), EnemyStatusRings.COLS)
	var rows: int = int(ceil(float(entries.size()) / float(EnemyStatusRings.COLS)))
	_player_rings.size = Vector2(
		float(cols) * (EnemyStatusRings.RING_SIZE + EnemyStatusRings.RING_GAP),
		float(rows) * (EnemyStatusRings.RING_SIZE + EnemyStatusRings.RING_GAP)
	)
	var anchor := player_status_anchor_global()
	_player_rings.global_position = anchor - Vector2(_player_rings.size.x * 0.5, _player_rings.size.y)


func _update_enemy_status_rings() -> void:
	## 每帧把敌方状态画成头顶小圆环。木桩同样走这条。
	if board_row == null or state == null:
		return
	var by_cell := {}
	for e in state.enemies:
		if e != null and e.is_alive():
			by_cell[e.cell] = e
	var dot_left: float = state.dot_tick_remaining()
	var ring_h := 42.0
	for i in mini(CombatConstants.BOARD_SIZE, board_row.get_child_count()):
		var slot: Control = board_row.get_child(i) as Control
		if slot == null:
			continue
		var rings: EnemyStatusRings = slot.get_node_or_null("StatusRings") as EnemyStatusRings
		if rings == null:
			rings = EnemyStatusRings.new()
			rings.name = "StatusRings"
			rings.mouse_filter = Control.MOUSE_FILTER_IGNORE
			rings.z_index = 4
			slot.add_child(rings)
		var rest_y: float = _unit_rest_position().y
		var ring_lift: float = 18.0  # 给小动物头顶留空
		rings.size = Vector2(float(CELL_W), ring_h)
		rings.position = Vector2(_enemy_glide_px(i), rest_y - ring_h - 2.0 - ring_lift)
		if by_cell.has(i):
			var entries: Array = (by_cell[i] as EnemyInstance).status_ring_entries(dot_left)
			rings.visible = not entries.is_empty()
			rings.set_entries(entries)
		else:
			rings.visible = false
			rings.set_entries([])


func _refresh_board() -> void:
	var by_cell := {}
	# 含 hp<=0 尸体（pace 开火推迟移除），便于致死先飚血再消失
	for e in state.enemies:
		if e == null:
			continue
		if state.free_walk:
			if state.is_entering(e):
				continue
			var fe: EnemyInstance = _front_enemy_at_cell(int(e.cell))
			if fe != null:
				by_cell[e.cell] = fe
			continue
		by_cell[e.cell] = e
	for i in CombatConstants.BOARD_SIZE:
		var slot: Control = board_row.get_child(i) as Control
		var unit: Panel = slot.get_node_or_null("UnitBody") as Panel
		if unit == null:
			continue
		# 非抖动中：强制贴地（防止旧 offset 抖动把单位留在空中）
		var shaking: bool = false
		if _cell_shake_tweens.has(i):
			var tw_live: Tween = _cell_shake_tweens[i] as Tween
			shaking = tw_live != null and is_instance_valid(tw_live) and tw_live.is_running()
		if not shaking:
			unit.position = _unit_rest_position_for_cell(i)
		var info: Label = unit.get_node("VBox/Info")
		var hp_bar: ProgressBar = unit.get_node("VBox/HpBar")
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(8)
		style.content_margin_left = 4
		style.content_margin_right = 4
		style.content_margin_top = 4
		style.content_margin_bottom = 4
		if i == CombatConstants.PLAYER_CELL and _skel_player != null:
			# v0.4.21：骨骼小人代替蓝方块；方块透明、文字/血条交给小人头顶
			unit.visible = true
			style.bg_color = Color(0, 0, 0, 0)
			style.set_border_width_all(0)
			info.text = ""
			hp_bar.visible = false
			_skel_player.set_hp(state.player_hp, state.player_max_hp)
		elif i == CombatConstants.PLAYER_CELL:
			unit.visible = true
			style.bg_color = Color(0.2, 0.48, 0.92, 0.98)
			style.border_color = Color(0.65, 0.88, 1.0)
			style.set_border_width_all(3)
			info.text = "玩家\n%d" % state.player_hp
			info.add_theme_color_override("font_color", Color(1, 1, 1))
			info.add_theme_font_size_override("font_size", 15)
			hp_bar.visible = true
			hp_bar.max_value = state.player_max_hp
			hp_bar.value = state.player_hp
			_style_hp_bar(hp_bar, Color(0.35, 0.85, 0.45))
		elif by_cell.has(i):
			var e: EnemyInstance = by_cell[i]
			unit.visible = true
			# 小动物代替红方块；可攻击时留一圈淡黄描边提示
			style.bg_color = Color(0, 0, 0, 0)
			if state.can_attack_player(e):
				style.border_color = Color(1.0, 0.88, 0.2, 0.85)
				style.set_border_width_all(3)
			else:
				style.set_border_width_all(0)
			info.text = ""
			hp_bar.visible = false
		else:
			# 空格：不画地块色块，只留线上位
			unit.visible = false
			hp_bar.visible = false
			info.text = ""
		unit.add_theme_stylebox_override("panel", style)
	_sync_skeleton_enemies(by_cell)
	_update_enemy_status_rings()
	_position_map_shop()


func _style_hp_bar(bar: ProgressBar, fill: Color) -> void:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.08, 0.1, 0.85)
	bg.set_corner_radius_all(3)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill
	fg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)


func _refresh_hud_only() -> void:
	## 刷新顶栏/棋盘/按钮等，不碰转盘角度（逐步装弹/射击动画用）。
	phase_label.text = "阶段：%s" % state.phase_name()
	phase_label.add_theme_color_override("font_color", COL_PHASE)
	hp_label.text = "HP %d / %d" % [state.player_hp, state.player_max_hp]
	var hp_ratio := float(state.player_hp) / float(maxi(state.player_max_hp, 1))
	hp_label.add_theme_color_override("font_color", COL_HP_LOW if hp_ratio <= 0.35 else COL_HP_OK)
	bag_label.text = "袋 %d" % state.bag.size()
	bag_label.add_theme_color_override("font_color", COL_BAG)
	discard_label.text = "弃 %d" % state.discard.size()
	discard_label.add_theme_color_override("font_color", COL_DISCARD)
	gold_label.text = "金币 %d" % state.gold
	gold_label.add_theme_color_override("font_color", COL_GOLD)
	turn_label.text = _status_line_text()
	turn_label.add_theme_color_override("font_color", COL_TURN)
	# 与 _refresh 一致：手装会话本身不锁 手装/开火
	var busy := _busy() or state.is_busy_firing()
	btn_manual_load.disabled = busy or is_magazine_interaction_locked() or not state.can_dump_to_hand()
	if btn_auto_load != null:
		btn_auto_load.disabled = busy or is_magazine_interaction_locked() or not state.can_auto_load_from_hand()
	btn_fire.disabled = _fire_blocked() or not state.can_fire()
	_refresh_sandbox_fire_buttons()
	_refresh_sandbox_preset_buttons()
	btn_next_wave.disabled = state.phase != CombatState.Phase.LOST
	_refresh_board()
	_refresh_bag_list()
	_refresh_hand_list()
	_refresh_muzzle_hud()


func _refresh_mag_contents() -> void:
	## 只更新六仓内容与高亮，绝不抢跑旋转角度。
	_paint_mag_chambers()


func _refresh_mag() -> void:
	var start_i: int = state.magazine.start_index
	# 逐步装/射/滚/Tween 期间禁止瞬间对齐，否则会跳过 60° 动画并造成标位错位
	# 空匣 start_index 常被清成 0：勿硬拉盘面，否则正上红圈会闪跳
	# v0.4.26：射击中（预转+连射+倾泻）逻辑跑在画面前面，绝不按逻辑锤位硬对齐，否则红圈会提前跳到下一仓。
	if (
		not _wheel_animating and not _loading and not _firing and not _rolling
		and not is_shooting()
		and state.magazine != null and not state.magazine.is_empty()
	):
		var want := float(start_i)
		if absf(fposmod(_wheel_visual_steps, float(CombatConstants.MAGAZINE_SIZE)) - want) > 0.01:
			_apply_disk_rotation(want)
	_paint_mag_chambers()


func _paint_mag_chambers() -> void:
	var flash_slot: int = _fire_flash_slot
	var flash_busy: bool = flash_slot >= 0 and (
		_fire_flash_tween != null
		and _fire_flash_tween.is_valid()
		and _fire_flash_tween.is_running()
	)
	for slot_i in CombatConstants.MAGAZINE_SIZE:
		var panel: Panel = _chamber_panels[slot_i]
		var info: Label = panel.get_node("Info")
		var ammo_id: int = displayed_ammo_at(slot_i)
		var style := StyleBoxFlat.new()
		style.set_corner_radius_all(999)
		style.set_border_width_all(2)
		var well: Panel = panel.get_node_or_null("Well") as Panel
		if ammo_id == Magazine.EMPTY:
			style.bg_color = Color(0.18, 0.18, 0.22)
			style.border_color = Color(0.4, 0.4, 0.45)
			info.text = ""
			info.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
			if well != null:
				var ws := StyleBoxFlat.new()
				ws.bg_color = Color(0.078, 0.078, 0.094)
				ws.set_corner_radius_all(999)
				well.add_theme_stylebox_override("panel", ws)
				well.visible = true
		else:
			if well != null:
				well.visible = false
			var def: Dictionary = DataRegistry.get_ammo(ammo_id)
			var short: String
			if ammo_id == CombatConstants.INVALID_AMMO_ID:
				short = "无效"
			elif def.is_empty():
				short = str(ammo_id)
			else:
				short = str(def.get("name", ammo_id)).replace("子弹", "").replace("弹药", "")
			var colors := _ammo_colors(ammo_id)
			style.bg_color = colors["bg"]
			style.border_color = Color(0.12, 0.12, 0.14)
			if ammo_id == CombatConstants.INVALID_AMMO_ID:
				style.border_color = Color(0.95, 0.4, 0.4)
			info.text = short
			info.add_theme_color_override("font_color", colors["fg"])
		# v0.4.27 稀有度特效（超级回合保留专属金辉，不叠）
		if ammo_id == Magazine.EMPTY or ammo_id == CombatConstants.INVALID_AMMO_ID:
			RarityFx.attach(panel, -1)
		else:
			RarityFx.attach(panel, ammo_id, _ammo_colors(ammo_id).get("bg", Color.WHITE), 999.0)
		# 红/装边框跟屏幕固定标走：用「最接近正上」的仓（round）。
		# 旧 floor 在顺时针转动时会把红边粘在已经离开正上的仓上，和固定红圈错位。
		var vs: float = fposmod(_wheel_visual_steps, float(CombatConstants.MAGAZINE_SIZE))
		var visual_start: int = int(round(vs)) % CombatConstants.MAGAZINE_SIZE
		var at_fire: bool = slot_i == posmod(visual_start + CombatConstants.FIRE_PORT_OFFSET_STEPS, CombatConstants.MAGAZINE_SIZE)
		var at_load: bool = slot_i == posmod(visual_start + CombatConstants.LOAD_PORT_OFFSET_STEPS, CombatConstants.MAGAZINE_SIZE)
		if _loading and at_load:
			style.border_color = Color(0.35, 0.95, 0.7)
			style.set_border_width_all(4)
		elif at_fire:
			style.border_color = FIRE_RING_COLOR
			style.set_border_width_all(4)
		# 无击发白色蒙版；黄闪只用 panel.modulate，转盘前已 clear
		panel.add_theme_stylebox_override("panel", style)
		# 黄闪进行中勿重置本发仓 modulate；其余仓照常（临时罪孽半透明）
		if flash_busy and flash_slot == slot_i:
			continue
		if ammo_id != Magazine.EMPTY and state.magazine.is_slot_temporary(slot_i):
			panel.modulate = Color(1, 1, 1, 0.48)
		else:
			panel.modulate = Color(1, 1, 1, 1)


func _should_play_dump_pour() -> bool:
	if DisplayServer.get_name() == "headless":
		return false
	return _bag_physics != null and is_instance_valid(_bag_physics) and is_inside_tree()


func _play_dump_pour() -> void:
	_dump_pouring = true
	if _bag_physics == null or not is_instance_valid(_bag_physics):
		if state != null:
			state.dump_to_hand()
		_dump_pouring = false
		_refresh()
		return
	await _prepare_dump_pour_pose()
	while state != null and state.hand.size() < CombatConstants.HAND_SIZE:
		if state.bag.is_empty():
			if not state.refill_bag_for_pour():
				break
			_sync_bag_physics_during_pour()
			await get_tree().create_timer(0.12).timeout
			_apply_hand_catcher()
		if state.bag.is_empty():
			break
		var previous := state.hand.size()
		await _play_dump_pour_batch_keep_world()
		if state.hand.size() <= previous:
			break
	# 再等一小会儿，让后一批和已在手区的球把碰撞结算完。
	var t1: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < 350 and is_instance_valid(_bag_physics):
		await get_tree().process_frame
	# 倒完后球留在同一物理世界里继续受重力和碰撞，不收走、不改排成手牌布局。
	await _untilt_after_pour()
	_dump_pouring = false
	_refresh()


func _apply_hand_catcher() -> void:
	if _bag_physics == null or not is_instance_valid(_bag_physics):
		return
	var slots: Control = hand_slots if hand_slots != null else get_node_or_null("%HandSlots")
	var hand_r: Rect2 = slots.get_global_rect() if slots != null else (
		hand_panel.get_global_rect() if hand_panel != null else Rect2()
	)
	if hand_r.size.x > 4.0:
		_bag_physics.set_hand_catcher_from_global(hand_r)


func _prepare_dump_pour_pose() -> void:
	if _bag_physics == null or not is_instance_valid(_bag_physics):
		return
	_clear_bag_area_chrome()
	_bag_physics.clip_contents = false
	_bag_physics.z_index = 40
	_apply_hand_catcher()
	var slots: Control = hand_slots if hand_slots != null else get_node_or_null("%HandSlots")
	var hand_r: Rect2 = slots.get_global_rect() if slots != null else (
		hand_panel.get_global_rect() if hand_panel != null else Rect2()
	)
	if hand_r.size.x > 4.0:
		var mouth_target: Vector2 = Vector2(hand_r.get_center().x, hand_r.position.y - 22.0)
		var sh: Vector2 = _bag_physics.aim_mouth_above_global(mouth_target)
		var tw := create_tween()
		tw.tween_property(_bag_physics, "sack_tilt", -PI, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(_bag_physics, "sack_shift", sh, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		await tw.finished
	else:
		var tw0 := create_tween()
		tw0.tween_property(_bag_physics, "sack_tilt", -PI, 0.55).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		await tw0.finished


func _untilt_after_pour() -> void:
	if not is_instance_valid(_bag_physics):
		return
	_bag_physics.mouth_open = false
	# 手区碰撞盒要一直开着：倒出的球继续落、撞、堆，不能关掉后掉出世界或被收成卡片。
	_bag_physics.clip_contents = false
	_bag_physics.sack_bob = 0.0
	var tw2 := create_tween()
	tw2.tween_property(_bag_physics, "sack_tilt", 0.0, 0.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw2.parallel().tween_property(_bag_physics, "sack_shift", Vector2.ZERO, 0.40).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await tw2.finished
	if is_instance_valid(_bag_physics):
		_bag_physics.z_index = 40
		_bag_physics.clip_contents = false
		_apply_hand_catcher()


func _sync_bag_physics_during_pour() -> void:
	## 中途洗牌补袋时只把新袋弹同步进仍倒扣的物理袋，已入手的 catch_body 不动。
	if _bag_physics == null or not is_instance_valid(_bag_physics) or state == null:
		return
	var ids: Array = []
	var temps: Array = []
	var envies: Array = []
	state._sync_temp_arrays()
	for i in state.bag.size():
		ids.append(int(state.bag[i]))
		temps.append(state.is_bag_index_temporary(i))
		envies.append(bool(state.bag_envy_copy[i]) if i < state.bag_envy_copy.size() else false)
	_bag_physics.sync_ammo_ids(ids, temps, envies)
	_bag_inv_fingerprint = _bag_inventory_fingerprint(state.ammo_inventory_by_id())


func _play_dump_pour_batch_keep_world() -> void:
	if state == null:
		return
	if not state.can_dump_to_hand() or state.bag.is_empty():
		return
	if _bag_physics == null or not is_instance_valid(_bag_physics):
		state.dump_to_hand()
		return
	var n: int = mini(CombatConstants.HAND_SIZE - state.hand.size(), state.bag.size())
	if n <= 0:
		return
	_apply_hand_catcher()
	_bag_physics.pour_cap = n
	_bag_physics.mark_pour_balls(n)
	_bag_physics.mouth_open = true
	_bag_physics.impulse_pour_balls()
	# 口朝下时上下快晃两下，让圆弹从袋口掉出。
	_bag_physics.sack_bob = 0.0
	var shake := create_tween()
	shake.tween_property(_bag_physics, "sack_bob", -16.0, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	shake.tween_property(_bag_physics, "sack_bob", 14.0, 0.07).set_trans(Tween.TRANS_SINE)
	shake.tween_property(_bag_physics, "sack_bob", -16.0, 0.07).set_trans(Tween.TRANS_SINE)
	shake.tween_property(_bag_physics, "sack_bob", 14.0, 0.07).set_trans(Tween.TRANS_SINE)
	shake.tween_property(_bag_physics, "sack_bob", 0.0, 0.06).set_trans(Tween.TRANS_SINE)
	var t0: int = Time.get_ticks_msec()
	var shook2 := false
	while Time.get_ticks_msec() - t0 < 4000 and is_instance_valid(_bag_physics):
		if _bag_physics.fallen_count() >= n:
			break
		if not shook2 and Time.get_ticks_msec() - t0 > 1200 and _bag_physics.fallen_count() < n:
			shook2 = true
			_bag_physics.impulse_pour_balls()
			var sh2 := create_tween()
			sh2.tween_property(_bag_physics, "sack_bob", -14.0, 0.06).set_trans(Tween.TRANS_SINE)
			sh2.tween_property(_bag_physics, "sack_bob", 12.0, 0.06).set_trans(Tween.TRANS_SINE)
			sh2.tween_property(_bag_physics, "sack_bob", 0.0, 0.06).set_trans(Tween.TRANS_SINE)
		await get_tree().process_frame
	if is_instance_valid(_bag_physics):
		_bag_physics.mouth_open = false
	if shake.is_running():
		await shake.finished
	# 再等已出袋的弹落进手区（已入手的 catch_body 不算在内）
	var tw: int = Time.get_ticks_msec()
	while Time.get_ticks_msec() - tw < 800 and is_instance_valid(_bag_physics):
		var need := false
		for b in _bag_physics._balls:
			if bool(b.get("exited", false)) and not bool(b.get("catch_body", false)) and not bool(b.get("landed", false)):
				need = true
				break
		if not need:
			break
		await get_tree().process_frame
	var fallen: Array = []
	if is_instance_valid(_bag_physics):
		fallen = _bag_physics.snapshot_exited_pour_balls()
	if fallen.is_empty():
		return
	var prev_n: int = state.hand.size()
	state.dump_to_hand_items(fallen)
	if is_instance_valid(_bag_physics):
		var uids: Array = []
		state._sync_hand_arrays()
		for i in range(prev_n, state.hand.size()):
			uids.append(int(state.hand_uid[i]) if i < state.hand_uid.size() else i)
		_bag_physics.promote_exited_to_catch_bodies(uids)


func _apply_fallen_hand_layout(fallen: Array) -> void:

	## 把倒出落地的球心写成手区坐标，后续刷新不再重排。
	if hand_slots == null or state == null:
		return
	state._sync_hand_arrays()
	var h_use := 0.0
	for rec in fallen:
		h_use = maxf(h_use, float(rec.get("h", 0.0)))
	if h_use < 8.0:
		h_use = HAND_BALL_SIZE
	# 让手区圆的视觉半径和落地时一致，避免换成控件时跳一下大小
	_hand_ball_px = maxf(8.0, h_use / 0.92 - 2.0)
	var psz: Vector2 = _hand_bullet_wh(_hand_ball_px)
	var inv := hand_slots.get_global_transform().affine_inverse()
	var first: int = maxi(0, state.hand.size() - fallen.size())
	var n: int = mini(fallen.size(), state.hand.size())
	var taken: Array = []
	var requires_reflow := false
	for i in first:
		var prior_uid: int = int(state.hand_uid[i])
		if _hand_pos_by_uid.has(prior_uid):
			taken.append(_hand_pos_by_uid[prior_uid])
	for i in n:
		var rec: Dictionary = fallen[i]
		var world: Vector2 = rec.get("world_pos", Vector2.ZERO)
		var local: Vector2 = inv * world
		var uid: int = int(state.hand_uid[first + i]) if first + i < state.hand_uid.size() else first + i
		var landed_pos: Vector2 = local - psz * 0.5
		# 物理世界里两批已经互撞并保持落点。若落点出界或与第一堆重叠，只拨开新来的，不搬第一堆。
		if first > 0 and (_hand_spot_overlaps(landed_pos, taken, _hand_ball_px) or not Rect2(Vector2.ZERO, hand_slots.size).encloses(Rect2(landed_pos, psz))):
			landed_pos = _find_free_hand_spot(hand_slots.size, _hand_ball_px, taken, uid)
		if first > 0 and _hand_spot_overlaps(landed_pos, taken, _hand_ball_px):
			requires_reflow = true
		_hand_pos_by_uid[uid] = landed_pos
		taken.append(landed_pos)
	_hand_scatter_dirty = requires_reflow
	_hand_from_pour = not requires_reflow


func _pour_layer() -> Control:
	var layer: Control = get_node_or_null("PourLayer") as Control
	if layer == null:
		layer = Control.new()
		layer.name = "PourLayer"
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(layer)
		layer.z_index = 80
	return layer


func _spawn_pour_flyer(rec: Dictionary) -> void:
	var layer := _pour_layer()
	var start: Vector2 = rec.get("world_pos", _bag_physics.sack_mouth_global() if _bag_physics else global_position)
	var dest: Vector2 = _pour_hand_target(layer.get_child_count())
	var flyer := Control.new()
	flyer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flyer.set_meta("rec", rec)
	flyer.size = Vector2(48, 48)
	layer.add_child(flyer)
	flyer.global_position = start - flyer.size * 0.5
	flyer.draw.connect(func():
		if not is_instance_valid(flyer):
			return
		var r: Dictionary = flyer.get_meta("rec")
		var h: float = float(r.get("h", 48.0))
		var aid: int = int(r.get("id", 1))
		var st: Dictionary = _ammo_colors(aid)
		var mid: Vector2 = flyer.size * 0.5
		# 飞向手里时外形与字都正向，落地后和手里一致。
		BagPhysicsBox.stamp_bag_bullet(flyer, mid, h, 0.0, st.get("bg", Color(0.7, 0.7, 0.7)))
		var font := get_theme_default_font()
		var glyph: String = _ammo_bag_glyph(aid)
		if font != null and glyph != "":
			var fsize: int = BagPhysicsBox.label_font_size_for_height(h)
			var ts := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize)
			var off := Vector2(-ts.x * 0.5, -ts.y * 0.5 + font.get_ascent(fsize))
			var fg: Color = st.get("fg", Color(0, 0, 0))
			flyer.draw_string(font, mid + off, glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, fg)
	)
	var tw := create_tween()
	var midp: Vector2 = (start + dest) * 0.5 + Vector2(randf_range(-40, 40), randf_range(20, 70))
	tw.tween_method(func(t: float):
		if not is_instance_valid(flyer):
			return
		var u := 1.0 - t
		# 二次贝塞尔
		var pos: Vector2 = start * u * u + midp * 2.0 * u * t + dest * t * t
		flyer.global_position = pos - flyer.size * 0.5
		flyer.queue_redraw()
	, 0.0, 1.0, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		if is_instance_valid(flyer):
			flyer.visible = false
	)


func _pour_hand_target(i: int) -> Vector2:
	var slots: Control = hand_slots if hand_slots != null else get_node_or_null("%HandSlots")
	if slots == null:
		return global_position + Vector2(size.x * 0.75, size.y * 0.7)
	var r: Rect2 = slots.get_global_rect()
	var n: float = float(maxi(CombatConstants.HAND_SIZE - 1, 1))
	var x: float = r.position.x + r.size.x * (0.12 + 0.76 * (float(i % CombatConstants.HAND_SIZE) / n))
	var y: float = r.position.y + r.size.y * 0.5
	return Vector2(x, y)


func _clear_pour_flyers() -> void:
	var layer := get_node_or_null("PourLayer")
	if layer != null:
		for c in layer.get_children():
			c.queue_free()


func _paint_sandbox_fire_button(btn: Button) -> void:
	if btn == null:
		return
	_style_square_action_button(btn)
	var fire_normal := StyleBoxFlat.new()
	fire_normal.bg_color = Color(0.42, 0.14, 0.12, 0.98)
	fire_normal.set_border_width_all(2)
	fire_normal.border_color = Color(1.0, 0.55, 0.45, 0.95)
	fire_normal.set_corner_radius_all(10)
	fire_normal.content_margin_left = 6
	fire_normal.content_margin_right = 6
	fire_normal.content_margin_top = 6
	fire_normal.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", fire_normal)
	var fh := fire_normal.duplicate() as StyleBoxFlat
	fh.bg_color = Color(0.55, 0.2, 0.16, 1.0)
	btn.add_theme_stylebox_override("hover", fh)
	btn.add_theme_stylebox_override("focus", fh)
	var fp := fire_normal.duplicate() as StyleBoxFlat
	fp.bg_color = Color(0.3, 0.1, 0.08, 1.0)
	btn.add_theme_stylebox_override("pressed", fp)
	var fd := fire_normal.duplicate() as StyleBoxFlat
	fd.bg_color = Color(0.2, 0.1, 0.1, 0.9)
	fd.border_color = Color(0.5, 0.3, 0.28, 0.65)
	btn.add_theme_stylebox_override("disabled", fd)


func _ensure_sandbox_fire_split() -> void:
	if btn_fire == null:
		return
	var parent: Node = btn_fire.get_parent()
	if parent == null:
		return
	if _sb_fire_split == null or not is_instance_valid(_sb_fire_split):
		_sb_fire_split = VBoxContainer.new()
		_sb_fire_split.name = "SandboxFireSplit"
		_sb_fire_split.add_theme_constant_override("separation", 6)
		_sb_fire_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sb_fire_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
		parent.add_child(_sb_fire_split)
		parent.move_child(_sb_fire_split, btn_fire.get_index())
		_sb_btn_manual_fire = Button.new()
		_sb_btn_manual_fire.name = "BtnSandboxManualFire"
		_sb_btn_manual_fire.text = "手动开火"
		_sb_btn_manual_fire.focus_mode = Control.FOCUS_NONE
		_sb_btn_manual_fire.clip_text = false
		_sb_btn_manual_fire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sb_btn_manual_fire.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_sb_btn_manual_fire.custom_minimum_size = Vector2(0, 72)
		_sb_btn_manual_fire.add_theme_font_size_override("font_size", 32)
		_paint_sandbox_fire_button(_sb_btn_manual_fire)
		_sb_btn_manual_fire.pressed.connect(_on_sandbox_manual_fire)
		_sb_fire_split.add_child(_sb_btn_manual_fire)
		_sb_btn_auto_fire = Button.new()
		_sb_btn_auto_fire.name = "BtnSandboxAutoFire"
		_sb_btn_auto_fire.text = "自动开火"
		_sb_btn_auto_fire.focus_mode = Control.FOCUS_NONE
		_sb_btn_auto_fire.clip_text = false
		_sb_btn_auto_fire.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sb_btn_auto_fire.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_sb_btn_auto_fire.custom_minimum_size = Vector2(0, 72)
		_sb_btn_auto_fire.add_theme_font_size_override("font_size", 32)
		_paint_sandbox_fire_button(_sb_btn_auto_fire)
		_sb_btn_auto_fire.pressed.connect(_on_sandbox_auto_fire)
		_sb_fire_split.add_child(_sb_btn_auto_fire)
	_refresh_sandbox_fire_buttons()


func _refresh_sandbox_fire_buttons() -> void:
	var sb: bool = state != null and state.sandbox_mode
	if btn_fire != null:
		btn_fire.visible = not sb
	if _sb_fire_split == null or not is_instance_valid(_sb_fire_split):
		if sb:
			_ensure_sandbox_fire_split()
		return
	_sb_fire_split.visible = sb
	if not sb:
		return
	if btn_fire != null:
		_sb_fire_split.custom_minimum_size = btn_fire.custom_minimum_size
	var blocked: bool = _fire_blocked() or _volley_ui_running
	if state != null and state.is_volley_pending():
		blocked = true
	var can: bool = state != null and state.can_fire()
	if state != null and state.player_fire_gate_remaining > 0.0 and not state.is_sandbox_sequence_active():
		can = false
	if _sb_btn_manual_fire != null:
		_sb_btn_manual_fire.disabled = blocked or not can
	if _sb_btn_auto_fire != null:
		_sb_btn_auto_fire.disabled = blocked or not can


func _on_sandbox_manual_fire() -> void:
	if _fire_blocked() or _volley_ui_running:
		return
	if state == null or state.is_volley_pending():
		return
	if not state.can_fire() and not state.is_sandbox_sequence_active():
		return
	if state.player_fire_gate_remaining > 0.0 and not state.is_sandbox_sequence_active():
		return
	state.commit_unused_hand_for_fire()
	_volley_ui_running = true
	_run_manual_shot_press()


func _on_sandbox_auto_fire() -> void:
	if _fire_blocked() or _volley_ui_running:
		return
	if state == null:
		return
	if state.is_volley_pending():
		return
	if state.is_sandbox_sequence_active():
		if not state.begin_auto_continue_from_manual():
			return
		_volley_ui_running = true
		_run_auto_continue_from_manual()
		return
	_on_fire()


func _run_auto_continue_from_manual() -> void:
	## 手动连射中途切自动：不预转、不重置计划，从剩余仓接着打。
	_display_hold.clear()
	_snap_disk_to_logic()
	_refresh()
	await _run_volley_autofire(true)
	_display_hold.clear()
	_volley_ui_running = false
	_snap_disk_to_logic()
	_refresh()


func _run_manual_shot_press() -> void:
	while state != null and (state.volley_waits_for_actual_damage() or state._volley_reset_after_impacts) and state.pending_impact_count() > 0:
		await get_tree().process_frame
	if state == null:
		return
	## 一次只打一发或空仓走一拍；新弹夹才预转，已开始的弹夹不重置枪口。
	_display_hold.clear()
	_snap_disk_to_logic()
	_refresh()
	var new_seq: bool = state == null or not state.is_volley_session()
	var spin_steps := 0
	if (
		new_seq
		and state != null
		and state.magazine != null
		and state.magazine.loaded_count() > 1
		and state.can_fire()
	):
		spin_steps = state.spin_cylinder_for_volley()
	var merge_run: int = 0
	if state != null and state.can_fire():
		merge_run = state.peek_pebble_merge_run()
	if merge_run >= 2:
		if spin_steps > 0:
			await _play_roll_spin_visual(spin_steps)
		await _play_pebble_merge_sequence(merge_run)
		await _present_manual_resolved(_resolve_manual_fire_logic())
	else:
		var pack: Dictionary = _resolve_manual_fire_logic()
		for rec in pack.get("shots", []):
			if is_chamber_shot(rec):
				_display_hold[int(rec["slot"])] = int(rec.get("ammo_id", -1))
		_refresh_mag_contents()
		if spin_steps > 0:
			await _play_roll_spin_visual(spin_steps)
		await _present_manual_resolved(pack)
	_display_hold.clear()
	_volley_ui_running = false
	_snap_disk_to_logic()
	_refresh()


func _resolve_manual_fire_logic() -> Dictionary:
	if state == null:
		_refresh()
		return {}
	if not state.can_fire() and not state.is_sandbox_sequence_active() and not state.is_volley_session():
		_refresh()
		return {}
	if state.player_fire_gate_remaining > 0.0 and not state.is_sandbox_sequence_active() and not state.is_volley_session():
		return {}
	_snap_fire_disk()
	_pending_hit_vfx.clear()
	_defer_hit_vfx = true
	_ghost_gather_from = _capture_bag_ghost_globals()
	var hp_before: Dictionary = _snapshot_enemy_hp()
	var rec: Dictionary = state.fire_manual_tap()
	_hold_hp_changes(hp_before)
	_defer_hit_vfx = false
	var hit_events: Array = _pending_hit_vfx.duplicate()
	_pending_hit_vfx.clear()
	var shots: Array = rec.get("shots", [])
	var start_before: int = int(rec.get("start_before", 0))
	if not shots.is_empty():
		start_before = int(shots[0].get("start_before", start_before))
	return {
		"shots": shots,
		"events": hit_events,
		"visual_before": _wheel_visual_steps,
		"start_before": start_before,
		"blank": bool(rec.get("blank", false)),
		"finished": bool(rec.get("finished", false)),
		"ok": bool(rec.get("ok", false)),
	}


func _present_manual_resolved(pack: Dictionary) -> void:
	if pack.is_empty():
		return
	if bool(pack.get("blank", false)):
		await _present_blank_visual(int(pack.get("start_before", 0)))
		_refresh_hud_only()
		return
	await _present_resolved_fire_async(pack)


func _present_blank_visual(start_before: int) -> void:
	## 逻辑已走过空仓一拍；只播「对准该空仓、停留、转一格」，不再次 take。
	if state == null or state.magazine == null:
		return
	var n := CombatConstants.MAGAZINE_SIZE
	var slot: int = posmod(start_before + CombatConstants.FIRE_PORT_OFFSET_STEPS, n)
	_set_disk_mod(float(posmod(start_before, n)))
	if ring_slot_from_disk() != slot:
		_set_disk_mod(float(posmod(slot - CombatConstants.FIRE_PORT_OFFSET_STEPS, n)))
	blank_audit.append({"ring": ring_slot_from_disk(), "slot": slot, "ms": Time.get_ticks_msec(), "manual": true})
	if blank_audit.size() > 200:
		blank_audit.pop_front()
	await _pwait(_paced(VOLLEY_FIRE_HOLD_SEC, _volley_stepping))
	var rot_sec: float = CombatState.volley_rotate_sec()
	_last_fire_rot_sec = rot_sec
	_wheel_animating = true
	await _animate_disk_to(_wheel_visual_steps + 1.0, _paced(rot_sec, _volley_stepping))
	_refresh_mag_contents()


func _sandbox_preset_action_blocked() -> bool:
	return _busy() or is_magazine_interaction_locked() or (state != null and state.sandbox_bag_preset_busy())


func _ensure_sandbox_bag_preset_btns(parent: Control) -> void:
	## 放进控制台滚动区顶部，避免再垫高面板挡住弹药袋。
	var box := parent.get_node_or_null("SandboxBagPresetBox") as VBoxContainer
	if box == null:
		box = VBoxContainer.new()
		box.name = "SandboxBagPresetBox"
		box.add_theme_constant_override("separation", SB_GAP)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		parent.add_child(box)
		parent.move_child(box, 0)
		_sb_btn_save_preset = Button.new()
		_sb_btn_save_preset.name = "SandboxSaveBagPreset"
		_sb_btn_save_preset.text = "保存当前袋中配置"
		_sb_btn_save_preset.focus_mode = Control.FOCUS_NONE
		_sb_btn_save_preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sb_btn_save_preset.custom_minimum_size = Vector2(0, SB_AMMO_BTN_H)
		_sb_btn_save_preset.add_theme_font_size_override("font_size", SB_AMMO_BTN_FONT)
		_sb_bind_scroll_drag(_sb_btn_save_preset, Callable(self, "_on_sandbox_save_bag_preset"))
		box.add_child(_sb_btn_save_preset)
		_sb_btn_restore_preset = Button.new()
		_sb_btn_restore_preset.name = "SandboxRestoreBagPreset"
		_sb_btn_restore_preset.text = "一键还原袋中配置"
		_sb_btn_restore_preset.focus_mode = Control.FOCUS_NONE
		_sb_btn_restore_preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sb_btn_restore_preset.custom_minimum_size = Vector2(0, SB_AMMO_BTN_H)
		_sb_btn_restore_preset.add_theme_font_size_override("font_size", SB_AMMO_BTN_FONT)
		_sb_bind_scroll_drag(_sb_btn_restore_preset, Callable(self, "_on_sandbox_restore_bag_preset"))
		box.add_child(_sb_btn_restore_preset)
		_sb_preset_status = Label.new()
		_sb_preset_status.name = "SandboxBagPresetStatus"
		_sb_preset_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_sb_preset_status.add_theme_font_size_override("font_size", SB_FONT_SMALL)
		_sb_preset_status.add_theme_color_override("font_color", Color(0.85, 0.88, 0.95))
		_sb_preset_status.mouse_filter = Control.MOUSE_FILTER_STOP
		_sb_bind_scroll_drag(_sb_preset_status)
		box.add_child(_sb_preset_status)
		_sb_btn_walk_preview = Button.new()
		_sb_btn_walk_preview.name = "SandboxWalkPreview"
		_sb_btn_walk_preview.focus_mode = Control.FOCUS_NONE
		_sb_btn_walk_preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_sb_btn_walk_preview.custom_minimum_size = Vector2(0, SB_AMMO_BTN_H)
		_sb_btn_walk_preview.add_theme_font_size_override("font_size", SB_AMMO_BTN_FONT)
		_sb_bind_scroll_drag(_sb_btn_walk_preview, Callable(self, "_on_sandbox_walk_preview"))
		box.add_child(_sb_btn_walk_preview)
		_sb_bind_scroll_drag(box)
	else:
		if _sb_btn_save_preset == null:
			_sb_btn_save_preset = box.get_node_or_null("SandboxSaveBagPreset") as Button
		if _sb_btn_restore_preset == null:
			_sb_btn_restore_preset = box.get_node_or_null("SandboxRestoreBagPreset") as Button
		if _sb_preset_status == null:
			_sb_preset_status = box.get_node_or_null("SandboxBagPresetStatus") as Label
		if _sb_btn_walk_preview == null:
			_sb_btn_walk_preview = box.get_node_or_null("SandboxWalkPreview") as Button
	_refresh_sandbox_preset_buttons()
	_refresh_sandbox_walk_preview_button()


func _refresh_sandbox_preset_buttons() -> void:
	if _sb_btn_save_preset == null and _sb_btn_restore_preset == null:
		return
	var blocked: bool = _sandbox_preset_action_blocked()
	if _sb_btn_save_preset != null:
		_sb_btn_save_preset.disabled = blocked or state == null or not state.sandbox_mode
	if _sb_btn_restore_preset != null:
		var no_preset: bool = state == null or not state.has_sandbox_bag_preset()
		_sb_btn_restore_preset.disabled = blocked or no_preset or not state.sandbox_mode
		if no_preset and not blocked and _sb_preset_status != null and (_sb_preset_status.text == "" or _sb_preset_status.text.begins_with("还没有")):
			_sb_preset_status.text = "还没有保存过袋中配置"
	if _sb_preset_status != null and state != null and state.has_sandbox_bag_preset() and _sb_preset_status.text.begins_with("还没有"):
		_sb_preset_status.text = ""


func _on_sandbox_clear_bag() -> void:
	if state == null or state.bag.is_empty():
		return
	state.dev_clear_bag()
	_refresh()


func _on_sandbox_save_bag_preset() -> void:
	if state == null or _sandbox_preset_action_blocked():
		return
	var r: Dictionary = state.save_sandbox_bag_preset()
	if _sb_preset_status != null:
		if bool(r.get("ok", false)):
			if bool(r.get("empty", false)):
				_sb_preset_status.text = "已保存当前袋中配置（空袋）"
			else:
				_sb_preset_status.text = "已保存当前袋中配置（%d 发）" % int(r.get("count", 0))
		elif str(r.get("reason", "")) == "busy":
			_sb_preset_status.text = "倒出或射击进行中，无法保存"
		else:
			_sb_preset_status.text = "保存袋中配置失败"
	_refresh()


func _on_sandbox_restore_bag_preset() -> void:
	if state == null or _sandbox_preset_action_blocked():
		return
	if not state.has_sandbox_bag_preset():
		if _sb_preset_status != null:
			_sb_preset_status.text = "还没有保存过袋中配置"
		_refresh_sandbox_preset_buttons()
		return
	var r: Dictionary = state.restore_sandbox_bag_preset()
	if _sb_preset_status != null:
		if bool(r.get("ok", false)):
			if bool(r.get("empty", false)):
				_sb_preset_status.text = "已还原袋中配置（空袋）"
			else:
				_sb_preset_status.text = "已还原袋中配置（%d 发）" % int(r.get("count", 0))
		elif str(r.get("reason", "")) == "no_preset":
			_sb_preset_status.text = "还没有保存过袋中配置"
		elif str(r.get("reason", "")) == "busy":
			_sb_preset_status.text = "倒出或射击进行中，无法还原"
		else:
			_sb_preset_status.text = "还原袋中配置失败"
	_refresh()

func _refresh_sandbox_walk_preview_button() -> void:
	if _sb_btn_walk_preview == null:
		return
	var walking: bool = _skel_player != null and is_instance_valid(_skel_player) and _skel_player.is_walking()
	_sb_btn_walk_preview.text = "停止走路预览" if walking else "预览走路动画"
	_sb_btn_walk_preview.disabled = _skel_player == null


func _on_sandbox_walk_preview() -> void:
	## 只在原地切换走路/待机，不移动玩家、不加玩法位移。收起控制台即可看见小猫。
	if _skel_player == null or not is_instance_valid(_skel_player):
		return
	_skel_player.set_walking(not _skel_player.is_walking())
	_refresh_sandbox_walk_preview_button()


class PlayerPauseHook extends Node:
	## 战斗根节点冻结时仍接收 Esc / 返回键。
	var ui: Control = null

	func _unhandled_input(event: InputEvent) -> void:
		if ui != null and is_instance_valid(ui) and ui.has_method("_on_player_pause_unhandled"):
			ui._on_player_pause_unhandled(event)
