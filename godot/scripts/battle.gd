extends "res://scripts/spike.gd"
@warning_ignore_start("integer_division", "shadowed_variable", "shadowed_variable_base_class", "shadowed_global_identifier", "incompatible_ternary")   # 刻意的寫法，不必提醒（真正的錯誤才看得到）
## 戰場（階段 2 第一版）：把網頁版 battle-sim.js 的玩法搬到 Godot——飛行員／自由模式。
## 繼承 spike.gd 只為了沿用艦體材質轉換（POM）、環境、鐵墓、爆炸與斷裂的呼叫；_ready／_input／_process 全部改寫。
## 世界單位＝公尺，座標與網頁版相同：鐵墓在 (0, 1500, -15500)，聯軍集中在鐵墓朝 +Z 的一側。
## 艦艇資料表 DEF、AI（戰機／主力艦）、武器（機炮、光束砲、飛彈、光束泡）、護盾、傷害、增援、預警機資料鏈皆依網頁版移植。
const Lighting = preload("res://scripts/lighting.gd")

const BUILD := 107   # 畫面上顯示的版號（HUD 右上、標題選單）；每一批更新 +1，回報問題時請附上
const TOMB_POS := Vector3(0, 1500, -15500)
const TOMB_SCALE_W := 34.0
const TOMB_AURA := 4200.0
const ARENA_R := 15000.0
func aura() -> float:   # 鐵墓禁區半徑（會戰模式為 0）
	return TOMB_AURA if tomb_on else 0.0
const SIDE_AZ := 1.0
# 鐵墓命中球（模型座標，乘 TOMB_SCALE_W 為世界尺寸）：[x, y, z, 半徑]
const TOMB_PARTS := [[0, 86, 0, 22], [0, 40, 0, 22], [-34, 86, 0, 14], [34, 86, 0, 14], [-46, 86, 0, 12], [46, 86, 0, 12], [-105, 86, 0, 14], [105, 86, 0, 14], [-47, 10, 0, 10], [47, 10, 0, 10], [0, 14, 0, 30], [0, -45, 0, 24], [0, -100, 0, 12]]

# side 0＝聯軍、1＝反物質軍團。col 為光束／彈道顏色。
const DEF := {
	"fgt":   {"side": 0, "name": "Interceptor", "hp": 150.0, "spd": 105.0, "rad": 8.0, "turn": 1.7, "boom": 0.8, "cls": "fgt"},
	"ifgt":  {"side": 0, "name": "IPC Fighter", "hp": 150.0, "spd": 105.0, "rad": 8.0, "turn": 1.7, "boom": 0.8, "cls": "fgt"},
	"frig":  {"side": 0, "name": "Frigate", "hp": 3000.0, "shield": 500.0, "spd": 28.0, "turn": 0.20, "rad": 40.0, "range": 1500.0, "boom": 4.0, "cls": "ship",
		"flak": {"cd": 0.5, "dmg": 40.0, "w": 1.2, "len": 30.0, "bs": 900.0, "col": Color(0.3, 0.7, 1.0)}, "beam": {"cd": 4.0, "n": 1, "dmg": 260.0, "w": 5.0, "col": Color(0.35, 0.7, 1.0)}},
	"cruis": {"side": 0, "name": "Cruiser", "hp": 24000.0, "shield": 4500.0, "spd": 24.0, "turn": 0.12, "rad": 190.0, "range": 2300.0, "boom": 10.0, "cls": "ship",
		"flak": {"cd": 0.35, "dmg": 90.0, "w": 2.0, "len": 50.0, "bs": 900.0, "col": Color(0.3, 0.7, 1.0)}, "beam": {"cd": 3.0, "n": 2, "dmg": 900.0, "w": 14.0, "col": Color(0.3, 0.65, 1.0)}, "msl": {"cd": 4.5, "n": 4, "dmg": 700.0}},
	"cap":   {"side": 0, "name": "Dreadnought", "hp": 42000.0, "shield": 8000.0, "spd": 21.0, "turn": 0.09, "rad": 340.0, "range": 2600.0, "boom": 12.0, "cls": "cap",
		"flak": {"cd": 0.4, "dmg": 90.0, "w": 2.2, "len": 60.0, "bs": 900.0, "col": Color(0.35, 0.75, 1.0)}, "beam": {"cd": 3.0, "n": 2, "dmg": 1500.0, "w": 16.0, "col": Color(0.25, 0.6, 1.0)}},
	"hss":   {"side": 0, "name": "HSS", "hp": 160000.0, "shield": 30000.0, "spd": 20.0, "turn": 0.06, "rad": 700.0, "range": 3200.0, "boom": 20.0, "cls": "cap",
		"flak": {"cd": 0.3, "dmg": 140.0, "w": 3.0, "len": 80.0, "bs": 900.0, "col": Color(1.0, 0.9, 0.5)}, "beam": {"cd": 2.6, "n": 3, "dmg": 3000.0, "w": 28.0, "col": Color(1.0, 0.85, 0.45)}},
	"ipc":   {"side": 0, "name": "IPC Cruiser", "hp": 26000.0, "shield": 4500.0, "spd": 25.0, "turn": 0.12, "rad": 210.0, "range": 2400.0, "boom": 10.0, "cls": "ship",
		"flak": {"cd": 0.33, "dmg": 100.0, "w": 2.0, "len": 50.0, "bs": 900.0, "col": Color(1.0, 0.25, 0.22)}, "beam": {"cd": 2.8, "n": 2, "dmg": 1000.0, "w": 16.0, "col": Color(1.0, 0.1, 0.16)}, "msl": {"cd": 4.0, "n": 4, "dmg": 800.0}},
	"xzd":   {"side": 0, "name": "Xianzhou Dreadnought", "hp": 420000.0, "shield": 80000.0, "spd": 18.0, "turn": 0.04, "rad": 1000.0, "range": 3800.0, "boom": 26.0, "cls": "cap",
		"flak": {"cd": 0.1, "dmg": 110.0, "w": 2.6, "len": 70.0, "bs": 900.0, "col": Color(0.3, 0.7, 1.0)}, "beam": {"cd": 2.2, "n": 6, "dmg": 2600.0, "w": 24.0, "col": Color(0.2, 0.55, 1.0)}, "msl": {"cd": 3.6, "n": 8, "dmg": 900.0}},
	"moon":  {"side": 0, "name": "Screwllum Star", "hp": 780000.0, "shield": 150000.0, "spd": 4.0, "turn": 0.012, "rad": 3500.0, "range": 9500.0, "cd": 2.0, "boom": 40.0, "cls": "cap", "bubble": true, "flak_r": 5600.0,
		"flak": {"cd": 0.14, "dmg": 100.0, "w": 3.0, "len": 90.0, "bs": 1100.0, "col": Color(0.35, 0.75, 1.0)}, "beam": {"cd": 2.4, "n": 6, "dmg": 1600.0, "w": 30.0, "col": Color(0.25, 0.6, 1.0)}},
	"awacs": {"side": 0, "name": "IPC SID", "hp": 24000.0, "shield": 4500.0, "spd": 30.0, "turn": 0.14, "rad": 210.0, "boom": 6.0, "cls": "ship", "noGun": true},
	"bug":   {"side": 1, "name": "Swarm", "hp": 100.0, "spd": 110.0, "rad": 9.0, "turn": 1.5, "boom": 0.5, "cls": "fgt"},
	"king":  {"side": 1, "name": "Starcrusher Swarm King: Skaracabaz", "hp": 300000.0, "shield": 60000.0, "spd": 34.0, "turn": 0.075, "rad": 215.0, "range": 3400.0, "boom": 14.0, "cls": "cap"},
	"orb":   {"side": 1, "name": "Crystal Core", "hp": 4500.0, "spd": 230.0, "rad": 46.0, "turn": 0.4, "range": 0.0, "boom": 3.5, "cls": "cap", "noGun": true},
	"fly":   {"side": 1, "name": "Legion Fighter", "hp": 90.0, "spd": 112.0, "rad": 7.0, "turn": 1.5, "boom": 0.8, "cls": "fgt"},
	"whale": {"side": 1, "name": "Legion Carrier", "hp": 30000.0, "shield": 6000.0, "spd": 20.0, "turn": 0.08, "rad": 170.0, "range": 1700.0, "boom": 9.0, "cls": "cap",
		"flak": {"cd": 0.6, "dmg": 45.0, "w": 1.8, "len": 50.0, "bs": 800.0, "col": Color(0.62, 0.22, 1.0)}, "beam": {"cd": 3.2, "n": 1, "dmg": 500.0, "w": 14.0, "col": Color(0.65, 0.2, 1.0)},
		"msl": {"cd": 13.5, "n": 2, "dmg": 422.0, "k": 1.25}}   # Build 89：反艦飛彈，只打聯軍大艦；傷害從光束撥過來（原 700／3.2 秒），總火力不變,
}
# 網頁版 kind → [Godot 模型, 目標長度(公尺), 斷裂檔前綴（空字串＝沒有斷片）, 實例容量]
const KMODEL := {
	"frig": ["frigate", 85.5, "frigate", 320], "cruis": ["cruiser", 231.0, "cruiser", 160], "cap": ["ipc_sid", 1040.0, "ipc_sid", 24],
	"hss": ["hss", 2040.0, "hss", 3], "xzd": ["xzd", 2720.0, "", 3], "ipc": ["ipc", 264.0, "ipc", 160], "moon": ["moon", 7000.0, "", 1],
	"king": ["king", 340.0, "king", 2], "whale": ["whale", 378.0, "whale", 90], "fgt": ["fighter", 14.0, "", 480], "ifgt": ["ipc_fighter", 14.0, "", 480], "fly": ["butterfly", 12.0, "", 700], "awacs": ["ipc_sid", 264.0, "ipc_sid", 8],
}
const SHIP_KINDS := ["frig", "cruis", "ipc", "cap", "xzd", "hss", "moon", "awacs"]

class BShip:
	var kind := ""
	var d: Dictionary
	var side := 0
	var hp := 1.0
	var hp_max := 1.0
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var h := 0.0
	var p := 0.0
	var roll := 0.0
	var q := Quaternion.IDENTITY   # 玩家用四元數姿態
	var k := 1.0
	var rad := 1.0
	var cd := 0.0
	var home := Vector3.ZERO
	var tgt: BShip = null
	var aw_tgt: BShip = null
	var mode := 0
	var mt := 0.0
	var id := 0
	var order := {}
	var sh := 0.0
	var sh_max := 0.0
	var sh_t := -99.0
	var sh_down := 0.0
	var dead := false
	var doomed := false
	var doom_t := 0.0
	var doom_l := 1.0
	var skin_w: Array = []   # Build 94：超硬大船的淺坑
	var skin_t := 0.0
	var burns: Array = []    # Build 94：光束熔痕
	var wounds: Array = []   # Build 79：彈孔（hull_damage.gd）
	var wslot := 0
	var st: Dictionary = {}   # Build 89：結構破壞（hull_struct.gd）
	var wacc := 0.0
	var hidden := false   # 玩家在艦內時不畫這艘艦
	var is_player := false
	var is_orig := false
	var is_tomb := false
	var bug := false          # Build 100：蟲群裡某一隻的替身（swarm.gd 的 ref_of）
	var spd := 0.0
	var thr := 0.6
	var bcd := -1.0
	var bmcd := -1.0
	var mcd := -1.0
	var rally := 0.0
	var bpos := Vector3.ZERO
	var threat := 0.0
	var load_n := 0
	var cs := ""
	var hit_called := false
	var pursued := -99.0
	var fx_t := 0.0
	var set_home := false
	var shield_fx_t := -9.0
	var acc := 0.0
	var slot := -1            # 這一幀在原生核心裡的序號（Build 72）
	var ki := -2              # 艦種編號（-1＝不走虛擬幾何）
	var bas := Basis()          # 這一幀的姿態（_render_ships 算好，光點與導引光束沿用）
	var fl: Array = []        # 防空砲塔（flak.gd）
	var fl_c: Array = []
	var fl_t := 0.0
	var t_ai := -1.0          # Build 94：pos 是哪一刻的位置（遠處小艦幾幀才思考一次，中間由原生核心推算）；−1＝就是現在
	var fly_prev := 1e9       # 上一次與鏡頭的距離（掠過音效偵測）

class BShot:
	var pos := Vector3.ZERO
	var vel := Vector3.ZERO
	var fwd := Vector3.FORWARD
	var life := 2.0
	var dmg := 1.0
	var side := 0
	var w := 1.0
	var len := 20.0
	var col := Color.WHITE
	var src: BShip = null
	var spd := 1.0
	var homing := false
	var big := false
	var tgt: BShip = null
	var vls := false          # 艦載垂直發射飛彈：冷發射（stage 0）→ 點火追蹤（stage 1）
	var stage := 0
	var age := 0.0
	var t1 := 0.7
	var cold := 120.0
	var up := Vector3.UP
	var dv := Vector3.ZERO    # 發射艦的速度（冷發射時繼承）
	var wrate := 0.0          # 彈頭角速度（導引慣性）

var allies: Array = []
var enemies: Array = []
var shots: Array = []
var hit_t := -9.0          # HUD 命中標記、擊墜標記、上次發射飛彈的時刻
var kill_t := -9.0
var msl_t := -99.0
var bbeams: Array = []      # 光束砲：{s, tg, spec, age, tick, off, vis}
var bubbles: Array = []
var fleets := {}            # 網頁版 kind → {parts, sc, center, cap}
var gt := 0.0               # 遊戲時間
var kills := 0
var deaths := 0
var wave := 0
var ship_n := 0
var next_wave := 6.0
var next_reinf := 25.0
var next_launch := 6.0
var reinf_n := 0
var vls_demo_done := false
var void_demo_done := false
var mobius: Node3D = null   # 翁法羅斯的莫比烏斯環
var awacs_pending := 0.0   # IPC SID 被擊毀後，這個時間點會有新的一艘上線
var last_alloc := -9.0
var tomb_t: BShip
var iron_dmg := 0.0
var bpaused := false
var cam_mode := 0           # 0 追尾、1 駕駛艙視點
var log_lines: Array = []   # [{t, text, warn}]
var hud_note_text := ""
var hud_note_t := -9.0
var hud_note_k := 0
var hurt_k := 0.0
var cam_shake := 0.0
var cam_pos_s := Vector3.ZERO
var radar_on := true
var bhud: Control
var shot_mm: MultiMesh
var glow_mm: MultiMesh
var fxe: Node3D
var fxc: FxCore              # Build 50：GPU 特效核心
var flak: Flak
var tick_n := 0
var vg_view := false
var vg: VGeo                # Build 51：虛擬幾何
var vg_kinds := {}
# ───── 指揮官模式 ─────
var role := "pilot"          # "pilot"／"commander"
var cc := {"az": 0.6, "pol": 1.0, "dist": 6000.0, "tx": 0.0, "ty": 1200.0, "tz": -7000.0}   # 軌道鏡頭（目前值）
var cct := {"az": 0.6, "pol": 1.0, "dist": 6000.0, "tx": 0.0, "ty": 1200.0, "tz": -7000.0}  # 軌道鏡頭（目標值，平滑逼近）
var selected: Array = []
var cmd_marks: Array = []    # 命令標記 {pos, col, t}
var drag := {"on": false, "rot": false, "moved": false, "x0": 0.0, "y0": 0.0, "x1": 0.0, "y1": 0.0}
var mini_rect := Rect2(0, 0, 0, 0)   # 小地圖（HUD 畫、這裡處理點擊）
const MINI_X0 := -16000.0
const MINI_X1 := 16000.0
const MINI_Z0 := -31500.0
const MINI_Z1 := 500.0
var post_mat: ShaderMaterial
var post_rect: ColorRect
const ENGINE_GLOW := {"frig": Color(0.55, 0.85, 1.0), "cruis": Color(0.55, 0.85, 1.0), "cap": Color(0.6, 0.88, 1.0), "hss": Color(0.55, 0.8, 1.0), "xzd": Color(0.7, 0.9, 1.0), "ipc": Color(1.0, 0.55, 0.25), "moon": Color(0, 0, 0), "whale": Color(0.7, 0.4, 1.0), "fgt": Color(0.55, 0.85, 1.0), "ifgt": Color(1.0, 0.45, 0.3), "awacs": Color(0.6, 0.88, 1.0), "fly": Color(0.55, 0.45, 1.0)}
var shot_inst: MultiMeshInstance3D
var flash_pool: Array = []
var flash_i := 0
var grid := [{}, {}]        # 每陣營一份空間格（小型艦艇）；大艦走 big_list
var big_list := [[], []]
const CELL := 700.0
const SMALL_MAX_RAD := 300.0
const GRID_PAD := 24.0   # 戰機半徑＋隔幀移動的餘裕
var mouse_dx := 0.0
var mouse_dy := 0.0
var pl := {}                # 玩家狀態
var autoplay := false
# 畫質：0 高、1 平衡（預設）、2 低。影響 POM、爆炸預算、殘骸數量、3D 解析度、泛光；另有動態解析度（幀時間過長自動降 3D 縮放）
var quality := 1
var gov_on := true
var gov_t := 0.0
var gov_acc := 0.0
var gov_n := 0
var gov_up_t := 0.0
var scale3d := 1.0
var hud_tick := 0.0
var prof := {}
var prof_on := false
var prof_t := 0.0
var prof_n := 0
# 劇本／介面狀態
var data: Dictionary = {}
var game_mode := "free"      # "script"（5 分鐘劇本）／"free"（無限）
var lang := "en"
var voice_sel := "follow"
var started := false
var ui: Control
var control := true          # 玩家可操控（白閃之後關閉）
var hud_on := true
var revealed := false
var flashed := false
var fp_done := false   # 結局：第一人稱已收掉
var doom := 0
var impacted := false
var whiteout_done := false
var ended := false
# ── 會戰模式（clash）：沒有鐵墓的艦隊對決，有勝負 ──
var guides: Array[GuideBeams] = []   # Build 39：空間站導引光束
var moon_ship: BShip = null
var scenery: Scenery = null   # Build 37：會戰模式的場景
var tomb_on := true            # false＝會戰模式：鐵墓／莫比烏斯環隱藏，禁區與命中判定停用
var tomb_root: Node3D = null
var tomb_light: OmniLight3D = null
var result := ""               # ""／"win"／"lose"
const CINE_SEC := 7.0           # Build 45：結局鏡頭——先繞著空間站（或它爆炸的位置）運鏡，再出現結算
var cine_t := -1.0
var cine_at := Vector3.ZERO
var cine_az := 0.0
var cine_dist := 2600.0
var cine_text := ""
var hss_at := Vector3.ZERO
var clash_t := 0.0
const CLASH_WAVES := 8
# ── 指揮官 3D 操作 ──
var ctrl_groups := {}          # 編隊 1..9 → Array[BShip]
var cmd_hover := Vector2(-1, -1)
var last_click_ms := 0
var last_click_pos := Vector2.ZERO
var last_group_ms := 0
var last_group_n := 0
var wave_r := 0.0
var tick_idx := 0
var obj_on := false
var enemy_hp := 1.0
var enemy_dmg := 1.0
var cue_cur := {"center": -1, "sub": -1}
var voice_player: AudioStreamPlayer
var sword: Node3D
var sword_body: Node3D
var sword_mats: Array = []
const SWORD_LEN := 6000.0   # 握柄到劍尖
var doom_light: OmniLight3D
var wave_shell: MeshInstance3D
var wave_ring: MeshInstance3D
var sky_mat: ShaderMaterial
var menu_t := 0.0
var sky_doom := 0.0
var cabin: Cabin   # Build 52：近身場景（座艙、雙手）
var nose_c := Vector2.ZERO
var bench: Bench         # Build 58：效能測試（F8）
var cine: Director       # Build 57：電影鏡頭、拍照模式
var hfx: HullFx         # Build 56：艦體受損、瀕死、空間站交通
var walk: Walk           # Build 55：離開座位走動、補給無人機
var f_t := 0.0
var death: Death         # Build 54：第一人稱擊毀演出
var launch: Launch   # Build 53：彈射出擊與降落
var radio_lines: Array = []
var radio_gate := 0.0
var radio_last := {}
const SWORD_END_Y := 1500.0 - 55.0 * 34.0
const WAVE_Z := -15500.0 + 1800.0
var sfx := {}              # 名稱 → [AudioStream]
var sfx_pool: Array = []
var sfx_last := {}
var sfx2d: AudioStreamPlayer
var bgm: AudioStreamPlayer
var bgm_db := -11.0        # 目前這首的基準音量
var music_on := true
var big_step := false
var stats_t := 0.0
var lookdev: Node = null      # V0 固定鏡頭組（--lookdev）：鏡頭由 lookdev.gd 控制

# ───────────── 啟動 ─────────────
func _ready() -> void:
	use_pom = false   # 不用 POM：改回 GLB 的法線貼圖材質
	rng.seed = Time.get_ticks_msec()
	randomize()
	var ld := "--lookdev" in OS.get_cmdline_user_args()
	if ld or "--seed" in OS.get_cmdline_user_args():   # 固定種子：每次拍的開局都一樣
		seed(4242)
		rng.seed = 4242
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--q="):
			quality = clampi(int(a_.substr(4)), 0, 2)
	_make_environment()
	_make_tomb_b()
	mobius = load("res://scripts/mobius.gd").new()
	add_child(mobius)
	mobius.build(TOMB_POS, TOMB_SCALE_W)
	_load_fleets()
	hst.setup(self)
	_core_init()
	_make_shot_render()
	_make_glow()
	fxc = FxCore.new()
	add_child(fxc)
	Explosion.core = fxc
	Breakup.preload_all()
	flak = Flak.new()
	flak.bt = self
	flak.fx = fxc
	fxe = load("res://scripts/fx_extra.gd").new()
	fxe.battle = self
	add_child(fxe)
	void_fx = VoidFx.new()
	add_child(void_fx)
	_make_pools()
	_make_cam_hud()
	_make_cockpit()
	_make_audio()
	tomb_t = BShip.new()
	tomb_t.is_tomb = true
	tomb_t.id = TOMB_ID
	tomb_t.d = {"hp": 1e9, "name": "Irontomb", "cls": "cap", "side": 1}
	tomb_t.side = 1
	tomb_t.rad = 700.0
	tomb_t.hp = 1e9
	tomb_t.hp_max = 1e9
	_load_data()
	load_settings()
	_make_doom()
	_find_sky()
	voice_player = AudioStreamPlayer.new()
	add_child(voice_player)
	ui = load("res://scripts/battle_ui.gd").new()
	ui.battle = self
	(bhud.get_parent() as CanvasLayer).add_child(ui)
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--timescale="): Engine.time_scale = float(a_.substr(12))
	# 測試用：--auto-start=script|free 跳過選單；--lang=xx；--t0=秒 從劇本時間 t0 開始
	var args := OS.get_cmdline_user_args()
	for a_ in args:   # 要在 --auto-start 之前全部讀完，不管參數順序（build 105 前順序反了會用到舊的艦隊規模）
		if a_.begins_with("--fleet="):
			opt["fleet_scale"] = int(a_.substr(8))
		if a_.begins_with("--preset="):
			opt["preset"] = int(a_.substr(9))
	for a_ in args:
		if a_.begins_with("--auto-start="):
			ui.menu.visible = false
			var l_ := "en"
			for b_ in args:
				if b_.begins_with("--lang="): l_ = b_.substr(7)
			start_game(a_.substr(13), l_, "follow")
	if ld:
		ui.menu.visible = false
		start_game("free", "en", "follow")
		(bhud.get_parent() as CanvasLayer).visible = false
		gov_on = false
		lookdev = load("res://scripts/lookdev.gd").new()
		lookdev.battle = self
		add_child(lookdev)
	menu_cam(0.0)
	prof_on = "--prof" in OS.get_cmdline_user_args()
	autoplay = "--autoplay" in OS.get_cmdline_user_args()
	big_step = "--bigstep" in OS.get_cmdline_user_args()
	for a_ in args:   # 開發用：--dev=<絕對路徑.gd> 掛上測試腳本（extends Node，有 battle 變數），一次拍多個指定畫面
		if a_.begins_with("--dev="):
			var ds := GDScript.new()
			ds.source_code = FileAccess.get_file_as_string(a_.substr(6))
			if ds.reload() == OK:
				var dn: Node = ds.new()
				dn.set("battle", self)
				add_child(dn)
	print("[battle] ready allies=", allies.size(), " enemies=", enemies.size())



# ───────────── 畫質與動態解析度 ─────────────
# ───────────── 設定（ESC 選單）：預設檔位、載入／儲存、套用 ─────────────
var opt := {}
var mouse_sens := 1.0
var sfx_db := 0.0
var glow_on := true
const FPS_CAPS := [0, 30, 60, 120, 144, 240]
const SETTINGS_PATH := "user://settings.cfg"

func opt_defaults(preset: int) -> Dictionary:
	var p := clampi(preset, 0, 2)
	return {
		"preset": p,
		"res_scale": [1.0, 1.0, 0.8][p], "dyn_res": true, "aa": [3, 1, 1][p], "vsync": false, "fps_cap": 0,
		"shadows": [2, 0, 0][p], "lighting_v1": true, "near_detail": p < 2, "soft_fx": p < 2, "contact_ao": p < 2, "bloom": p < 2, "bloom_strength": 1.0,
		"explosion_budget": p >= 1, "explosion_max": [14, 8, 5][p], "particle_density": [1.0, 0.8, 0.5][p], "engine_glow": true,
		"wreck_max": [14, 8, 4][p], "wreck_life": [60.0, 40.0, 20.0][p],
		"radar": true, "mouse_sens": 1.0, "invert_y": false, "pov_head": 1.0, "pov_shake": 1.0, "pov_fov": 1.0, "cockpit_start": true, "launch": 0, "death_fx": true, "hud_style": "clean", "hud_lock": "auto", "cinematics": true, "vol_fog": true, "vgeo": true, "motion_blur": 0.0, "pilot_voice": 0,
		"music": 1.0, "sfx": 1.0, "voice": 1.0, "fleet_scale": [2, 2, 1][p], "backdrop": [3, 2, 1][p], "vg_tau": [0.8, 1.2, 2.0][p],
		"post_grade": 1.0, "post_ca": [0.08, 0.06, 0.0][p], "post_streak": [0.45, 0.3, 0.0][p], "post_vignette": 0.25,
	}

func load_settings() -> void:
	opt = opt_defaults(1)
	var cf := ConfigFile.new()
	if cf.load(SETTINGS_PATH) == OK:
		var old: bool = int(cf.get_value("ui", "ver", 0)) < 65   # Build 65：清晰度相關的舊設定不沿用（使用者回報畫面很糊）
		for k in opt.keys():
			if old and k in ["aa", "motion_blur", "post_ca"]:
				continue
			if cf.has_section_key("g", k):
				opt[k] = cf.get_value("g", k)
			elif k in ["soft_fx", "contact_ao"]:   # Build 77 新增：舊存檔沒有這兩項，照存檔的檔位決定（低畫質關閉）
				opt[k] = int(cf.get_value("g", "preset", 1)) != 2
	apply_settings()

func save_settings() -> void:
	var cf := ConfigFile.new()
	for k in opt.keys():
		cf.set_value("g", k, opt[k])
	cf.set_value("ui", "ver", BUILD)
	if ui != null:
		cf.set_value("ui", "lang", ui.sel_lang)
	cf.save(SETTINGS_PATH)

func apply_quality(q: int) -> void:   # 預設檔位（標題選單 GRAPHICS、F4）
	opt = opt_defaults(q)
	apply_settings()
	note("GRAPHICS: " + (["HIGH", "BALANCED", "LOW"] as Array)[q])

func apply_settings() -> void:
	_apply_vg()
	if vg != null and vg.ok:
		vg.set_near(bool(opt.get("near_detail", true)))
	if cabin != null:
		cabin.apply_quality(clampi(int(opt["preset"]) if int(opt["preset"]) < 3 else 1, 0, 2))
		cabin.pov.k = float(opt.get("pov_head", 1.0))
		cabin.pov.shake_k = float(opt.get("pov_shake", 1.0))
		cabin.pov.fov_k = float(opt.get("pov_fov", 1.0))
	var vp := get_viewport()
	var q: int = int(opt["preset"])
	quality = q if q < 3 else 1
	gov_on = bool(opt["dyn_res"])
	_set_scale(float(opt["res_scale"]))
	var aa: int = int(opt["aa"])
	vp.use_taa = aa == 2
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if aa == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	if aa >= 3:   # MSAA 只處理幾何邊緣，再加 FXAA 收掉著色器裡的細鋸齒
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	vp.msaa_3d = Viewport.MSAA_2X if aa == 3 else (Viewport.MSAA_4X if aa == 4 else Viewport.MSAA_DISABLED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if opt["vsync"] else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(FPS_CAPS[int(opt["fps_cap"])])
	for m in _hull_mats:   # POM 材質（只有階段 1 展示場景用）
		m.set_shader_parameter("lod_distance", 0.0)
	Explosion.budget_enabled = bool(opt["explosion_budget"])
	Explosion.MAX_ACTIVE_PUB = int(opt["explosion_max"])
	Explosion.density = float(opt["particle_density"])
	Breakup.MAX_ACTIVE = int(opt["wreck_max"])
	Breakup.LIFETIME = float(opt["wreck_life"])
	glow_on = bool(opt["engine_glow"])
	if sky_mat != null:
		sky_mat.set_shader_parameter("nebula_detail", 0.0 if quality == 2 else 1.0)
	radar_on = bool(opt["radar"])
	mouse_sens = float(opt["mouse_sens"])
	if not pl.is_empty():
		pl["invert"] = bool(opt["invert_y"])
	sfx_db = linear_to_db(maxf(float(opt["sfx"]), 0.0001))
	if bgm != null:
		bgm.volume_db = bgm_db + linear_to_db(maxf(float(opt["music"]), 0.0001))
	if voice_player != null:
		voice_player.volume_db = linear_to_db(maxf(float(opt["voice"]), 0.0001))
	for c in get_children():
		if c is WorldEnvironment:
			var e: Environment = (c as WorldEnvironment).environment
			if e != null:
				e.glow_enabled = bool(opt["bloom"])
				e.glow_intensity = 0.9 * float(opt["bloom_strength"])
	if post_mat != null:
		post_mat.set_shader_parameter("grade", float(opt["post_grade"]))
		post_mat.set_shader_parameter("ca", float(opt["post_ca"]))
		post_mat.set_shader_parameter("streak", float(opt["post_streak"]))
		post_mat.set_shader_parameter("vignette", float(opt["post_vignette"]))
	Lighting.apply(self, bool(opt["lighting_v1"]), ([2, 1, 0] as Array)[int(opt["shadows"])])
	_apply_air()
	_apply_soft_ao()

## Build 77：接觸陰影與柔邊爆炸。兩個都能在設定選單關掉，關掉就和 Build 76 一樣
var ao_main: ContactAO = null
func _apply_soft_ao() -> void:
	RenderingServer.global_shader_parameter_set("soft_k", 1.0 if opt.get("soft_fx", true) else 0.0)
	var on: bool = opt.get("contact_ao", true)
	if on and ao_main == null and cam != null and RenderingServer.get_rendering_device() != null:   # 第一次開啟才建立
		ao_main = ContactAO.attach(cam, self, false)
	if ao_main != null:
		ao_main.set_on(on)
	if cabin != null:
		cabin.set_contact_ao(on)

func _apply_air() -> void:   # Build 58：遠近層次——遠處偏冷、融進星雲；高檔位再加體積霧，爆炸與引擎的光會在空間裡暈開
	var env: Environment = null
	for c in get_children():
		if c is WorldEnvironment:
			env = (c as WorldEnvironment).environment
	if env == null:
		return
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.10, 0.14, 0.24)
	env.fog_light_energy = 0.35
	env.fog_density = 0.62
	env.fog_depth_begin = 5000.0
	env.fog_depth_end = 60000.0
	env.fog_depth_curve = 0.8
	env.fog_aerial_perspective = 0.55
	env.fog_sky_affect = 0.0
	var vol: bool = bool(opt.get("vol_fog", true)) and quality == 0
	env.volumetric_fog_enabled = vol
	env.volumetric_fog_density = 0.00008
	env.volumetric_fog_albedo = Color(0.75, 0.82, 1.0)
	env.volumetric_fog_length = 7000.0
	env.volumetric_fog_detail_spread = 2.5
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0
	for n in ["KeyLight", "RimLight", "FillLight"]:
		var l := get_node_or_null(n) as Light3D
		if l != null:
			l.light_volumetric_fog_energy = 0.12

func _apply_vg() -> void:
	if vg != null:
		vg.tau = float(opt.get("vg_tau", 1.2))
		setup_backdrop(int(opt.get("backdrop", 2)))

func resume_game() -> void:
	bpaused = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if role == "commander" else Input.MOUSE_MODE_CAPTURED
	ui.show_pause(false)
	save_settings()

func _set_scale(v: float) -> void:
	scale3d = clampf(v, 0.55, 1.0)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale3d < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR   # 降解析度時用銳利化放大
	get_viewport().scaling_3d_scale = scale3d

func _governor(dt_real: float) -> void:
	if not gov_on or not started:
		return
	gov_acc += dt_real
	gov_n += 1
	gov_t += dt_real
	if gov_t < 2.0:
		return
	var avg := gov_acc / maxf(gov_n, 1)
	gov_acc = 0.0
	gov_n = 0
	gov_t = 0.0
	# Build 65：只有「顯示卡」真的來不及時才降解析度（CPU 是瓶頸時降了只會變糊、不會變快），最低 77%；有餘裕就升回去
	var rid := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid, true)
	var gpu := RenderingServer.viewport_get_measured_render_time_gpu(rid) * 0.001
	var top := float(opt["res_scale"])
	if avg > 0.030 and gpu > 0.026 and scale3d > 0.78:
		_set_scale(maxf(scale3d - 0.08, 0.77))
		gov_up_t = 0.0
	elif gpu > 0.0 and gpu < 0.018 and scale3d < top - 0.01:
		gov_up_t += 2.0
		if gov_up_t >= 6.0:
			_set_scale(minf(scale3d + 0.08, top))
			gov_up_t = 0.0
	else:
		gov_up_t = 0.0

# ───────────── 指揮官模式 ─────────────
func set_role(r: String) -> void:
	if r == role and not pl.is_empty():
		return
	if death != null:
		death.cancel()
	if walk != null:
		walk.end()
	if launch != null and launch.on:   # 離開座艙前先完成離艦
		launch.release(true)
	var selected_prev: Array = selected.duplicate()
	selected.clear()
	var keep_sel: Array = []
	if r == "gunner":
		for u in selected_prev:
			keep_sel.append(u)
	gun_ship = null
	if r == "commander" or r == "gunner":
		var ps = pl.get("ship") if not pl.is_empty() else null
		if ps != null and not ps.dead and ps.is_player:   # 離開座艙：戰機交給 AI 當僚機
			var f: Vector3 = Basis(ps.q).z
			ps.h = atan2(f.x, f.z)
			ps.p = asin(clampf(f.y, -1.0, 1.0))
			ps.roll = 0.0
			ps.is_player = false
			ps.spd = maxf(95.0, ps.vel.length())
			ps.order = {}
			ps.mt = 0.0
			ps.mode = 0
		if r == "gunner":
			role = "gunner"
			cam_mode = 0
			cabin_hide()
			var gs: BShip = _gun_pick(keep_sel)
			if gs == null:   # 沒有可操作的主力艦：退回指揮官
				role = "pilot"
				set_role("commander")
				return
			_gun_man(gs)
			if not ("--demo-cam" in OS.get_cmdline_user_args()):
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		role = "commander"
		var o = pl.get("orig") if not pl.is_empty() else null
		var c: Vector3 = (o as BShip).pos if (o != null and not o.dead) else ring_pos(7400.0, 0.25, 0.05)
		cct["tx"] = c.x
		cct["ty"] = c.y
		cct["tz"] = c.z
		cct["dist"] = 5500.0
		cct["az"] = 0.6
		cct["pol"] = 1.0
		for k in cct.keys():
			cc[k] = cct[k]
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		cam_mode = 0
		cabin_hide()
	else:
		role = "pilot"
		var o2 = pl.get("orig")
		if o2 != null and not o2.dead:
			_seize(o2)
		else:
			_spawn_player(true)
		if not ("--demo-cam" in OS.get_cmdline_user_args()):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ───────────── 砲手模式（Build 35）：坐進主力艦，只操作艦炮與飛彈，艦體由 AI 航行 ─────────────
var gun_ship: BShip = null
var gun_h := 0.0
var gun_p := 0.0
var gun_fov := 62.0
var gun_tgt: BShip = null
var gun_bcd := 0.0     # 光束砲冷卻
var gun_mcd := 0.0     # 飛彈冷卻
var gun_pcd := 0.0     # 脈衝砲冷卻
var gun_pn := 0
var gun_cam_p := Vector3.ZERO
var gun_dir := Vector3.FORWARD

func gun_candidates() -> Array:
	var out: Array = []
	for a in allies:
		if not a.dead and a.d["cls"] != "fgt" and a.kind != "awacs" and a.kind != "moon" and (a.d.has("beam") or a.d.has("msl")):
			out.append(a)
	return out

func _gun_pick(pref: Array) -> BShip:
	for u in pref:
		if not u.dead and u.d["cls"] != "fgt" and u.kind != "awacs" and u.kind != "moon" and (u.d.has("beam") or u.d.has("msl")):
			return u
	var cands := gun_candidates()
	if cands.is_empty():
		return null
	var ref := cam.global_position
	var best: BShip = null
	var bd := 1e18
	for a in cands:
		var dd: float = a.pos.distance_squared_to(ref) - (4.0e7 if a.kind == "cruis" or a.kind == "ipc" else 0.0)
		if dd < bd:
			bd = dd
			best = a
	return best

func _gun_man(sh: BShip) -> void:
	gun_ship = sh
	gun_tgt = null
	var e := nearest(sh.pos, enemies, 20000.0)
	var dir := (e.pos - sh.pos).normalized() if e != null else fwd_of(sh)
	gun_h = atan2(dir.x, dir.z)
	gun_p = asin(clampf(dir.y, -1.0, 1.0))
	gun_bcd = 0.0
	gun_mcd = 0.0
	note("MANNING " + sh.cs)
	sfx_play("lock_acquired", null, -4.0)

func gun_cycle(step: int) -> void:
	var c := gun_candidates()
	if c.size() < 1:
		return
	var i := c.find(gun_ship)
	i = (i + step + c.size()) % c.size() if i >= 0 else 0
	_gun_man(c[i])

func _gun_foes() -> Array:   # 砲手能瞄的目標：蟲群模式加上準星方向最近的 80 隻蟲
	if swarm == null:
		return enemies
	var L: Array = enemies.duplicate()
	for id in core.swarm_near(gun_cam_p + gun_dir * 900.0, 2400.0, 80):
		var bg = swarm.ref_of(id)
		if bg != null:
			L.append(bg)
	return L

func _gun_tick(dt: float) -> void:
	if gun_ship == null or gun_ship.dead:
		var c := gun_candidates()
		if c.is_empty():
			set_role("commander")
			ui.refresh_role()
			return
		_gun_man(_gun_pick([]))
	var sh := gun_ship
	var d := sh.d
	var sens := 0.0022 * mouse_sens * (gun_fov / 62.0)
	if not bpaused and control:
		gun_h -= mouse_dx * sens
		gun_p = clampf(gun_p - mouse_dy * sens, -1.45, 1.45)
	mouse_dx = 0.0
	mouse_dy = 0.0
	gun_dir = Vector3(sin(gun_h) * cos(gun_p), sin(gun_p), cos(gun_h) * cos(gun_p))
	gun_cam_p = sh.pos - gun_dir * sh.rad * 2.6 + Vector3.UP * sh.rad * 0.85
	# 準星下的敵艦（角度容差隨目標大小）
	var best: BShip = null
	var bs := 1e9
	for e in _gun_foes():
		if e.dead:
			continue
		var v: Vector3 = e.pos - gun_cam_p
		var dist := maxf(v.length(), 1.0)
		var ang := acos(clampf(gun_dir.dot(v / dist), -1.0, 1.0))
		var tol := maxf(0.03 * (gun_fov / 62.0), atan(e.rad / dist) * 1.35)
		if ang < tol and ang / tol < bs:
			bs = ang / tol
			best = e
	gun_tgt = best
	gun_bcd -= dt
	gun_mcd -= dt
	gun_pcd -= dt
	if bpaused or not control or ended:
		return
	var rng_ := float(d["range"]) * 1.25
	var demo_fire := "--gunner-demo" in OS.get_cmdline_user_args()   # 測試用：自動開火
	var lmb := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or demo_fire
	if lmb:
		if d.has("beam") and gun_bcd <= 0.0 and gun_tgt != null and sh.pos.distance_to(gun_tgt.pos) < rng_:
			var spec: Dictionary = d["beam"]
			gun_bcd = float(spec["cd"]) * 0.7
			for v in range(int(spec["n"])):
				_fire_beam(sh, gun_tgt, spec)
		if gun_pcd <= 0.0:   # 脈衝砲：沿準星方向的曳光彈幕
			gun_pcd = 0.1
			var aim_pt := gun_cam_p + gun_dir * (gun_cam_p.distance_to(gun_tgt.pos) if gun_tgt != null else 3500.0)
			var col := Color(0.4, 0.85, 1.0) if sh.side == 0 else Color(1.0, 0.4, 0.5)
			for k in range(2):
				var mz := gun_pos(sh)
				fire_shot(sh, mz, (aim_pt - mz).normalized(), 2600.0, 45.0, 1.5, 70.0, col, 3.2)
			gun_pn += 1
			if gun_pn % 3 == 0:
				sfx_play("blaster", sh.pos, -6.0, 0.1, 900.0)
	if (Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or demo_fire) and gun_mcd <= 0.0:
		var mt: BShip = gun_tgt
		if mt == null:   # 沒瞄到：自動鎖準星附近最大的艦
			var bsc := 0.0
			for e in _gun_foes():
				if e.dead or e.d["cls"] == "fgt" and not e.bug:
					continue
				var v2: Vector3 = e.pos - gun_cam_p
				var dist2 := maxf(v2.length(), 1.0)
				var a2 := acos(clampf(gun_dir.dot(v2 / dist2), -1.0, 1.0))
				if a2 < 0.3 and dist2 < 12000.0 and (0.3 - a2) * float(e.d["hp"]) > bsc:
					bsc = (0.3 - a2) * float(e.d["hp"])
					mt = e
		if mt != null:
			var ms: Dictionary = d["msl"] if d.has("msl") else {"n": 3, "dmg": 500.0, "cd": 6.0}
			_fire_ship_missiles(sh, mt, ms)
			gun_mcd = float(ms.get("cd", 5.0)) * 0.8
		else:
			note("NO MISSILE TARGET", 2)
			gun_mcd = 0.5

func issue_order(units: Array, order: Dictionary) -> void:
	for u in units:
		if not u.dead and not u.is_player:
			u.order = order.duplicate()
			u.mt = 0.0

func orderable() -> Array:
	var out: Array = []
	for u in selected:
		if not u.dead and u.kind != "awacs":
			out.append(u)
	selected = out.duplicate()
	return out

func cmd_mark(pos: Vector3, col: Color) -> void:
	cmd_marks.append({"pos": pos, "col": col, "t": 0.0})

func order_move(pos: Vector3) -> void:
	var us := orderable()
	if us.is_empty() or not control:
		return
	var n := us.size()
	var rsum := 0.0
	for u in us:
		rsum += u.rad
	var spacing := clampf(rsum / n * 2.4, 140.0, 650.0)
	var ga := 2.399963
	for i in range(n):   # 向日葵式陣形：避免全部疊在同一點
		var rd := spacing * sqrt(float(i)) * 0.9 if n > 1 else 0.0
		var off := Vector3(cos(i * ga) * rd, sin(i * 1.7) * rd * 0.25, sin(i * ga) * rd)
		var u: BShip = us[i]
		u.order = {"type": "move", "pos": pos + off}
		u.mt = 0.0
	cmd_mark(pos, Color(0.55, 0.9, 1.0))
	sfx_play("lock_acquired", null, -6.0)

func order_charge() -> void:
	var us := orderable()
	if us.is_empty() or not control:
		return
	issue_order(us, {"type": "charge"})
	note("CHARGE")

func order_hold() -> void:
	var us := orderable()
	if us.is_empty() or not control:
		return
	issue_order(us, {"type": "hold"})
	note("HOLD")

func order_focus(tg: BShip) -> void:
	var us := orderable()
	if us.is_empty() or not control:
		return
	issue_order(us, {"type": "focus", "tgt": tg})
	cmd_mark(tg.pos, Color(1.0, 0.35, 0.43))
	sfx_play("lock_acquired", null, -6.0)

func order_tomb() -> void:
	if not tomb_on:
		return
	var us := orderable()
	if us.is_empty() or not control:
		return
	issue_order(us, {"type": "tomb"})
	cmd_mark(TOMB_POS + Vector3(0, 800, 0), Color(1.0, 0.23, 0.36))
	sfx_play("lock_acquired", null, -6.0)

func select_group(n: int) -> void:   # 1 全軍、2 戰機、3 主力艦
	selected.clear()
	for u in allies:
		if u.dead or u.kind == "awacs":
			continue
		var cls: String = u.d["cls"]
		if n == 1 or (n == 2 and cls == "fgt") or (n == 3 and cls != "fgt"):
			selected.append(u)

func _screen_radius(s: BShip) -> float:   # 艦艇在螢幕上的大致半徑（像素），拿來點選
	var dist := maxf(cam.global_position.distance_to(s.pos), 1.0)
	var px_per_rad := get_viewport().get_visible_rect().size.y * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
	return clampf(s.rad / dist * px_per_rad, 12.0, 160.0)

func pick_enemy(m: Vector2) -> BShip:
	var best: BShip = null
	var bd := 1e9
	for e in enemies:
		if e.dead or cam.is_position_behind(e.pos):
			continue
		var sp := cam.unproject_position(e.pos)
		var d := sp.distance_to(m)
		var rad := _screen_radius(e) * 1.25
		if d < rad and d - rad < bd:
			bd = d - rad
			best = e
	return best

func pick_ally(m: Vector2) -> BShip:
	var best: BShip = null
	var bd := 1e9
	for a in allies:
		if a.dead or a.kind == "awacs" or cam.is_position_behind(a.pos):
			continue
		var d := cam.unproject_position(a.pos).distance_to(m)
		var rad := clampf(_screen_radius(a) * 1.15, 14.0, 90.0)
		if d < rad and d - rad < bd:
			bd = d - rad
			best = a
	return best

func _select_click(m: Vector2) -> void:   # 左鍵點選：單擊選取、Shift 加選、雙擊選取畫面內同型艦
	var shift := Input.is_key_pressed(KEY_SHIFT)
	var ms := Time.get_ticks_msec()
	var dbl: bool = ms - last_click_ms < 350 and m.distance_to(last_click_pos) < 10.0
	last_click_ms = ms
	last_click_pos = m
	var a := pick_ally(m)
	if a == null:
		if not shift and pick_enemy(m) == null:
			selected.clear()
		return
	if dbl:
		var vp := get_viewport().get_visible_rect()
		if not shift:
			selected.clear()
		for u in allies:
			if u.dead or u.kind != a.kind or cam.is_position_behind(u.pos) or selected.has(u):
				continue
			if vp.has_point(cam.unproject_position(u.pos)):
				selected.append(u)
	elif shift:
		if selected.has(a):
			selected.erase(a)
		else:
			selected.append(a)
	else:
		selected = [a]

func sel_centroid() -> Variant:
	var us := orderable()
	if us.is_empty():
		return null
	var c := Vector3.ZERO
	for u in us:
		c += u.pos
	return c / float(us.size())

func focus_selection() -> void:   # F：鏡頭與指令平面移到選取單位
	var c = sel_centroid()
	if c == null:
		return
	var cv: Vector3 = c
	var far := 0.0
	for u in selected:
		far = maxf(far, u.pos.distance_to(cv))
	cct["tx"] = cv.x
	cct["ty"] = cv.y
	cct["tz"] = cv.z
	cct["dist"] = clampf(far * 2.4 + 1800.0, 1500.0, 22000.0)

func focus_flagship() -> void:   # Home：回到旗艦（黑塔空間站）
	for a in allies:
		if a.kind == "hss" and not a.dead:
			cct["tx"] = a.pos.x
			cct["ty"] = a.pos.y
			cct["tz"] = a.pos.z
			cct["dist"] = 6500.0
			return

func group_key(n: int, assign: bool) -> void:   # Ctrl+數字＝設定編隊；數字＝叫出（連按兩次＝鏡頭飛過去）
	if assign:
		var us := orderable()
		if us.is_empty():
			return
		ctrl_groups[n] = us.duplicate()
		note("GROUP %d SET (%d)" % [n, us.size()])
		return
	var g: Array = ctrl_groups.get(n, []).filter(func(u): return not u.dead)
	if not g.is_empty():
		ctrl_groups[n] = g
		selected = g.duplicate()
		var ms := Time.get_ticks_msec()
		if last_group_n == n and ms - last_group_ms < 400:
			focus_selection()
		last_group_n = n
		last_group_ms = ms
	elif n <= 3:
		select_group(n)

func tomb_under(m: Vector2) -> bool:
	for i in range(TOMB_PARTS.size()):
		var wp := _tomb_part_pos(i)
		if cam.is_position_behind(wp):
			continue
		var r: float = float(TOMB_PARTS[i][3]) * TOMB_SCALE_W
		var dist := maxf(cam.global_position.distance_to(wp), 1.0)
		var px := r / dist * get_viewport().get_visible_rect().size.y * 0.5 / tan(deg_to_rad(cam.fov * 0.5))
		if cam.unproject_position(wp).distance_to(m) < maxf(px, 14.0):
			return true
	return false

func ground_point(m: Vector2) -> Variant:
	var o := cam.project_ray_origin(m)
	var d := cam.project_ray_normal(m)
	var y0: float = cc["ty"]
	if absf(d.y) < 0.0005:
		return null
	var t := (y0 - o.y) / d.y
	if t < 0.0:
		return null
	var g := o + d * t
	var from_tomb := g - TOMB_POS
	from_tomb.y = 0.0
	if tomb_on and from_tomb.length() < TOMB_AURA + 200.0:   # 不能下令進入鐵墓禁區
		g = TOMB_POS + from_tomb.normalized() * (TOMB_AURA + 200.0) + Vector3(0, y0 - TOMB_POS.y, 0)
	return g

func box_select(r: Rect2, add: bool) -> void:
	if not add:
		selected.clear()
	for u in allies:
		if u.dead or u.kind == "awacs" or cam.is_position_behind(u.pos):
			continue
		if r.has_point(cam.unproject_position(u.pos)) and not selected.has(u):
			selected.append(u)

func _commander_move(dt: float) -> void:   # WASD 平移、軌道鏡頭平滑
	var sp: float = float(cct["dist"]) * 0.8 * dt * (2.5 if Input.is_key_pressed(KEY_SHIFT) else 1.0)
	var az: float = cct["az"]
	var fwd := Vector2(-sin(az), -cos(az))
	var rgt := Vector2(cos(az), -sin(az))
	var ax := (1.0 if Input.is_key_pressed(KEY_D) else 0.0) - (1.0 if Input.is_key_pressed(KEY_A) else 0.0)
	var az_ := (1.0 if Input.is_key_pressed(KEY_W) else 0.0) - (1.0 if Input.is_key_pressed(KEY_S) else 0.0)
	cct["tx"] += (rgt.x * ax + fwd.x * az_) * sp
	cct["tz"] += (rgt.y * ax + fwd.y * az_) * sp
	var ay := (1.0 if Input.is_key_pressed(KEY_E) else 0.0) - (1.0 if Input.is_key_pressed(KEY_Q) else 0.0)   # Q/E：指令平面（與鏡頭焦點）升降
	if ay != 0.0:
		cct["ty"] = clampf(float(cct["ty"]) + ay * maxf(float(cct["dist"]) * 0.45, 250.0) * dt * (2.5 if Input.is_key_pressed(KEY_SHIFT) else 1.0), -9000.0, 14000.0)
	var k := 1.0 - exp(-dt * 9.0)
	for key in cc.keys():
		cc[key] += (cct[key] - cc[key]) * k
	for m in cmd_marks:
		m["t"] += dt
	cmd_marks = cmd_marks.filter(func(m): return m["t"] < 1.4)

func _unhandled_input(e: InputEvent) -> void:
	if role != "commander" or not started or bpaused or doom > 0 and false:
		return
	if e is InputEventMouseButton:
		var mb := e as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			cct["dist"] = clampf(float(cct["dist"]) / 1.15, 400.0, 45000.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			cct["dist"] = clampf(float(cct["dist"]) * 1.15, 400.0, 45000.0)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			# 右鍵：點擊＝下令（移動／集火），拖曳＝旋轉鏡頭；中鍵拖曳＝旋轉
			if mb.pressed:
				drag["on"] = true
				drag["rot"] = true
				drag["moved"] = false
				drag["x0"] = mb.position.x
				drag["y0"] = mb.position.y
				drag["x1"] = mb.position.x
				drag["y1"] = mb.position.y
			else:
				if drag["on"] and drag["rot"] and not drag["moved"] and mb.button_index == MOUSE_BUTTON_RIGHT:
					_cmd_click(mb.position)
				drag["on"] = false
				drag["rot"] = false
				drag["moved"] = false
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mini_rect.has_point(mb.position):   # 小地圖：點哪裡鏡頭就移到哪
					cct["tx"] = MINI_X0 + (mb.position.x - mini_rect.position.x) / mini_rect.size.x * (MINI_X1 - MINI_X0)
					cct["tz"] = MINI_Z0 + (mb.position.y - mini_rect.position.y) / mini_rect.size.y * (MINI_Z1 - MINI_Z0)
					return
				drag["on"] = true
				drag["rot"] = false
				drag["moved"] = false
				drag["x0"] = mb.position.x
				drag["y0"] = mb.position.y
				drag["x1"] = mb.position.x
				drag["y1"] = mb.position.y
			elif drag["on"] and not drag["rot"]:
				if drag["moved"]:
					var r := Rect2(Vector2(minf(drag["x0"], drag["x1"]), minf(drag["y0"], drag["y1"])), Vector2(absf(drag["x1"] - drag["x0"]), absf(drag["y1"] - drag["y0"])))
					box_select(r, Input.is_key_pressed(KEY_SHIFT))
				else:
					_select_click(mb.position)
				drag["on"] = false
				drag["moved"] = false
			elif not mb.pressed:
				drag["on"] = false
	elif e is InputEventMouseMotion:
		var mm := e as InputEventMouseMotion
		cmd_hover = mm.position
		if drag["on"]:
			if drag["rot"]:
				if absf(mm.position.x - float(drag["x0"])) + absf(mm.position.y - float(drag["y0"])) > 6.0:
					drag["moved"] = true
				if drag["moved"]:
					cct["az"] = float(cct["az"]) - (mm.position.x - float(drag["x1"])) * 0.005
					cct["pol"] = clampf(float(cct["pol"]) - (mm.position.y - float(drag["y1"])) * 0.004, 0.12, 1.52)
			else:
				if absf(mm.position.x - float(drag["x0"])) + absf(mm.position.y - float(drag["y0"])) > 6.0:
					drag["moved"] = true
			drag["x1"] = mm.position.x
			drag["y1"] = mm.position.y

func _cmd_click(m: Vector2) -> void:
	if not control:
		return
	var e := pick_enemy(m)
	if e != null:
		order_focus(e)
		return
	if tomb_on and tomb_under(m):
		order_tomb()
		return
	var g = ground_point(m)
	if g != null:
		order_move(g as Vector3)

# ───────────── 資料與開局 ─────────────
func _load_data() -> void:
	var f := FileAccess.open("res://data/battle_data.json", FileAccess.READ)
	data = JSON.parse_string(f.get_as_text())
	f.close()
	var g := FileAccess.open("res://data/radio.json", FileAccess.READ)   # Build 50：四語無線電（與語音同一份來源 tools-src/audio/radio_lines.py）
	if g != null:
		data["RADIO"] = JSON.parse_string(g.get_as_text())
		g.close()

func tr_(key: String) -> String:
	var d: Dictionary = data["str"].get(lang, data["str"]["en"])
	return str(d.get(key, data["str"]["en"].get(key, key)))

func _set_stage(tomb: bool, scen: bool) -> void:   # 鐵墓／會戰場景（行星等）的開關
	tomb_on = tomb
	_core_tomb()
	if tomb_root != null:
		tomb_root.visible = tomb
	if tomb_light != null:
		tomb_light.visible = tomb
	if mobius != null:
		mobius.visible = tomb
	if scen and scenery == null:
		scenery = Scenery.new()
		add_child(scenery)
		scenery.build(TOMB_POS)
	if scenery != null:
		scenery.visible = scen
	_find_sky()
	if sky_mat != null:
		sky_mat.set_shader_parameter("planet", 1.0 if scen else 0.0)

func clashy() -> bool:   # 會戰場景（行星、沒有鐵墓、空間站是保護目標）：會戰與蟲群共用
	return game_mode == "clash" or game_mode == "swarm"

func start_game(mode_: String, lang_: String, voice_: String, role_: String = "pilot") -> void:
	game_mode = mode_
	lang = lang_
	voice_sel = voice_
	ui.sel_lang = lang_
	started = true
	if game_mode == "swarm" and bgm != null:   # 蟲群任務換曲：Eyes In The Void — Scott Buckley（CC-BY 4.0，音量經調整）；原曲起伏大、開頭被砲火蓋掉，檔案已拉平，這裡再比主題曲大約 2.5 dB
		var sw_ = load("res://assets/sfx/bgm_swarm.mp3")
		if sw_ != null:
			sw_.loop = true
			bgm_db = -7.0
			bgm.stream = sw_
			bgm.volume_db = bgm_db + linear_to_db(maxf(float(opt["music"]), 0.0001))
			bgm.play()
	enemy_hp = 0.8 if game_mode == "script" else (2.22 if game_mode == "clash" else 1.0)   # 會戰平衡與網頁 v3 CLASH_BAL 相同
	enemy_dmg = 0.75 if game_mode == "script" else (2.63 if game_mode == "clash" else 1.0)
	_menu_clear()
	_set_stage(not clashy(), clashy())
	result = ""
	_init_world()
	if game_mode == "script":
		next_wave = data["T"]["REVEAL"] + 14.0
		hud_on = false
		ui.set_veil(Color.BLACK, 1.0, 0.001)
	else:
		hud_on = true
		obj_on = true
		revealed = true
	for a_ in OS.get_cmdline_user_args():
		if a_.begins_with("--t0="):
			gt = float(a_.substr(5))
	if role_ == "commander" or "--commander" in OS.get_cmdline_user_args():
		set_role("commander")
	elif role_ == "gunner" or "--gunner" in OS.get_cmdline_user_args():
		set_role("gunner")
	if "--cockpit" in OS.get_cmdline_user_args() or (bool(opt.get("cockpit_start", true)) and not "--demo-cam" in OS.get_cmdline_user_args()):
		cam_mode = 1
	if role == "pilot" and game_mode != "script" and ("--launch" in OS.get_cmdline_user_args() or not "--demo-cam" in OS.get_cmdline_user_args()) and launch.allowed():   # 開場從空間站彈射出擊
		var o_: BShip = pl["orig"]
		allies.erase(o_)
		spawn_n += 1
		launch.begin(int(opt.get("launch", 0)) == 0, o_.kind)
	if clashy() and cine.enabled() and ("--opening" in OS.get_cmdline_user_args() or not "--demo-cam" in OS.get_cmdline_user_args()):
		var full_ := launch.on and launch.full
		cine.clash_opening(func():
			if launch.on:
				launch.state("boot" if full_ else "ready"))
	if "--rts-demo" in OS.get_cmdline_user_args():   # 測試用：選取主力艦並下一道移動令，檢查 3D 指揮輔助線
		select_group(3)
		control = true
		var cp_: Vector3 = Vector3(float(cct["tx"]), float(cct["ty"]) + 900.0, float(cct["tz"]) - 2500.0)
		order_move(cp_)
	if "--pause-demo" in OS.get_cmdline_user_args():   # 測試用：直接顯示 ESC 選單
		bpaused = true
		ui.show_pause(true)
	if not ("--demo-cam" in OS.get_cmdline_user_args() or "--lookdev" in OS.get_cmdline_user_args()):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (role == "commander" or bpaused) else Input.MOUSE_MODE_CAPTURED

## 標題畫面的即時場景（Build 63）：劇本＝鐵墓、自由＝黑塔空間站、會戰＝兩軍對峙。艦艇在開局時整批清掉，不影響戰局
const MENU_SC := {
	"script": [Vector3(-1500, 1500, 11800), Vector3(-150, 2700, 0), 0.27, 42.0, Vector2(420, 160)],
	"free": [Vector3(-900, 330, 9900), Vector3(900, 60, 8000), 0.36, 44.0, Vector2(260, 90)],
	"clash": [Vector3(-1500, 700, 10000), Vector3(900, 0, 6900), 0.34, 48.0, Vector2(300, 110)],
	"swarm": [Vector3(-520, -120, 8900), Vector3(0, 40, 7900), 0.30, 44.0, Vector2(120, 60)],
	"rift": [Vector3(-760, -330, 8650), Vector3(0, 60, 7900), 0.34, 40.0, Vector2(70, 40)],
}
var menu_sc := ""
var menu_fire := 0.0

func _menu_ship(kind: String, p: Vector3, h: float, v: float = 0.0, k: float = 1.0) -> void:
	var s := mk_ship(kind, TOMB_POS + p, h, k)
	s.spd = v
	s.vel = fwd_of(s) * v

var menu_sw: SwarmFx = null
func _menu_clear() -> void:
	if menu_sw != null:
		menu_sw.queue_free()
		menu_sw = null
		core.swarm_off()
	if menu_sc != "":
		allies.clear()
		enemies.clear()
		menu_sc = ""

func menu_scene(k: String) -> void:
	if started or menu_sc == k:
		return
	_menu_clear()
	menu_sc = k
	menu_t = 0.0
	menu_fire = 0.6
	_set_stage(k == "script", k in ["clash", "swarm", "rift"])
	match k:
		"script":
			_menu_ship("cruis", Vector3(-960, 1190, 9850), PI - 0.5, 10.0)
			_menu_ship("ipc", Vector3(-620, 1130, 8500), PI - 0.4, 10.0)
			_menu_ship("cruis", Vector3(-1750, 1010, 8300), PI - 0.4, 10.0)
			for i in range(9):
				_menu_ship("frig", Vector3(-2000 + i * 270, 1080 + (i * 397) % 620, 9900 - (i * 911) % 1900), PI - 0.4, 13.0)
		"free":
			_menu_ship("hss", Vector3(900, 0, 7700), 0.95)
			_menu_ship("cruis", Vector3(3300, 700, 5600), 1.2, 8.0)
			_menu_ship("ipc", Vector3(500, -900, 5600), 1.1, 8.0)
			_menu_ship("cruis", Vector3(1500, 1100, 4300), 1.2, 8.0)
		"swarm", "rift":
			_menu_swarm()
		"clash":
			_menu_ship("xzd", Vector3(60, 60, 7300), 1.75)
			for i in range(5):
				_menu_ship("ipc" if i % 2 else "cruis", Vector3(-300 + (i % 3) * 700, 760 - i * 390, 5900 - (i % 2) * 900), 1.8)
			for i in range(7):
				_menu_ship("frig", Vector3(200 + (i % 4) * 330, 640 - (i * 331) % 1300, 7900 - i * 330), 1.75)
			for i in range(9):
				_menu_ship("whale", Vector3(3700 + (i % 3) * 620, 900 - (i * 467) % 1900, 5400 - (i % 4) * 900), -1.35, 0.0, 1.1 + (i % 3) * 0.3)

func _menu_swarm() -> void:   # 王蟲與盤旋的蟲群
	_menu_ship("king", Vector3(0, 0, 7900), -0.42)
	if core == null:
		return
	menu_sw = SwarmFx.new()
	add_child(menu_sw)
	menu_sw.setup(self)
	menu_sw.king_begin(enemies[0])
	menu_sw.born_t = gt - 10.0
	core.swarm_home(enemies[0].pos)
	for i in range(5):
		menu_sw.cloud(enemies[0].pos + FxCore.rdir() * 700.0, Vector3.ZERO, 420, 1, 600.0)

func menu_cam(dt: float) -> void:
	if started:
		return
	if menu_sc == "":
		menu_scene(ui.sel_mode)
	var S: Array = MENU_SC[menu_sc]
	menu_t += dt
	cam.global_position = TOMB_POS + S[0] + Vector3(sin(menu_t * 0.07) * S[4].x, sin(menu_t * 0.05 + 1.0) * S[4].y, 0.0)
	var f: Vector3 = TOMB_POS + S[1] - cam.global_position
	var r := f.cross(Vector3.UP).normalized()
	cam.look_at(cam.global_position + f - r * f.length() * float(S[2]), Vector3.UP)   # 主角推到右側，左側留給選單
	cam.fov = S[3]
	for list in [allies, enemies]:
		for s in list:
			s.pos += s.vel * dt
	if menu_sc == "clash":   # 對峙的零星砲火
		menu_fire -= dt
		if menu_fire < 0.0 and fxc != null:
			menu_fire = rr(0.25, 0.9)
			var ab := randf() < 0.6
			var A: BShip = allies[randi() % 6] if ab else enemies[randi() % enemies.size()]
			var B: BShip = enemies[randi() % enemies.size()] if ab else allies[randi() % 6]
			var hit := B.pos + Vector3(rr(-0.4, 0.4), rr(-0.4, 0.4), rr(-0.4, 0.4)) * B.rad
			fxc.beam(A.pos + fwd_of(A) * A.rad * 0.6, hit, Color(0.6, 1.3, 2.2) if ab else Color(1.9, 0.5, 2.1), 9.0, 0.55)
	_render_ships()
	if menu_sw != null:
		core.swarm_step(minf(dt, 0.05), cam.global_position)
		menu_sw.draw()

func _find_sky() -> void:
	for c in get_children():
		if c is WorldEnvironment:
			var e: Environment = (c as WorldEnvironment).environment
			if e != null and e.sky != null:
				sky_mat = e.sky.sky_material as ShaderMaterial

func _make_doom() -> void:
	sword = Node3D.new()   # 原點＝雙手握柄處，劍尖朝下
	sword.visible = false
	add_child(sword)
	var hot := Color(1.9, 0.4, 0.62)   # Godot 的泛光較強，亮度比網頁版低
	sword_body = Node3D.new()   # 劍身另成一組：長出來時只拉長劍身
	sword_body.position.y = -330.0
	sword.add_child(sword_body)
	var mk := func(mesh: Mesh, col: Color, op: float, pos: Vector3, rot: Vector3, on_body: bool = false):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_color = Color(col.r, col.g, col.b, op)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mi.material_override = m
		mi.position = pos
		mi.rotation = rot
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(sword_body if on_body else sword).add_child(mi)
		return mi
	var LB := SWORD_LEN - 330.0
	sword_mats = []
	for q in [[215.0, Color(1.5, 0.22, 0.42), 0.30], [44.0, Color(2.6, 1.9, 2.1), 0.45]]:   # 四面錐劍身（壓扁成劍的截面）
		var blade := CylinderMesh.new()
		blade.top_radius = q[0]
		blade.bottom_radius = 0.0
		blade.height = LB
		blade.radial_segments = 4
		blade.rings = 1
		var mi: MeshInstance3D = mk.call(blade, q[1], q[2], Vector3(0, -LB * 0.5, 0), Vector3.ZERO, true)
		mi.transform.basis = Basis.from_scale(Vector3(1, 1, 0.34)) * Basis(Vector3.UP, PI / 4)
		sword_mats.append([mi.material_override, q[2]])
	var guard := BoxMesh.new()
	guard.size = Vector3(1500, 110, 170)
	mk.call(guard, hot, 0.5, Vector3(0, -330, 0), Vector3.ZERO)
	var grip := CylinderMesh.new()
	grip.top_radius = 78.0
	grip.bottom_radius = 78.0
	grip.height = 1000.0
	grip.radial_segments = 8
	mk.call(grip, hot, 0.5, Vector3(0, 130, 0), Vector3.ZERO)
	var pom := SphereMesh.new()
	pom.radius = 130.0
	pom.height = 260.0
	mk.call(pom, hot, 0.5, Vector3(0, 680, 0), Vector3.ZERO)
	doom_light = OmniLight3D.new()
	doom_light.light_color = Color(1.0, 0.25, 0.38)
	doom_light.omni_range = 16000.0
	doom_light.omni_attenuation = 1.1
	doom_light.light_energy = 0.0
	add_child(doom_light)
	var shell_mat := ShaderMaterial.new()
	shell_mat.shader = load("res://shaders/wave.gdshader")
	wave_shell = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 64
	sm.rings = 32
	wave_shell.mesh = sm
	wave_shell.material_override = shell_mat
	wave_shell.visible = false
	wave_shell.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	wave_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wave_shell)
	wave_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.985
	tm.outer_radius = 1.0
	tm.rings = 96
	tm.ring_segments = 6
	wave_ring.mesh = tm
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	rm.albedo_color = Color(6.0, 1.4, 2.0)
	wave_ring.material_override = rm
	wave_ring.visible = false
	wave_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wave_ring)

func _tomb_skin(node: Node) -> void:   # Build 25：鐵墓外殼改用 tomb_hull.gdshader（保留 GLB 原本的底色與自發光）
	var sh := load("res://shaders/tomb_hull.gdshader") as Shader
	var cache: Dictionary = {}
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		if m3.mesh == null:
			continue
		for si in range(m3.mesh.get_surface_count()):
			var bm := m3.mesh.surface_get_material(si) as BaseMaterial3D
			if bm == null:
				continue
			var key := bm.resource_name
			if not cache.has(key):
				var sm := ShaderMaterial.new()
				sm.shader = sh
				sm.set_shader_parameter("base_color", Vector3(bm.albedo_color.r, bm.albedo_color.g, bm.albedo_color.b))
				sm.set_shader_parameter("metallic", bm.metallic)
				sm.set_shader_parameter("roughness", bm.roughness)
				if bm.emission_enabled:
					sm.set_shader_parameter("emit_color", Vector3(bm.emission.r, bm.emission.g, bm.emission.b))
					sm.set_shader_parameter("emit_energy", 1.5 * maxf(bm.emission_energy_multiplier, 1.0))
					sm.set_shader_parameter("albedo_k", 0.9)   # 發光部位（劍、手、核心）不壓暗
				cache[key] = sm
			m3.set_surface_override_material(si, cache[key])

# Build 61：鐵墓的兩隻主臂（材質名 _aL／_aR）拆成獨立零件，繞肩膀轉動。平常完全靜止，只有末日舉劍、下刺（與網頁 v3 相同）
const ARM_U := 41.0   # 上臂長度，單位同模型
const ARM_F := 34.0   # 前臂到手腕
var tomb_k := 1.0
var tomb_arm := {}       # 1.0／-1.0（+X／-X 側）→ Node3D
func _split_tomb_arms(root: Node3D) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m3 := mi as MeshInstance3D
		var body := ArrayMesh.new()
		var arms := {"_aL": ArrayMesh.new(), "_aR": ArrayMesh.new()}
		var cy := {}
		var armn := {"_aL": [], "_aR": []}   # 各臂表面的材質名
		for si in range(m3.mesh.get_surface_count()):
			var nm: String = m3.mesh.surface_get_material(si).resource_name
			var to: ArrayMesh = arms.get(nm.right(3), body)
			var sa: Array = m3.mesh.surface_get_arrays(si)
			to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _relax_hands2(sa) if nm == "hand" else sa)
			to.surface_set_material(to.get_surface_count() - 1, m3.get_active_material(si))
			if armn.has(nm.right(3)):
				armn[nm.right(3)].append(nm)
			if nm.begins_with("thorn_a"):   # 肩關節高度＝荊棘環中心
				var bt := ArrayMesh.new()
				bt.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m3.mesh.surface_get_arrays(si))
				cy[nm.right(3)] = bt.get_aabb().get_center().y
		if cy.size() < 2:
			continue
		for si in range(m3.mesh.get_surface_count()):
			m3.set_surface_override_material(si, null)
		m3.mesh = body
		for k in arms:
			var src: ArrayMesh = arms[k]
			var bb: AABB = src.get_aabb()
			var sg := signf(bb.get_center().x)
			var px := bb.position.x if sg > 0.0 else bb.end.x   # 肩關節＝最靠近身體的一端
			var py: float = cy[k]
			tomb_k = 16.0914 / absf(px)   # 換算成網頁版模型的單位（這裡的模型大 5.6%），所有關節常數才能共用
			px *= tomb_k
			py *= tomb_k
			var rig := Node3D.new()
			rig.scale = Vector3.ONE / tomb_k
			m3.add_child(rig)
			var up := MeshInstance3D.new()
			var fo := MeshInstance3D.new()
			var hs := -1   # 手的表面另外拆成手掌與手指
			for si in range(armn[k].size()):
				if str(armn[k][si]).begins_with("hand"):
					hs = si
			up.mesh = _clip_arm(src, Vector3(-px, -py, 0), sg, true, hs)
			fo.mesh = _clip_arm(src, Vector3(-px, -py, 0), sg, false, hs)
			rig.add_child(up)
			rig.add_child(fo)
			up.position = Vector3(px, py, 0)
			fo.position = Vector3(px + sg * ARM_U, py, 0)
			var j := MeshInstance3D.new()   # 肘關節（打直時不顯示）
			var sm := SphereMesh.new()
			sm.radius = 4.1
			sm.height = 8.2
			sm.radial_segments = 10
			sm.rings = 5
			j.mesh = sm
			for si in range(src.get_surface_count()):
				if src.surface_get_material(si) != null and str(armn[k][si]).begins_with("armor"):
					j.material_override = src.surface_get_material(si)
			j.visible = false
			fo.add_child(j)
			var hand := _make_hand(src, hs, Vector3(-px - sg * ARM_U, -py, 0), sg)
			fo.add_child(hand["root"])
			fo.add_child(hand["rest"])
			tomb_arm[sg] = {"u": up, "f": fo, "j": j, "g": hand["grip"], "h": hand, "s": Vector3(px, py, 0)}
		return

## Build 75：手臂從手肘切成上臂與前臂（模型本來是一整根直的）。平常完全打直，和原模型一樣；末日時才屈肘
func _clip_arm(src: ArrayMesh, off: Vector3, sg: float, upper: bool, skip: int) -> ArrayMesh:
	var out := ArrayMesh.new()
	for si in range(src.get_surface_count()):
		if si == skip:
			continue
		var a := src.surface_get_arrays(si)
		var P: PackedVector3Array = Transform3D(Basis.from_scale(Vector3.ONE * tomb_k), Vector3.ZERO) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		var Nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var has_uv: bool = a[Mesh.ARRAY_TEX_UV] != null
		var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if has_uv else PackedVector2Array()
		var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(P.size()))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var cnt := 0
		for t in range(0, I.size(), 3):
			var poly: Array = []
			for e in range(3):
				var i0 := I[t + e]
				var i1 := I[t + (e + 1) % 3]
				var d0 := (P[i0].x + off.x) * sg - ARM_U
				var d1 := (P[i1].x + off.x) * sg - ARM_U
				var n0 := d0 <= 0.0 if upper else d0 >= 0.0
				var n1 := d1 <= 0.0 if upper else d1 >= 0.0
				if n0:
					poly.append([i0, i0, 0.0])
				if n0 != n1:
					poly.append([i0, i1, d0 / (d0 - d1)])
			for e in range(1, poly.size() - 1):
				for v in [poly[0], poly[e], poly[e + 1]]:
					st.set_normal(Nn[v[0]].lerp(Nn[v[1]], v[2]).normalized())
					if has_uv:
						st.set_uv(U[v[0]].lerp(U[v[1]], v[2]))
					st.add_vertex(P[v[0]].lerp(P[v[1]], v[2]) + off - Vector3(0.0 if upper else sg * ARM_U, 0, 0))
					cnt += 1
		if cnt > 0:
			st.set_material(src.surface_get_material(si))
			st.commit(out)
	return out

## 手拆成手掌、四指兩節、拇指（模型本來就是分開的小塊），握劍時才捲起來。座標以肘為原點、手指朝 sg·X；與網頁 buildHand 相同
func _make_hand(src: ArrayMesh, si: int, off: Vector3, sg: float) -> Dictionary:
	var a := src.surface_get_arrays(si)
	var P: PackedVector3Array = Transform3D(Basis.from_scale(Vector3.ONE * tomb_k), Vector3.ZERO) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	var Nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(P.size()))
	var has_uv: bool = a[Mesh.ARRAY_TEX_UV] != null
	var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if has_uv else PackedVector2Array()
	var bin := {"palm": [], "th": []}
	for f in range(4):
		bin["a%d" % f] = []
		bin["b%d" % f] = []
	var tz := 0.0
	var ty := 0.0
	for t in range(0, I.size(), 3):
		var mn := 1e9
		var mx := -1e9
		var ay := 1e9
		var az := 0.0
		var ym := 0.0
		for e in range(3):
			var v := P[I[t + e]] + off
			ym += v.y / 3.0
			mn = minf(mn, v.x * sg)
			mx = maxf(mx, v.x * sg)
			ay = minf(ay, absf(v.y))
			az = maxf(az, absf(v.z))
		var k := "%s%d" % ["a" if mx < 50.6 else "b", clampi(roundi((ym + 3.7) / 2.45), 0, 3)]
		if mn < 35.0 or (mx < 42.0 and az > 0.55 and ay < 4.35 and mx - mn < 0.1):
			k = "palm"
		elif mn < 40.5 or ay > 7.0:
			k = "th"
		bin[k].append(t)
		var v0 := P[I[t]] + off
		if mn > 57.0:
			tz += v0.z
		if k == "th":
			ty += v0.y
	var cz := -1.0 if tz < 0.0 else 1.0
	var side := 1.0
	var flip := ty < 0.0   # 原模型的左手裝成了右手（拇指朝下）：拇指上下鏡像，三角形順序跟著反轉
	var piv := {"palm": Vector3(sg * 34.0, 0, 0), "th": Vector3(sg * 37.7, side * 4.4, 0)}
	var H := {"root": Node3D.new(), "cz": cz, "side": side, "sg": sg, "fing": [null, null, null, null]}
	for f in range(4):
		piv["a%d" % f] = Vector3(sg * 41.3, f * 2.45 - 3.7, 0)
		piv["b%d" % f] = Vector3(sg * 50.2, f * 2.45 - 3.7, 0)
	for k in bin:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var fl: bool = flip and k == "th"
		var my := Vector3(1, -1 if fl else 1, 1)
		for t in bin[k]:
			for e in ([0, 2, 1] if fl else [0, 1, 2]):
				var q: int = I[t + e]
				st.set_normal(Nn[q] * my)
				if has_uv:
					st.set_uv(U[q])
				st.add_vertex((P[q] + off) * my - piv[k])
		st.set_material(src.surface_get_material(si))
		var m := MeshInstance3D.new()
		m.mesh = st.commit()
		H[k] = m
	H["th"].position = piv["th"] - piv["palm"]
	H["root"].add_child(H["palm"])
	H["root"].add_child(H["th"])
	for f in range(4):
		var fa: MeshInstance3D = H["a%d" % f]
		var fb: MeshInstance3D = H["b%d" % f]
		fa.position = piv["a%d" % f] - piv["palm"]
		fb.position = piv["b%d" % f] - piv["a%d" % f]
		fa.add_child(fb)
		H["root"].add_child(fa)
		H["fing"][3 - f if side > 0.0 else f] = [fa, fb]   # 由食指（拇指側）排到小指
	H["root"].position = piv["palm"]
	var g := Node3D.new()   # 握拳後掌中空隙的中心＝劍柄
	g.position = Vector3(sg * 2.4, 0, cz * 3.0)
	H["root"].add_child(g)
	H["grip"] = g
	H["thq"] = Quaternion(Vector3(sg * 0.9, side * 0.43, 0).normalized(), Vector3(-sg * 0.15, -side * 0.15, cz).normalized())
	# 靜止時的手：手指放鬆微彎的固定姿勢，合成一個網格
	_curl_hand(H, 0.0)
	var rs := SurfaceTool.new()
	rs.append_from((H["palm"] as MeshInstance3D).mesh, 0, Transform3D.IDENTITY)
	rs.append_from((H["th"] as MeshInstance3D).mesh, 0, (H["th"] as Node3D).transform)
	for ff in H["fing"]:
		rs.append_from(ff[0].mesh, 0, ff[0].transform)
		rs.append_from(ff[1].mesh, 0, ff[0].transform * ff[1].transform)
	rs.set_material(src.surface_get_material(si))
	var rest := MeshInstance3D.new()
	rest.mesh = rs.commit()
	rest.position = H["root"].position
	H["rest"] = rest
	H["rq"] = Quaternion(Vector3(0, 0, 1), deg_to_rad(-7.0 * sg)) * Quaternion(Vector3(1, 0, 0), deg_to_rad(42.0 * cz))   # 靜止時手腕略內轉、下垂，正面才看得到手指的弧度
	rest.quaternion = H["rq"]
	H["root"].visible = false
	return H

## 放鬆的手指角度（度，食指→小指）：第一節、第二節。握拳為 125、100
const REST_A := [14.0, 17.0, 20.0, 23.0]
const REST_B := [24.0, 27.0, 30.0, 33.0]
func _curl_hand(H: Dictionary, k: float) -> void:
	var d: float = -float(H["sg"]) * float(H["cz"]) * PI / 180.0
	for i in range(4):
		(H["fing"][i][0] as Node3D).rotation.y = d * lerpf(REST_A[i], 125.0, k)
		(H["fing"][i][1] as Node3D).rotation.y = d * lerpf(REST_B[i], 100.0, k)
	(H["th"] as Node3D).quaternion = Quaternion.IDENTITY.slerp(H["thq"], lerpf(0.15, 1.0, k))

## 副手（下面那一對）只需要放鬆的固定姿勢：直接彎頂點。關節點量自模型（+X 側；−X 側左右對稱），依序為指根、指節、指尖；與網頁 relaxHands2 相同
const HAND2 := [[Vector3(54.49, 26.67, 14.21), Vector3(59.21, 25.22, 16.58), Vector3(63.07, 25.75, 18.52)], [Vector3(54.98, 28.78, 14.21), Vector3(59.75, 27.55, 16.58), Vector3(63.66, 28.25, 18.52)], [Vector3(55.48, 30.90, 14.21), Vector3(60.30, 29.88, 16.58), Vector3(64.25, 30.75, 18.52)], [Vector3(55.98, 33.02, 14.21), Vector3(60.85, 32.21, 16.58), Vector3(64.83, 33.25, 18.52)]]
func _relax_hands2(a: Array) -> Array:
	var P: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var Nn: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var J: Array = []
	var ks := 1.05645   # 這裡的模型單位比網頁版大 5.6%
	for sg: float in [1.0, -1.0]:
		for f in range(4):
			var m := Vector3(sg, 1, 1) * ks
			var B: Vector3 = HAND2[f][0] * m
			var K: Vector3 = HAND2[f][1] * m
			var E: Vector3 = HAND2[f][2] * m
			var i := 3 - f
			var ax := (E - B).normalized().cross(Vector3(-0.44 * sg, 0.1, 0.88)).normalized()   # 往身前內側彎
			var q1 := Quaternion(ax, deg_to_rad(REST_A[i]))
			var qm := Quaternion(ax, deg_to_rad(REST_A[i] + REST_B[i] * 0.5))
			var q2 := Quaternion(ax, deg_to_rad(REST_A[i] + REST_B[i]))
			var K2 := B + q1 * (K - B)
			J.append([K, 0.5 * ks, K2, qm])
			J.append([E, 0.3 * ks, K2 + q2 * (E - K), q2])
	# 左副手的拇指原本朝下（裝成右手）：移到和右手對稱的位置
	var ta := Vector3(52.38, 29.83, 12.87) * ks
	var te := Vector3(55.57, 27.48, 14.81) * ks
	var ta2 := Vector3(52.69, 31.12, 12.87) * ks
	var te2 := Vector3(57.35, 35.04, 14.81) * ks
	var qt := Quaternion((te - ta).normalized(), (te2 - ta2).normalized())
	J.append([ta, 0.65 * ks, ta2, qt])
	J.append([te, 0.3 * ks, te2, qt])
	var hit := 0
	for i in range(P.size()):
		for j in J:
			if P[i].distance_to(j[0]) < j[1]:
				P[i] = j[2] + (j[3] as Quaternion) * (P[i] - j[0])
				Nn[i] = (j[3] as Quaternion) * Nn[i]
				hit += 1
				break
	if hit == 0:
		push_warning("tomb: hand joints not found")
	a[Mesh.ARRAY_VERTEX] = P
	a[Mesh.ARRAY_NORMAL] = Nn
	return a

func _arm_basis(dir: Vector3, up: Vector3, sg: float) -> Quaternion:   # X＝sg·dir、Y 盡量靠近 up
	var x := dir * sg
	var y := (up - x * up.dot(x)).normalized()
	return Basis(x, y, x.cross(y)).get_rotation_quaternion()

## 末日動作（使用者指定：屈肘抓著劍往下捅，手肘 80～90 度）。p＝DOOM→IMPACT 進度，與網頁 battle-render.js 的 doomPose 相同
## 0.04～0.28 舉起合握 → 0.12～0.36 劍身長出 → 停住蓄力 → 0.70～0.86 再抬高 → 0.86～1 猛力下捅，落地＝IMPACT
func _doom_pose(p: float) -> Dictionary:
	var stab := pow(clampf((p - 0.86) / 0.14, 0.0, 1.0), 2.4)
	var wind := _smooth((p - 0.70) / 0.16)
	return {"raise": _smooth((p - 0.04) / 0.24), "pitch": lerpf(lerpf(26.0, 15.0, wind), 135.0, stab), "tilt": lerpf(lerpf(9.0, 15.0, wind), 4.7, stab), "stab": stab, "wind": wind, "grow": _smooth((p - 0.12) / 0.24)}

func _pose_tomb_arms(t: float, pitch_deg: float, stab: float, tilt_deg: float) -> Vector3:   # 回傳雙手握劍處（世界座標）
	if tomb_arm.size() < 2:
		return TOMB_POS + Vector3(0, 5100.0 - 3300.0 * stab, 1300.0 * stab)
	var a := deg_to_rad(pitch_deg)
	var tl := deg_to_rad(tilt_deg)
	var reach := 50.4   # 肩到劍柄的距離（手肘約 85 度）
	var wr := _smooth((t - 0.35) / 0.65)
	var curl := _smooth((t - 0.6) / 0.4)
	for sg: float in tomb_arm:
		var A: Dictionary = tomb_arm[sg]
		var S: Vector3 = A["s"]
		var U: Node3D = A["u"]
		var F: Node3D = A["f"]
		var hd: Dictionary = A["h"]
		var root: Node3D = hd["root"]
		(A["j"] as Node3D).visible = t > 0.02
		root.visible = t > 0.0
		(hd["rest"] as Node3D).visible = t <= 0.0
		_curl_hand(hd, curl)
		if t <= 0.0:
			U.quaternion = Quaternion.IDENTITY
			F.quaternion = Quaternion.IDENTITY
			root.quaternion = hd["rq"]
			F.position = S + Vector3(sg * ARM_U, 0, 0)
			continue
		var r := sqrt(reach * reach - S.x * S.x)
		var up := Vector3(0, cos(tl), -sin(tl))   # 劍身方向；雙手沿劍柄一上一下
		var goal := Vector3(0, S.y + cos(a) * r, sin(a) * r) + up * sg * 4.7
		up *= float(hd["side"])   # 拇指朝劍柄末端
		var fd := Vector3(-sg, 0, 0.35).normalized()
		var hq := Quaternion.IDENTITY
		var E := S
		var u := 1.0 - t
		for it in range(3):   # 手腕的位置取決於前臂方向，疊代幾次就收斂
			hq = _arm_basis((fd - up * fd.dot(up)).normalized(), up, sg)
			var w1 := goal - hq * (hd["grip"] as Node3D).position
			var W := (S + Vector3(sg * (ARM_U + ARM_F), 0, 0)) * (u * u) + Vector3(sg * 56.0, S.y + 42.0, 24.0) * (2.0 * u * t) + w1 * (t * t)   # 由打直的姿勢沿弧線移到握劍位置
			var n := W - S
			var d := minf(n.length(), (ARM_U + ARM_F) * 0.9999)
			n = n.normalized()
			var pole := Vector3(sg, -0.15 + 0.4 * stab, 0.30 - 0.65 * stab)   # 手肘朝兩側張開
			pole = (pole - n * pole.dot(n)).normalized()
			var c := clampf((ARM_U * ARM_U + d * d - ARM_F * ARM_F) / (2.0 * ARM_U * d), -1.0, 1.0)
			E = S + n * (ARM_U * c) + pole * (ARM_U * sqrt(1.0 - c * c))
			fd = (W - E).normalized()
		var ax := Vector3(sg, 0, 0)
		U.quaternion = Quaternion(ax, (E - S).normalized())
		F.position = E
		F.quaternion = Quaternion(ax, fd).slerp(_arm_basis(fd, up, sg), wr)   # 前臂跟著手轉
		root.quaternion = (hd["rq"] as Quaternion).slerp(F.quaternion.inverse() * hq, wr)
	return (tomb_arm[1.0]["g"] as Node3D).global_position.lerp((tomb_arm[-1.0]["g"] as Node3D).global_position, 0.5)

func _make_tomb_b() -> void:
	var ps := load("res://assets/models/irontomb.glb") as PackedScene
	var root := ps.instantiate() as Node3D
	tomb_root = root
	add_child(root)
	var aabb := _merged_aabb(root)
	var s := (248.0 * TOMB_SCALE_W) / maxf(aabb.size.y, 0.001)
	root.scale = Vector3.ONE * s
	root.position = TOMB_POS
	_tomb_skin(root)
	_split_tomb_arms(root)
	Lighting.mark_caster(root)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.16, 0.27)
	l.light_energy = 4.0
	l.position = TOMB_POS + Vector3(0, 400, 1400)
	l.omni_range = 14000.0
	l.omni_attenuation = 1.6
	l.shadow_enabled = false
	add_child(l)
	tomb_light = l

var hdmg: RefCounted   # 艦體損傷紀錄
var hst: HullStruct    # 結構破壞

func _load_fleets() -> void:
	hdmg = load("res://scripts/hull_damage.gd").new(self)
	hst = HullStruct.new(self)
	vg = VGeo.new()
	vg.hdmg = hdmg
	vg.carve = hst.tex_res
	add_child(vg)
	var vcf := ConfigFile.new()   # 此時設定還沒載入，直接讀檔
	vcf.load(SETTINGS_PATH)
	if "--no-vg" in OS.get_cmdline_user_args() or not bool(vcf.get_value("g", "vgeo", true)) or not vg.load_data("res://data/vgeo/ships.vg"):
		print("[vgeo] off")
	for kind in KMODEL.keys():
		var spec: Array = KMODEL[kind]
		var model: String = spec[0]
		var ps := load("res://assets/models/" + model + ".glb") as PackedScene
		if ps == null:
			push_warning("missing model " + model)
			continue
		var root := ps.instantiate() as Node3D
		add_child(root)
		var parts_src: Array = []
		_collect_meshes(root, root, parts_src)
		var aabb := _merged_aabb(root)
		var sc := float(spec[1]) / maxf(aabb.size.z, 0.001)
		var center := aabb.get_center()
		var cp_node := root.find_child("HP_COCKPIT", true, false)
		var cp_pos := (cp_node as Node3D).global_position if cp_node != null else Vector3(0, 0, 0)
		var eng: Array = []
		for n_ in root.find_children("HP_ENGINE*", "Node3D", true, false):
			eng.append((n_ as Node3D).global_position)
		if eng.is_empty():   # 沒有引擎錨點：放在船尾中央
			eng.append(Vector3(center.x, center.y, aabb.position.z))
		var gn := root.find_child("HP_GUIDE_1", true, false) as Node3D
		var guide_pos: Variant = gn.global_position if gn != null else null
		root.queue_free()
		var cap: int = int(spec[3])
		var parts: Array = []
		if vg.ok and kind in ["frig", "cruis", "ipc", "whale", "king", "hss", "xzd", "awacs"]:
			hdmg.add_kind(kind, parts_src)
		if vg.ok:   # 材質齊全就走虛擬幾何；有特殊材質（玻璃穹頂等）的艦種沿用一般繪製
			var src := {}
			for p in parts_src:
				_convert_materials(p["mesh"], model)
				for si in range((p["mesh"] as Mesh).get_surface_count()):
					var mt_ := (p["mesh"] as Mesh).surface_get_material(si)
					if mt_ != null:
						src[mt_.resource_name] = mt_
			if vg.add_kind(kind, model, src, cap, 0 if kind == "moon" else Lighting.SHADOW_MASK, HullStruct.KEY.has(kind)):
				vg_kinds[kind] = true
				var rest: Array = []   # 虛擬幾何不處理的特殊材質（玻璃穹頂）：抽出來用一般方式畫
				for p in parts_src:
					var am := ArrayMesh.new()
					var me := p["mesh"] as Mesh
					for si in range(me.get_surface_count()):
						if not (me.surface_get_material(si) is BaseMaterial3D):
							am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, me.surface_get_arrays(si))
							am.surface_set_material(am.get_surface_count() - 1, me.surface_get_material(si))
					if am.get_surface_count() > 0:
						rest.append({"mesh": am, "local": p["local"]})
				parts_src = rest
			else:
				print("[vgeo] skip ", kind, " ", src.keys())
		for p in parts_src:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = p["mesh"]
			mm.use_custom_data = true
			mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
			mm.instance_count = cap
			if not vg_kinds.has(kind):
				_convert_materials(mm.mesh, model)
			mm.visible_instance_count = 0
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.custom_aabb = AABB(Vector3(-40000, -40000, -40000), Vector3(80000, 80000, 80000))
			var m0 := mm.mesh.surface_get_material(0)
			if kind != "moon" and (m0 == null or m0.resource_name != "v3_glass"):   # 螺絲星太大，投影會把半支艦隊蓋黑；玻璃罩投實心影子會把裡面的城市罩黑
				Lighting.mark_caster(mmi)
			add_child(mmi)
			parts.append({"mm": mm, "local": p["local"]})
		fleets[kind] = {"parts": parts, "guide": guide_pos, "sc": sc, "center": center, "size": aabb.size, "cap": cap, "cockpit": cp_pos, "engines": eng}
		if vg_kinds.has(kind) and ENGINE_GLOW.has(kind) and (ENGINE_GLOW[kind] as Color).v > 0.0:
			if efx == null:
				efx = load("res://scripts/engine_fx.gd").new()
				efx.setup(vg)
				add_child(efx)
			efx.add_kind(kind, eng, sc, float(spec[1]), ENGINE_GLOW[kind], cap)
		elif ENGINE_GLOW.has(kind) and (ENGINE_GLOW[kind] as Color).v > 0.0:
			glow_cpu.append(kind)

func _make_shot_render() -> void:
	shot_mm = MultiMesh.new()
	shot_mm.transform_format = MultiMesh.TRANSFORM_3D
	shot_mm.use_colors = true
	var bm := BoxMesh.new()
	bm.size = Vector3(1, 1, 1)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(3.5, 3.5, 3.5, 1.0)
	bm.material = m
	shot_mm.mesh = bm
	shot_mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
	shot_mm.instance_count = 3000
	shot_mm.visible_instance_count = 0
	shot_inst = MultiMeshInstance3D.new()
	shot_inst.multimesh = shot_mm
	shot_inst.custom_aabb = AABB(Vector3(-40000, -40000, -40000), Vector3(80000, 80000, 80000))
	shot_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shot_inst)

func _make_glow() -> void:   # 引擎光暈：全艦隊共用一個 MultiMesh（加法混色的公告板）
	glow_mm = MultiMesh.new()
	glow_mm.transform_format = MultiMesh.TRANSFORM_3D
	glow_mm.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/glow.gdshader")
	q.material = m
	glow_mm.mesh = q
	glow_mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
	glow_mm.instance_count = 2500
	glow_mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = glow_mm
	mi.custom_aabb = AABB(Vector3(-40000, -40000, -40000), Vector3(80000, 80000, 80000))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

var dust: SpaceDust

func _update_dust() -> void:   # Build 27：太空塵速度感（只在駕駛模式且速度夠快時顯示）
	if dust == null:
		dust = SpaceDust.new()
		add_child(dust)
	var on: bool = quality < 2 and role == "pilot" and doom == 0 and not bool(pl.get("dead", false)) and not pl.is_empty()
	dust.update(cam.global_position, pl["vel"] if on else Vector3.ZERO, on)

var efx = null             # Build 70：引擎光點與尾焰由顯示卡計算（engine_fx.gd）
var glow_cpu: Array = []   # 沒有走虛擬幾何的艦種，仍由 CPU 計算
func _render_glows() -> void:
	if efx != null:
		efx.update(gt, glow_on)
	if glow_cpu.is_empty():
		glow_mm.visible_instance_count = 0
		fxe.end_trails()
		return
	if not glow_on:
		glow_mm.visible_instance_count = 0
		fxe.end_trails()
		return
	var n := 0
	var cap := glow_mm.instance_count
	var cp := cam.global_position
	var hide_pl: bool = pl.get("dead", false) or (cam_mode == 1 and not death.out and not cine.on and not cine.photo)
	for list in ([glow_l] if core != null else [allies, enemies]):
		for s in list:
			if s.dead or s.hidden or (s.is_player and hide_pl):
				continue
			if efx != null and efx.kinds.has(s.kind):
				continue
			var gk: Array = _glow_kind(s.kind)
			if gk.is_empty():
				continue
			var len_m: float = gk[1] * s.k
			var d2: float = s.pos.distance_squared_to(cp)
			var big: bool = len_m >= 100.0
			if n >= cap:
				break
			var bs: Basis = s.bas
			var thr: float = clampf(s.thr + (0.5 if (s.is_player and pl["boost"]) else 0.0), 0.0, 1.5)
			var d := maxf(len_m * 0.05, 1.6) * (0.55 + 0.8 * thr) * (0.85 + 0.3 * sin(gt * 9.0 + float(s.id)))
			var col: Color = gk[2]
			if d2 > (3.24e8 if big else 4.0e6):   # Build 67：小型艦 2 公里外、大型艦 18 公里外，併成一個光點（6 公里內仍有一條尾跡）
				var c0: Vector3 = s.pos + bs * ((gk[3] as Vector3) * s.k)
				glow_mm.set_instance_transform(n, Transform3D(Basis.IDENTITY * (d * 1.25), c0))
				glow_mm.set_instance_color(n, col)
				n += 1
				if d2 < 3.6e7:
					fxe.add_trail(c0, bs.z, d * (2.5 + 7.0 * thr), d * 0.4, Color(col, 1.0) * 0.9)
				continue
			for a in gk[0]:
				if n >= cap:
					break
				var wp: Vector3 = s.pos + bs * ((a as Vector3) * s.k)
				glow_mm.set_instance_transform(n, Transform3D(Basis.IDENTITY * d, wp))
				glow_mm.set_instance_color(n, col)
				n += 1
				fxe.add_trail(wp, bs.z, d * (2.5 + 7.0 * thr), d * 0.28, Color(col, 1.0) * 0.9)
	glow_mm.visible_instance_count = n
	fxe.end_trails()

## 每種艦的引擎資料只算一次：[引擎位置（已乘縮放）, 艦長, 顏色, 引擎中心]
var _gk := {}
func _glow_kind(kind: String) -> Array:
	if _gk.has(kind):
		return _gk[kind]
	var out: Array = []
	if ENGINE_GLOW.has(kind) and (ENGINE_GLOW[kind] as Color).v > 0.0 and fleets.has(kind) and not (fleets[kind]["engines"] as Array).is_empty():
		var f: Dictionary = fleets[kind]
		var pts := PackedVector3Array()
		var mid := Vector3.ZERO
		for a in f["engines"]:
			var p: Vector3 = ((a as Vector3) - (f["center"] as Vector3)) * float(f["sc"])
			pts.append(p)
			mid += p
		out = [pts, float(KMODEL[kind][1]), ENGINE_GLOW[kind], mid / pts.size()]
	_gk[kind] = out
	return out

func _make_pools() -> void:
	var sm := SphereMesh.new()
	sm.radius = 0.5
	sm.height = 1.0
	sm.radial_segments = 12
	sm.rings = 6
	for i in range(64):
		var mi := MeshInstance3D.new()
		mi.mesh = sm
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mi.material_override = m
		mi.visible = false
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		flash_pool.append({"n": mi, "m": m, "t": 0.0, "dur": 0.1, "size": 1.0, "col": Color.WHITE, "on": false})
	# Build 94：所有光束一次畫完，沒有條數上限。以前是 24 組節點，大會戰同時有近 60 條，超過的只算傷害、畫面上看不到
	beam_mm = MultiMesh.new()
	beam_mm.transform_format = MultiMesh.TRANSFORM_3D
	beam_mm.use_colors = true
	beam_mm.mesh = _beam_mesh()
	beam_mm.instance_count = BEAM_MAX
	beam_mm.visible_instance_count = 0
	beam_mm.custom_aabb = AABB(Vector3.ONE * -60000.0, Vector3.ONE * 120000.0)
	var bi := MultiMeshInstance3D.new()
	bi.multimesh = beam_mm
	var bmat := ShaderMaterial.new()
	bmat.shader = load("res://shaders/beam.gdshader")
	bi.material_override = bmat
	bi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bi)

const BEAM_MAX := 192
var beam_mm: MultiMesh
func _beam_mesh() -> ArrayMesh:   # 兩片交叉的長條（沿 Y，長寬各 1）
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for k in range(2):
		var d := Vector3(0.5, 0, 0) if k == 0 else Vector3(0, 0, 0.5)
		var o := v.size()
		v.append_array([-d - Vector3(0, .5, 0), d - Vector3(0, .5, 0), d + Vector3(0, .5, 0), -d + Vector3(0, .5, 0)])
		uv.append_array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		ix.append_array([o, o + 1, o + 2, o, o + 2, o + 3])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _make_cockpit() -> void:
	cabin = Cabin.new()
	add_child(cabin)
	cabin.setup(self)
	launch = Launch.new(self)
	death = Death.new(self)
	walk = Walk.new(self)
	hfx = HullFx.new()
	add_child(hfx)
	hfx.setup(self)
	cine = Director.new()
	add_child(cine)
	cine.setup(self)
	bench = Bench.new()
	add_child(bench)
	bench.setup(self)

func walking() -> bool:
	return walk != null and walk.on
func dying() -> bool:
	return death != null and death.on
func _radio_trim() -> void:   # 最多 6 則；主題台詞還沒講完前不會被擠掉
	var now := Time.get_ticks_msec() / 1000.0
	var i := 0
	while radio_lines.size() > 6 and i < radio_lines.size():
		var r: Dictionary = radio_lines[i]
		if r.has("hold") and now - float(r["t"]) < float(r["life"]):
			i += 1
		else:
			radio_lines.remove_at(i)
func radio_push(cs: String, text: String) -> void:
	radio_lines.append({"t": Time.get_ticks_msec() / 1000.0, "cs": cs, "text": text, "cat": "ctrl", "life": 8.0})
	_radio_trim()

func cabin_hide() -> void:
	if cabin != null and cabin.on:
		cabin.show_near(false)

func awacs_alive() -> bool:
	for a in allies:
		if not a.dead and a.kind == "awacs":
			return true
	return false

func is_firing() -> bool:
	return _mb(MOUSE_BUTTON_LEFT) or _k(KEY_SPACE) or autoplay

func next_target_preview():
	var s_: BShip = pl["ship"]
	var list: Array = []
	for e in enemies:
		if not e.dead and s_.pos.distance_squared_to(e.pos) < 3.6e7:
			list.append(e)
	if list.is_empty():
		return null
	list.sort_custom(func(a, b): return s_.pos.distance_squared_to(a.pos) < s_.pos.distance_squared_to(b.pos))
	return list[(list.find(pl["target"]) + 1) % list.size()]

func _make_cam_hud() -> void:
	cam = Camera3D.new()
	cam.far = 80000.0
	cam.near = 1.0
	cam.fov = 70.0
	add_child(cam)
	var pl_ := CanvasLayer.new()   # 後製層：在 HUD／介面之下（layer 0）
	pl_.layer = 0
	add_child(pl_)
	post_rect = ColorRect.new()
	post_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_mat = ShaderMaterial.new()
	post_mat.shader = load("res://shaders/post.gdshader")
	post_rect.material = post_mat
	pl_.add_child(post_rect)
	var layer := CanvasLayer.new()
	add_child(layer)
	bhud = load("res://scripts/battle_hud.gd").new()
	bhud.battle = self
	bhud.set_anchors_preset(Control.PRESET_FULL_RECT)
	bhud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(bhud)


# ───────────── 音效（取樣檔與網頁版相同，由 tools-src/audio/build_sfx.py 合成） ─────────────
func _make_audio() -> void:
	for nm in ["blaster", "enemy_blaster", "cannon", "explosion_small", "explosion_med", "explosion_big", "hit_hull", "shield_hit", "flyby", "missile_launch", "breath", "creak", "near_miss", "steam", "step", "switch", "ui", "swarm_die"]:
		var arr: Array = []
		for i in range(1, 11):   # 爆炸各 10 種；其他音效較少，不存在的編號自動略過
			var path := "res://assets/sfx/%s_%d.mp3" % [nm, i]
			if ResourceLoader.exists(path):
				arr.append(load(path))
		sfx[nm] = arr
	for nm in ["lance", "lock_acquired", "lock_tick", "respawn", "alarm", "afterburner", "beam_fire", "hit_tick", "blastdoor", "boot", "canopy", "catapult", "charge", "clamp", "decomp", "dock", "drone", "eng_ab", "eng_idle", "eng_thrust", "glass_crack", "hangar_amb", "harness", "klaxon", "lift", "railout", "tool", "swarm_loop", "swarm_hatch", "king_roar", "king_hurt", "king_charge"]:
		var path2 := "res://assets/sfx/%s.mp3" % nm
		if ResourceLoader.exists(path2):
			sfx[nm] = [load(path2)]
	for i in range(SFX3D_N):
		var pl3 := AudioStreamPlayer3D.new()
		pl3.max_distance = 9000.0
		pl3.unit_size = 300.0
		pl3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		pl3.attenuation_filter_cutoff_hz = 4200.0   # Build 29：越遠越悶（距離低通）
		pl3.attenuation_filter_db = -18.0
		add_child(pl3)
		sfx_pool.append(pl3)
	_setup_buses()
	for pp_ in sfx_pool:
		(pp_ as AudioStreamPlayer3D).bus = "SFX"
	for i in range(SFX2D_N):   # 2D 音效小池：輪流使用，不再每次 new／free
		var p2d := AudioStreamPlayer.new()
		p2d.bus = "SFX"
		add_child(p2d)
		sfx2d_pool.append(p2d)
	_make_hums()
	var ms = load("res://assets/sfx/bgm.mp3")
	if ms != null:
		ms.loop = true
		bgm = AudioStreamPlayer.new()
		bgm.stream = ms
		bgm.volume_db = -11.0
		bgm.bus = "Music"
		add_child(bgm)
		bgm.play()
	if voice_player != null:
		voice_player.bus = "Voice"

# 音訊匯流排（Build 28）：Music／SFX／Voice → Master（限幅器）。語音播放時壓低音樂與音效（_audio_tick）。
const SFX2D_N := 8
const SFX3D_N := 160   # 同時 3D 音源數（原 28）
const DUCK_MUSIC_DB := 0.0   # 使用者要求：語音出現時不壓低音樂與音效（語音音質普通，混戰聲能掩蓋）；要恢復就改成 8.0／4.0
const DUCK_SFX_DB := 0.0
const SFX_PRIO := {"capital_death": 6, "beam_fire": 5, "lance": 6, "explosion_big": 5, "explosion_med": 4, "missile_launch": 3, "explosion_small": 3, "cannon": 3,
	"shield_hit": 2, "hit_hull": 2, "flyby": 2, "alarm": 4, "blaster": 1, "enemy_blaster": 1}
var sfx2d_pool: Array = []
var sfx2d_i := 0
var cp_lp: AudioEffectLowPassFilter
var cp_cut := 20500.0
var hum: AudioStreamPlayer
var hum_pb: AudioStreamGeneratorPlayback
var hum_lp := 0.0
var hum_ph := 0.0
var fov_k := 0.0
var muzzle: OmniLight3D
var duck := 0.0   # 0~1，語音播放時平滑升到 1

func _setup_buses() -> void:
	for nm in ["Music", "SFX", "Voice"]:
		if AudioServer.get_bus_index(nm) < 0:
			AudioServer.add_bus()
			var ix := AudioServer.bus_count - 1
			AudioServer.set_bus_name(ix, nm)
			AudioServer.set_bus_send(ix, "Master")
	var si_ := AudioServer.get_bus_index("SFX")
	if si_ >= 0 and AudioServer.get_bus_effect_count(si_) == 0:
		cp_lp = AudioEffectLowPassFilter.new()
		cp_lp.cutoff_hz = 20500.0
		AudioServer.add_bus_effect(si_, cp_lp)
		var ls := AudioEffectLowShelfFilter.new()   # Build 49：整體低頻約 -4.5 dB
		ls.cutoff_hz = 150.0
		ls.gain = 0.6
		AudioServer.add_bus_effect(si_, ls)
	_make_engine_hum()
	var lim: AudioEffect = null
	if ClassDB.class_exists("AudioEffectHardLimiter"):
		lim = ClassDB.instantiate("AudioEffectHardLimiter") as AudioEffect
		lim.set("pre_gain_db", 0.0)
		lim.set("ceiling_db", -0.3)
	else:
		lim = AudioEffectLimiter.new()
	if AudioServer.get_bus_effect_count(0) == 0:
		AudioServer.add_bus_effect(0, lim)

const HUM_RATE := 22050.0

func _make_engine_hum() -> void:   # Build 29：程序式引擎低頻轟鳴（濾波噪音＋低頻正弦），音量／音高隨油門與加速變化
	var gen := AudioStreamGenerator.new()
	gen.mix_rate = HUM_RATE
	gen.buffer_length = 0.25
	hum = AudioStreamPlayer.new()
	hum.stream = gen
	hum.bus = "SFX"
	hum.volume_db = -14.0
	add_child(hum)
	hum.play()
	hum_pb = hum.get_stream_playback() as AudioStreamGeneratorPlayback

func _hum_fill(dt: float) -> void:
	if hum_pb == null:
		return
	var on: bool = role == "pilot" and doom == 0 and not pl.is_empty() and not bool(pl.get("dead", false)) and not bpaused
	var thr: float = float(pl["thr"]) if on else 0.0
	var boost: bool = on and bool(pl["boost"])
	var amp: float = (0.0 if not on else 0.027 + 0.1 * thr + (0.09 if boost else 0.0))
	var k: float = 0.015 + 0.05 * thr + (0.05 if boost else 0.0)
	var f0: float = 34.0 + 46.0 * thr + (24.0 if boost else 0.0)
	var n: int = mini(hum_pb.get_frames_available(), int(HUM_RATE * minf(dt, 0.1)) + 8)
	for i in range(n):
		hum_lp += (randf() * 2.0 - 1.0 - hum_lp) * k
		hum_ph += f0 / HUM_RATE
		var v: float = (hum_lp * 1.6 + sin(hum_ph * TAU) * 0.5) * amp
		hum_pb.push_frame(Vector2(v, v))

# 大艦航行的低鳴：離鏡頭最近的 3 艘各掛一條循環音源；大艦音高低，接近／遠離時有都卜勒（同網頁版 fpv-audio hum）
var hums: Array = []   # [{p: AudioStreamPlayer3D, ship, d}]
var hum_t := 0.0

func _make_hums() -> void:
	var st := load("res://assets/sfx/hum_capital.mp3") as AudioStreamMP3
	if st == null:
		return
	st.loop = true
	st.loop_offset = 0.4   # 檔尾重複了開頭 0.4 秒
	for i in 3:
		var p := AudioStreamPlayer3D.new()
		p.stream = st
		p.bus = "SFX"
		p.max_distance = 16000.0
		p.volume_db = -60.0
		add_child(p)
		hums.append({"p": p, "ship": null, "d": 0.0})

func _hum_ships(dt: float) -> void:
	hum_t += dt
	if hums.is_empty() or hum_t < 0.1:
		return
	var step := hum_t
	hum_t = 0.0
	var near: Array = []
	if started and not bpaused and not ended:
		for list in [bigs()]:
			for s in list:
				if s.dead or float(s.d["hp"]) <= 1000.0:
					continue
				var d: float = cam.global_position.distance_to(s.pos)
				var ref := clampf(s.rad * 2.2, 350.0, 4200.0)
				if d < ref * 6.0:
					near.append([d / ref, s, d])
	near.sort_custom(func(a, b): return a[0] < b[0])
	near = near.slice(0, 3)
	var want: Array = near.map(func(n): return n[1])
	for h in hums:
		if h["ship"] != null and not want.has(h["ship"]):
			h["ship"] = null
	for n in near:
		var s: BShip = n[1]
		var h: Variant = null
		for x in hums:
			if x["ship"] == s:
				h = x
		if h == null:
			for x in hums:
				if x["ship"] == null:
					h = x
					break
		if h == null:
			continue
		var p := h["p"] as AudioStreamPlayer3D
		if h["ship"] != s:
			h["ship"] = s
			h["d"] = n[2]
			p.unit_size = clampf(s.rad * 2.2, 350.0, 4200.0)
			p.play(randf_range(0.4, 9.0))
		var closing := clampf((float(h["d"]) - float(n[2])) / maxf(step, 0.05), -600.0, 600.0)
		h["d"] = n[2]
		p.global_position = s.pos
		var base := 0.72 if s.rad > 600.0 else (0.95 if s.rad > 180.0 else 1.2)
		p.pitch_scale = lerpf(p.pitch_scale, base * (1.0 + closing / 1700.0), 0.4)
		p.volume_db = lerpf(p.volume_db, sfx_db - 10.0, 0.3)
	for h in hums:
		if h["ship"] == null:
			var p2 := h["p"] as AudioStreamPlayer3D
			p2.volume_db = lerpf(p2.volume_db, -60.0, 0.25)
			if p2.playing and p2.volume_db < -50.0:
				p2.stop()

func _audio_tick(dt: float) -> void:
	_hum_ships(dt)
	var talking: bool = voice_player != null and voice_player.playing
	if theme_p != null and theme_p.playing:   # 字幕等語音真的講完才退場；劇情台詞響起時只壓低、不切斷
		theme_p.volume_db = move_toward(theme_p.volume_db, theme_db - (9.0 if talking else 0.0), dt * 40.0)
		theme_row["life"] = maxf(float(theme_row["life"]), Time.get_ticks_msec() / 1000.0 - float(theme_row["t"]) + 2.5)
	duck = move_toward(duck, 1.0 if talking else 0.0, dt / (0.2 if talking else 0.6))
	_hum_fill(dt)
	if cp_lp != null:   # 駕駛艙視點：外部音效悶一些（自己的武器／引擎仍是 2D 聲，同樣走 SFX 匯流排但感覺像艙內回音）
		var want := 7500.0 if (cam_mode == 1 and role == "pilot") else 20500.0
		if death.on and death.hush > 0.0:   # 失壓後外面幾乎沒有聲音
			want = 700.0 if death.hush < 2.0 else 260.0
		cp_cut = lerpf(cp_cut, want, 1.0 - exp(-dt * 6.0))
		cp_lp.cutoff_hz = cp_cut
	var mi := AudioServer.get_bus_index("Music")
	var si := AudioServer.get_bus_index("SFX")
	if mi >= 0:
		AudioServer.set_bus_volume_db(mi, -DUCK_MUSIC_DB * duck)
	if si >= 0:
		AudioServer.set_bus_volume_db(si, -DUCK_SFX_DB * duck)

# 播放音效：pos 為空＝非空間音效（玩家自己的聲音）；rate_gap＝同名音效最短間隔（秒）
var sfx_var := {}

func sfx_play(nm: String, pos: Variant = null, vol_db: float = 0.0, rate_gap: float = 0.0, unit: float = 300.0) -> void:
	if not sfx.has(nm) or (sfx[nm] as Array).is_empty():
		return
	if rate_gap > 0.0:
		if gt - float(sfx_last.get(nm, -9.0)) < rate_gap:
			return
		sfx_last[nm] = gt
	var bank: Array = sfx[nm]
	var vi := randi() % bank.size()
	if bank.size() > 1 and vi == int(sfx_var.get(nm, -1)):   # 避開上一次用過的變化版
		vi = (vi + 1) % bank.size()
	sfx_var[nm] = vi
	var st: AudioStream = bank[vi]
	vol_db += sfx_db
	if pos == null:
		if sfx2d_pool.is_empty():
			return
		var p2 := sfx2d_pool[sfx2d_i % sfx2d_pool.size()] as AudioStreamPlayer
		for k in range(sfx2d_pool.size()):   # 先找閒置的，找不到才搶最舊的
			var c := sfx2d_pool[(sfx2d_i + k) % sfx2d_pool.size()] as AudioStreamPlayer
			if not c.playing:
				p2 = c
				break
		sfx2d_i += 1
		p2.stream = st
		p2.volume_db = vol_db
		p2.play()
		return
	# 3D：分數＝重要性×1000 −與鏡頭的距離；池滿時搶走分數最低且低於新音效的那個，不再直接丟掉新音效
	var base_nm := nm.rstrip("_123")
	var score: float = float(SFX_PRIO.get(base_nm, 2)) * 1000.0 - (pos as Vector3).distance_to(cam.global_position)
	var victim: AudioStreamPlayer3D = null
	var worst := INF
	for p in sfx_pool:
		var pp := p as AudioStreamPlayer3D
		if not pp.playing:
			victim = pp
			break
		var sc: float = float(pp.get_meta("score", 0.0))
		if sc < worst:
			worst = sc
			victim = pp
	if victim == null or (victim.playing and worst >= score):
		return
	victim.stream = st
	var boom: bool = base_nm.begins_with("explosion") or nm == "capital_death"   # Build 48：爆炸保留高頻與音高變化，才分得出十種
	victim.attenuation_filter_cutoff_hz = 11000.0 if boom else 4200.0
	victim.attenuation_filter_db = -9.0 if boom else -18.0
	victim.volume_db = vol_db
	victim.unit_size = unit
	victim.pitch_scale = randf_range(0.9, 1.1) if boom else randf_range(0.93, 1.07)
	victim.global_position = pos
	victim.set_meta("score", score)
	victim.play()

## 爆炸聲（Build 50，同網頁 v3 build 51）：親手擊毀的一定播、立刻播、最大聲；其他依到耳音量取捨，同一瞬間只留最大聲的
var _boom_t := -9.0
var _boom_g := 0.0
func boom_sfx(pos: Vector3, size: float, mine: bool = false) -> void:
	var nm := "explosion_small" if size < 2.0 else ("explosion_med" if size < 8.0 else "explosion_big")
	if mine:
		sfx_play("explosion_med" if nm == "explosion_small" and randf() < 0.6 else nm, null, 1.0)
		if nm == "explosion_big":
			fxc.later(randf_range(0.45, 0.75), func(): sfx_play("explosion_med", null, -3.0))
		return
	var ref := 520.0 if size < 2.0 else (1000.0 if size < 8.0 else 2400.0)
	var g := (1.6 if size >= 8.0 else 1.2) / (1.0 + pow(pos.distance_to(cam.global_position) / ref, 1.15))
	if g < 0.09 or (gt - _boom_t < 0.16 and g < _boom_g * 1.3):
		return
	_boom_t = gt
	_boom_g = g
	sfx_play(nm, pos, 1.0, 0.0, ref)

# ───────────── 小工具 ─────────────
func rr(a: float, b: float) -> float:
	return randf_range(a, b)

func say(en: String, zh: String, warn: bool = false) -> void:
	log_lines.append({"t": gt, "text": en + "  ·  " + zh, "en": en, "zh": zh, "warn": warn})
	if log_lines.size() > 6:
		log_lines.pop_front()

func note(text: String, k := 0) -> void:   # k：0 一般、1 完成、2 注意（畫法在 combat_hud.gd 的 card）
	hud_note_k = k
	hud_note_text = UIText.t(text, lang)
	hud_note_t = gt

func fwd_of(s: BShip) -> Vector3:
	if s.is_player:
		return Basis(s.q).z
	var cp := cos(s.p)
	return Vector3(sin(s.h) * cp, sin(s.p), cos(s.h) * cp)

func basis_of(s: BShip) -> Basis:
	if s.is_player:
		return Basis(s.q)
	var cy := cos(s.h)
	var sn := sin(s.h)
	var cp := cos(s.p)
	var sp := sin(s.p)
	var c0 := Vector3(cy, 0.0, -sn)
	var c1 := Vector3(-sn * sp, cp, -cy * sp)
	var c2 := Vector3(sn * cp, sp, cy * cp)
	if s.roll != 0.0:
		var cr := cos(s.roll)
		var sr := sin(s.roll)
		var a := c0 * cr + c1 * sr
		c1 = -c0 * sr + c1 * cr
		c0 = a
	return Basis(c0, c1, c2)

func _callsign(kind: String, id: int) -> String:
	if is_fg(kind):
		var cs: Array = data["CS_FIGHTER"]
		return "%s %d-%d" % [cs[randi() % cs.size()], 1 + randi() % 9, 1 + randi() % 6]
	if kind == "hss":
		return "HSS Command"
	if kind == "moon":
		return "Screwllum Star"
	if kind == "awacs":
		return "IPC SID-%d" % (1 + id % 9)
	var sh: Array = data["CS_SHIP"]
	return "%s-%02d" % [sh[randi() % sh.size()], 1 + randi() % 98]

# 無線電：友軍的鎖定／追擊／中彈／最後通訊／擊落台詞（只在玩家附近、有冷卻；ja／ko 沒有翻譯，顯示英文）
func radio_say(u: BShip, cat: String, force: bool = false) -> void:
	if not started or doom > 0 or role != "pilot" or pl.is_empty() or pl["dead"] or not data.has("RADIO"):
		return
	var dist: float = u.pos.distance_to((pl["ship"] as BShip).pos)
	if not force and dist > (7000.0 if u.d["cls"] == "fgt" else 9000.0):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if not force:
		if now < radio_gate:
			return
		if radio_last.has(u.id) and now - float(radio_last[u.id]) < 6.0:
			return
		if (cat == "lock" or cat == "pursue" or cat == "kill") and randf() > 0.35:
			return
	radio_last[u.id] = now
	if _theme_line(u, cat, dist):
		radio_gate = now + 3.0
		return
	radio_gate = now + 0.9
	if not (data["RADIO"] as Dictionary).has(cat) or (now < gen_next and not force):   # 通用句只填空檔：至少隔 5 秒，同一句 60 秒內不重複
		return
	var arr: Array = data["RADIO"][cat]
	var ok: Array[int] = []   # 蟲群任務只用不提「敵機」的通用句
	for k in arr.size():
		if (game_mode != "swarm" or str(arr[k][4]) == "w") and now - float(sw_said.get(cat + str(k), -999.0)) > 60.0:
			ok.append(k)
	if ok.is_empty():
		return
	var li: int = ok.pick_random()
	sw_said[cat + str(li)] = now
	gen_next = now + randf_range(5.0, 8.0)
	var line: Array = arr[li]
	radio_lines.append({"t": now, "cs": ("✕ " if cat == "final" else "") + u.cs, "text": str(line[maxi(["en", "zh", "ja", "ko"].find(lang), 0)]), "cat": cat, "life": 11.0 if cat == "final" else 8.0})
	_vox_say(u, cat, li, dist)
	_radio_trim()

# ── 主題台詞（Build 106，使用者 2026-12-31 提供）：蟲群一套、鐵墓篇（故事、自由、會戰）一套，各分存護（公司）與仙舟（雲騎）。
# 句子長，語音有空才說；每類洗牌輪流，不會一直重複同一句。標記：m＝要有螺絲星、t＝要有已現身的鐵墓、s＝大艦也能說
const THEME_F := {"ifgt": "ipc", "ipc": "ipc", "fgt": "xz", "cruis": "xz", "frig": "xz", "xzd": "xz"}
var sw_bag := {}
var sw_said := {}
var sw_next := 0.0
var rally_next := 0.0
var gen_next := 0.0
var theme_busy := 0.0
var ship_talk_t := 30.0
func _line_ok(tag: String, big: bool) -> bool:
	if big and not tag.contains("s"):
		return false
	if tag.contains("m") and (moon_ship == null or moon_ship.dead):
		return false
	return not tag.contains("t") or (tomb_on and (revealed or game_mode == "free"))
func _cue_soon(sec: float) -> bool:   # 故事模式：劇情台詞快來了就不開口
	if game_mode != "script":
		return false
	for c in cues_now():
		var dt := float(c["t"]) - gt
		if str(c["voice"]) != "" and dt > -0.5 and dt < sec:
			return true
	return false
func _theme_line(u: BShip, cat: String, dist: float) -> bool:
	if not THEME_F.has(u.kind):
		return false
	var now := Time.get_ticks_msec() / 1000.0
	var must := cat == "launch"
	var story_talk := voice_player != null and voice_player.playing
	if theme_p != null and theme_p.playing:   # 上一句還沒講完
		return false
	if not must:
		if now < sw_next or story_talk:
			return false
		if vox_gen and vox_p != null and vox_p.playing:   # 等通用句講完；太空站管制可以重疊
			return false
	if _cue_soon(6.0):
		return false
	var f: String = THEME_F[u.kind]
	var big := not is_fg(u.kind)
	var c: String = {"lock": "fight", "pursue": "fight", "kill": "fight"}.get(cat, cat)
	var st := "swarm" if game_mode == "swarm" else "tomb"
	var L: Dictionary = data["RADIO"]["theme"][st][f]
	if c == "fight" and king != null and not king.dead and L.has("king") and (big or randf() < .4):
		c = "king"
	var arr: Array = L[c]
	var key := st + f + c
	var bag: Array = sw_bag.get_or_add(key + ("B" if big else ""), [])
	var i := -1
	for pass_n in 2:
		for k in bag.size():
			if _line_ok(str(arr[bag[k]][4]), big) and (must or now - float(sw_said.get(key + str(bag[k]), -999.0)) > 90.0):   # 同一句 90 秒內不重複
				i = bag[k]
				bag.remove_at(k)
				break
		if i >= 0 or pass_n == 1:
			break
		bag.clear()
		bag.append_array(range(arr.size()))
		bag.shuffle()
	if i < 0:
		return false
	var line: Array = arr[i]
	var dur := 2.0 + str(line[1]).length() * 0.2
	var snd: AudioStream = null
	if vox_on and vox_lang() != "off" and not story_talk:
		var path := "res://assets/voice/radio/%s/%s_%s_%s%d_%d.mp3" % [vox_lang(), "sw" if st == "swarm" else "tb", f, c, i, u.id % 2]
		if ResourceLoader.exists(path):
			snd = load(path)
			dur = snd.get_length()
	if _cue_soon(dur):   # 講不完就留到下次，不和劇情台詞撞在一起
		bag.append(i)
		return false
	sw_said[key + str(i)] = now
	var row := {"t": now, "cs": ("✕ " if c == "final" else "") + u.cs, "text": str(line[maxi(["en", "zh", "ja", "ko"].find(lang), 0)]), "cat": "final" if c == "final" else ("hit" if c == "hit" else "lock"), "life": maxf(9.0, dur + 2.5), "hold": true}
	if snd != null:
		if theme_p == null:
			theme_p = AudioStreamPlayer.new()
			theme_p.bus = "Voice"
			add_child(theme_p)
		if vox_gen and vox_p != null and vox_p.playing:
			vox_p.stop()
		theme_row = row
		theme_db = -2.0 * clampf(dist / 9000.0, 0.0, 1.0)
		theme_p.stream = snd
		theme_p.volume_db = theme_db
		theme_p.play()
		theme_busy = now + dur
		vox_next = now + dur + randf_range(2.5, 5.0)
		if c == "final":
			vox_final = now + dur + randf_range(6.0, 10.0)
	sw_next = now + dur + randf_range(4.0, 9.0)
	radio_lines.append(row)
	_radio_trim()
	return true

## 出擊詞：開場與增援時由玩家附近的僚機（三次有一次是大艦）喊，兩個陣營輪流，至少隔 40 秒
var sw_side := randi() % 2
func theme_rally(delay: float) -> void:
	fxc.later(delay, func():
		if not started or doom > 0 or role != "pilot" or pl.is_empty() or pl["dead"] or result != "" or gt < rally_next or (game_mode == "script" and not revealed):
			return
		if (theme_p != null and theme_p.playing) or (voice_player != null and voice_player.playing) or _cue_soon(6.0):
			theme_rally(3.0)
			return
		rally_next = gt + 40.0
		sw_side = 1 - sw_side
		var best := _talker(["ipc", "xz"][sw_side], randf() < .33)
		if best != null:
			_theme_line(best, "launch", best.pos.distance_to((pl["ship"] as BShip).pos)))

func _talker(f: String, big: bool) -> BShip:   # 離玩家最近、能說話的僚機或友艦
	var best: BShip = null
	var bd := 1e18
	for a in allies:
		if a.dead or a.is_player or a.hidden or THEME_F.get(a.kind, "") != f or is_fg(a.kind) == big:
			continue
		var d2: float = a.pos.distance_squared_to((pl["ship"] as BShip).pos)
		if d2 < bd:
			bd = d2
			best = a
	return best

func _ship_talk() -> void:   # 友艦平常也會開口（原本只有中彈與沉沒）
	if gt < ship_talk_t or not started or role != "pilot" or pl.is_empty():
		return
	ship_talk_t = gt + randf_range(18.0, 32.0)
	var a := _talker(["ipc", "xz"][randi() % 2], true)
	if a != null:
		radio_say(a, "fight")

# ── 僚機無線電語音（Build 50；網頁 v3 build 55 的情感演出，Qwen3-TTS）──
var vox_on := true
var vox_p: AudioStreamPlayer
var vox_gen := false              # vox_p 現在念的是通用句（不是太空站管制）
var theme_p: AudioStreamPlayer   # 主題台詞專用（build 107）：與太空站管制同級，可重疊、不會被切斷
var theme_db := 0.0
var theme_row := {}
var vox_next := 0.0
var vox_final := 0.0
var vox_last: Array[String] = []
func vox_lang() -> String:
	return lang if voice_sel == "follow" else voice_sel
func _vox_play(nm: String, db: float) -> bool:
	if vox_p == null:
		vox_p = AudioStreamPlayer.new()
		vox_p.bus = "Voice"
		add_child(vox_p)
	var path := "res://assets/voice/radio/%s/%s.mp3" % [vox_lang(), nm]
	if not ResourceLoader.exists(path):
		return false
	vox_p.stream = load(path)
	vox_p.volume_db = db
	vox_p.play()
	return true
## 陣亡句可以打斷一般通話，但至少隔 11 秒；劇情台詞播放時不插話；最近 8 句不重複
func _vox_say(u: BShip, cat: String, i: int, dist: float) -> void:
	if not vox_on or vox_lang() == "off" or (voice_player != null and voice_player.playing):
		return
	var now := Time.get_ticks_msec() / 1000.0
	var fin := cat == "final"
	if now < theme_busy:
		return
	if (now < vox_final or now < vox_next - 5.0) if fin else now < vox_next:
		return
	var key := cat + str(i)
	if key in vox_last:
		return
	if not _vox_play("%s_%d" % [key, u.id % 5], (-1.0 if fin else (-2.0 if cat == "hit" else -3.0)) - 4.0 * clampf(dist / 9000.0, 0.0, 1.0)):
		return
	vox_gen = true
	vox_last.append(key)
	if vox_last.size() > 8:
		vox_last.pop_front()
	vox_next = now + (7.4 if fin else 2.6) + randf_range(2.8, 6.0)
	if fin:
		vox_final = now + randf_range(11.0, 16.0)
func vox_control(k: String) -> void:   # 太空站管制
	if vox_on and vox_lang() != "off" and not (voice_player != null and voice_player.playing):
		_vox_play("ctrl_" + k, 0.0)
		vox_gen = false
		vox_next = maxf(vox_next, Time.get_ticks_msec() / 1000.0 + 4.5)

func mk_ship(kind: String, pos: Vector3, h: float = 0.0, k: float = 1.0) -> BShip:
	var d: Dictionary = DEF[kind]
	var s := BShip.new()
	s.kind = kind
	s.d = d
	s.side = int(d["side"])
	s.hp = float(d["hp"])
	s.hp_max = s.hp
	s.pos = pos
	s.home = pos
	s.h = h
	s.k = k
	s.rad = float(d["rad"]) * k
	s.cd = randf() * float(d.get("cd", 1.0))
	s.sh = float(d.get("shield", 0.0))
	s.sh_max = s.sh
	ship_n += 1
	spawn_n += 1
	s.id = ship_n
	s.cs = _callsign(kind, s.id)
	if s.side == 0:
		allies.append(s)
	else:
		enemies.append(s)
	return s

func ring_pos(r: float, az: float, pitch: float) -> Vector3:
	return TOMB_POS + Vector3(r * cos(pitch) * sin(az), r * sin(pitch), r * cos(pitch) * cos(az))

func face_tomb(s: BShip) -> void:
	var d := TOMB_POS - s.pos
	s.h = atan2(d.x, d.z)
	s.p = atan2(d.y, Vector2(d.x, d.z).length())

func is_fg(kind: String) -> bool:   # 聯軍戰機（星槎 fgt／IPC 戰機 ifgt）
	return kind == "fgt" or kind == "ifgt"

func mk_fighter(kind: String, pos: Vector3, h: float = 0.0) -> BShip:
	var s := mk_ship(kind, pos, h)
	s.spd = float(s.d["spd"]) * rr(0.85, 1.1)
	if kind == "fly":
		s.hp = s.d["hp"] * enemy_hp
		s.hp_max = s.hp
	s.vel = fwd_of(s) * s.spd
	return s

func mk_ring(kind: String, r: float, az: float, pitch: float, k: float = 1.0) -> BShip:
	var pos := ring_pos(r, az, pitch)
	var s: BShip = mk_fighter(kind, pos, 0.0) if is_fg(kind) else mk_ship(kind, pos, 0.0, k)
	face_tomb(s)
	if is_fg(kind):
		s.vel = fwd_of(s) * s.spd
	s.home = s.pos
	return s

# ───────────── 開局編成 ─────────────
func fsc() -> int:
	return clampi(int(opt.get("fleet_scale", 2)), 1, 4)

## Build 69：會戰 3x 以上，敵軍照倍率全額出動（與網頁 v2 相同），改由空間站的耐久跟著倍率提高
func hss_k() -> float:
	return 1.0 + maxf(0.0, fsc() - 2.0) * 0.8 if clashy() else 1.0

func _init_world() -> void:
	_apply_vg()
	var S := fsc()
	mk_ring("hss", 8200.0, 0.0, 0.05)
	mk_ring("xzd", 8900.0, 0.4, -0.06)
	moon_ship = null
	if game_mode != "swarm":   # 蟲群關卡不放螺絲星（使用者 2026-12-31 指定）
		moon_ship = mk_ring("moon", 14000.0, -0.95, 0.08)   # Build 40：整個戰場只有一顆星球級母艦（原本三顆小月球合併）
	for i in range(14 * S):
		mk_ring("ipc" if i % 2 == 1 else "cruis", rr(5800, 8400), -SIDE_AZ + (i + 0.5) * (2.0 * SIDE_AZ / (14.0 * S)) + rr(-0.1, 0.1), rr(-0.7, 0.7))
	for i in range(24 * S):
		mk_ring("frig", rr(5400, 8600), rr(-SIDE_AZ, SIDE_AZ), rr(-0.75, 0.75))
	var caps: Array = []
	for a in allies:
		if a.d["hp"] > 1000.0:
			caps.append(a)
	var hosts: Array = []
	for a in allies:
		if a.kind == "cruis" or a.kind == "ipc":
			hosts.append(a)
	if hosts.is_empty():
		hosts = caps
	for i in range(30 * S):
		var c: BShip = hosts[i % hosts.size()]
		var f := mk_fighter("ifgt" if c.kind == "ipc" else "fgt", c.pos + Vector3(rr(-700, 700), rr(-500, 500), rr(-700, 700)))
		face_tomb(f)
		f.vel = fwd_of(f) * f.spd
	mk_ring("awacs", 10800.0, 0.1, 0.15)
	# 玩家的戰機：HSS 旁
	var o := mk_ring("fgt", 7400.0, 0.25, 0.05)
	o.thr = 0.5
	o.is_orig = true
	_seize(o)
	for a in allies:
		if a.kind == "hss":
			hss_at = a.pos
	if game_mode == "swarm":
		_swarm_begin()
		return
	for i in range(2):
		_spawn_wave()
	next_wave = gt + 28.0
	theme_rally(9.0)
	if game_mode == "free":
		say("Welcome aboard. The fleet is engaging the Antimatter Legion.", "歡迎上艦。艦隊正與反物質軍團交火。")
	elif game_mode == "clash":
		_spawn_wave()
		next_wave = gt + 40.0
		say("Fleet clash — destroy the Antimatter Legion fleet. Protect the HSS.", "艦隊會戰——殲滅反物質軍團艦隊，保護黑塔空間站。")

func _seize(s: BShip) -> void:
	pl = {"ship": s, "orig": s, "pos": s.pos, "vel": fwd_of(s) * 60.0, "w": Vector3.ZERO, "thr": 0.45, "boost": false, "energy": 100.0, "heat": 100.0,
		"shield": 300.0, "shield_max": 300.0, "hull": 400.0, "hull_max": 400.0, "missiles": 8, "last_hit": -99.0, "assist": true, "invert": bool(opt.get("invert_y", false)),
		"target": null, "suggest": null, "fire_cd": 0.0, "msl_cd": 0.0, "sup_cd": 0.0, "dead": false, "respawn": 0.0, "need_supply": false, "res_t": 0.0, "kills": 0}
	var f := fwd_of_hp(s)
	s.is_player = true
	s.q = Quaternion(Basis.looking_at(-f, Vector3.UP))   # looking_at 讓 -Z 對準參數，所以傳 -f，基底的 +Z 就朝向 f
	pl["vel"] = f * 60.0
	s.vel = pl["vel"]
	cam_pos_s = s.pos - f * 30.0

func fwd_of_hp(s: BShip) -> Vector3:
	var cp := cos(s.p)
	return Vector3(sin(s.h) * cp, sin(s.p), cos(s.h) * cp)

func _spawn_player(at_hss: bool) -> void:
	if at_hss and launch != null and launch.allowed() and launch.begin(int(opt.get("launch", 0)) == 0 and launch.count == 0 and game_mode != "script"):
		return
	var hss: BShip = null
	for a in allies:
		if a.kind == "hss" and not a.dead:
			hss = a
	var pos: Vector3
	if at_hss and hss != null:
		var away := (hss.pos - TOMB_POS).normalized()
		pos = hss.pos + away * 760.0 + Vector3(rr(-200, 200), rr(-100, 100), rr(-200, 200))
	else:
		pos = ring_pos(7400.0, 0.25, 0.05)
	var s := mk_ship("fgt", pos)
	s.spd = 100.0
	face_tomb(s)
	_seize(s)
	if pl["orig"] == null or (pl["orig"] as BShip).dead:
		pl["orig"] = s
		s.is_orig = true
	if deaths > 0:
		note("REDEPLOYED")
		sfx_play("respawn", null, -3.0)

func _spawn_wave() -> void:
	wave += 1
	var w := wave
	var S := fsc()
	var free := game_mode == "free"
	var cm := 1.5 if game_mode == "clash" else 1.0
	var n_w := roundi(roundf((mini(2 + w / 2, 8) + (mini(4, w / 3) if free else 0)) * (1.0 + (S - 1) * 0.8)) * cm)
	var n_f := roundi((mini(14 + w * 4, 70) + (mini(30, w * 2) if free else 0)) * S * cm)
	var live := 0
	for e in enemies:
		if e.kind == "whale" and not e.dead:
			live += 1
	var live_f := enemies.size() - live
	# 敵軍均勻分布在鐵墓與聯軍陣線之間的整個正面空間（Halton 低差異點，不會擠成一團）
	var off := randi() % 1000
	var face := hss_at if hss_at != Vector3.ZERO else TOMB_POS + Vector3(0, 0, 8200)
	var spot := func(i: int, r0: float, r1: float) -> Array:
		var q := ring_pos(r0 + (r1 - r0) * halton(off + i, 5), -1.2 + 2.4 * halton(off + i, 2), -0.85 + 1.7 * halton(off + i, 3))
		return [q, atan2(face.x - q.x, face.z - q.z)]
	for i in range(n_w):
		if float(live + i) >= (22.0 if free else 16.0) * (1.0 + (S - 1) * 0.8) * cm:
			break
		var q: Array = spot.call(i, 3400.0, 7600.0)
		var k := rr(0.8, 1.5)
		var qp: Vector3 = q[0]
		_void_in(qp, true, func():
			var s2 := mk_ship("whale", qp, q[1], k)
			s2.hp = s2.d["hp"] * k * enemy_hp
			s2.hp_max = s2.hp)
	for i in range(n_f):
		if live_f + i >= (140 if free else 110) * S * cm:
			break
		var q2: Array = spot.call(i + 500, 3200.0, 7800.0)
		var q2p: Vector3 = q2[0]
		_void_in(q2p, false, func(): mk_fighter("fly", q2p, q2[1]))
	if w > 2:
		theme_rally(3.0)
	if revealed or game_mode == "free":
		say("Antimatter Legion wave %d emerging from the Irontomb" % w, "反物質軍團第 %d 波自鐵墓外圍湧出" % w, true)

## 遠景艦隊（Build 51，只在會戰）：由顯示卡計算飛行，CPU 只負責偶爾在那邊放光束與爆炸
var bg_n := 0
var bg_fx_t := 0.0
func setup_backdrop(level: int) -> void:   # 0 關、1 約 700 艘、2 約 2600、3 約 7000
	if vg == null or not vg.ok:
		return
	vg.bg.clear()
	bg_n = 0
	if level <= 0 or not clashy():
		return
	vg.bg_area = Vector4(1500.0, 1200.0, -30000.0, 13000.0)
	var m: Array = [[], [90, 36, 24, 60, 220, 270], [260, 110, 80, 190, 900, 1060], [620, 260, 200, 460, 2500, 2960]][clampi(level, 0, 3)]
	var add := func(kind: String, n: int, mode: int, spd: float, side: float) -> void:
		var f: Dictionary = fleets[kind]
		var c: Vector3 = f["center"]
		vg.bg.append({"kind": kind, "count": n, "mode": mode, "seed": float(vg.bg.size()) * 3.7 + 1.0, "spd": spd, "side": side, "groups": 14.0, "mdl": Vector4(c.x, c.y, c.z, f["sc"])})
		bg_n += n
	add.call("frig", m[0], 1, 22.0, 1.0)
	add.call("cruis", m[1], 1, 16.0, 1.0)
	add.call("ipc", m[2], 1, 16.0, 1.0)
	add.call("whale", m[3], 1, 16.0, -1.0)
	add.call("fgt", m[4], 0, 1.0, 1.0)
	add.call("fly", m[5], 0, 1.0, -1.0)
func _backdrop_fx(dt: float) -> void:
	if bg_n == 0:
		return
	bg_fx_t -= dt
	if bg_fx_t > 0.0:
		return
	bg_fx_t = 0.03
	var A := vg.bg_area
	var c := Vector3(A.x, A.y, A.z)
	for i in range(clampi(bg_n / 700, 1, 8)):
		var x := rr(-1.2, 1.2) * A.w
		var a := c + Vector3(x, rr(-0.42, 0.42) * A.w, 900.0 + rr(0.0, 0.7) * rr(0.0, 1.0) * A.w)
		var b := c + Vector3(x + rr(-0.2, 0.2) * A.w, rr(-0.42, 0.42) * A.w, -900.0 - rr(0.0, 0.7) * rr(0.0, 1.0) * A.w)
		var foe := randf() < 0.45
		fxc.beam(b if foe else a, a if foe else b, Color(1.4, 0.35, 2.2) if foe else ([Color(0.5, 1.2, 2.2), Color(2.2, 0.5, 0.4)][randi() % 2] as Color), rr(9.0, 22.0), rr(0.5, 1.4))
		if randf() < 0.10:
			var p := b if randf() < 0.5 else a
			fxc.boom(p, Vector3.ZERO, rr(120.0, 420.0), rr(2.0, 4.0), 1 if p == b else 0)
			fxc.emit(p, Vector3.ZERO, Color(2.4, 1.8, 1.2), rr(900.0, 2400.0), 0.22, 0.0, 1)

static func halton(i: int, b: int) -> float:
	var f := 1.0
	var r := 0.0
	while i > 0:
		f /= b
		r += f * (i % b)
		i = i / b
	return r

## 突擊隊（會戰第 2 波起）：母艦直接虛空躍遷到空間站旁，逼你回防
func _clash_strike() -> void:
	if wave < 2 or hss_at == Vector3.ZERO:
		return
	var n := roundi((1 + wave / 3) * (1.0 + (mini(2, fsc()) - 1) * 0.8) * 1.6)
	var base := randf() * TAU
	for i in range(n):
		var a := base + i * 0.5
		var rd := rr(1900.0, 2600.0)
		var q := hss_at + Vector3(cos(a) * rd, rr(-700, 700), sin(a) * rd)
		var h := atan2(hss_at.x - q.x, hss_at.z - q.z)
		var k := rr(0.9, 1.4)
		_void_in(q, true, func():
			var s2 := mk_ship("whale", q, h, k)
			s2.hp = s2.d["hp"] * k * enemy_hp
			s2.hp_max = s2.hp)
	say("Legion strike group jumping in on the Space Station!", "反物質軍團突擊隊躍遷至空間站旁！回防！", true)

# 黑洞閃現（Build 33）：先在虛空撕開漩渦，延遲後才真正生成艦艇。大型艦完整特效（VoidFx 池），戰機只有紫色閃光＋錯開的出現時間（避免同一幀生成上百艘）
var void_q: Array = []
var void_fx: VoidFx

func _void_in(pos: Vector3, big: bool, make: Callable) -> void:
	if not started or void_fx == null:   # 開局編成（尚未開始）直接生成
		make.call()
		return
	var t1: float = 0.95 if big else rr(0.6, 1.5)
	if big:
		void_fx.big(pos, 1500.0, t1)
		_flash(pos, 600.0, t1, Color(0.4, 0.15, 0.75))
		sfx_play("lance", pos, -14.0, 0.5, 4000.0)
	else:
		_flash(pos, 110.0, t1, Color(0.35, 0.15, 0.6))
	void_q.append({"t": gt + t1, "pos": pos, "big": big, "make": make})

func _void_tick(dt: float) -> void:
	if void_fx != null:
		void_fx.update(dt)
	var i := 0
	while i < void_q.size():
		var e: Dictionary = void_q[i]
		if gt >= float(e["t"]):
			(e["make"] as Callable).call()
			if bool(e["big"]):
				_flash(e["pos"], 1300.0, 0.4, Color(0.7, 0.55, 0.9))
				fxe.heat_ring(e["pos"], 1500.0)
				sfx_play("explosion_med", e["pos"], -6.0, 0.2, 3000.0)
			else:
				_flash(e["pos"], 220.0, 0.25, Color(0.6, 0.5, 0.8))
			void_q.remove_at(i)
		else:
			i += 1

# 會戰模式：定時增派敵軍（共 CLASH_WAVES 波），敵軍全滅即勝；黑塔空間站陷落即敗
func _clash_tick(dt: float) -> void:
	if result != "":
		return
	clash_t += dt
	if "--clash-win-demo" in OS.get_cmdline_user_args() and clash_t > 2.0:   # 測試用：直接清空敵軍，驗證勝利流程
		wave = CLASH_WAVES
		void_q.clear()
		for e_ in enemies:
			e_.dead = true
	if wave < CLASH_WAVES and gt >= next_wave:
		next_wave = gt + 42.0
		_spawn_wave()
		_clash_strike()
		if wave == CLASH_WAVES:
			say("Final Legion wave inbound!", "反物質軍團最後一波來襲！", true)
	var hss_alive := false
	for a in allies:
		if a.kind == "hss" and not a.dead:
			hss_alive = true
			hss_at = a.pos
			break
	if "--clash-lose-demo" in OS.get_cmdline_user_args() and clash_t > 2.0:
		for a_ in allies:
			if a_.kind == "hss":
				_kill(a_, null)   # 走正常擊毀流程（爆炸＋斷片）
		hss_alive = false
	if not hss_alive and clash_t > 3.0:
		_end_clash("lose")
	elif wave >= CLASH_WAVES and enemies.is_empty() and void_q.is_empty():
		_end_clash("win")

func _end_clash(r: String) -> void:
	result = r
	ended = true
	var key := ("winSwarm" if swarm != null else "winClash") if r == "win" else "loseClash"
	var tx: String = str(tr_(key))
	say(tx, tx, r == "lose")
	if cine.enabled() and not ("--demo-cam" in OS.get_cmdline_user_args() and not "--opening" in OS.get_cmdline_user_args()):
		death.cancel()
		walk.end()
		if launch.on:
			launch.release(true)
		cam_mode = 0
		var hh_ := hss_at
		fxc.later(1.2 if r == "win" else 2.4, func(): cine.clash_ending(r == "win", hh_, func(): ui.show_result(tx, r == "win")))
		return
	cine_t = 0.0
	cine_text = tx
	cine_at = hss_at
	var rel := cam.global_position - cine_at
	cine_az = atan2(rel.x, rel.z)
	cine_dist = 2600.0 if r == "win" else 2100.0
	hud_on = false
	if role == "pilot":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func obj_text() -> String:
	if swarm != null:
		return swarm_obj()
	if game_mode == "clash":
		return str(tr_("objClash"))

	return str(tr_("objText"))

func _spot(r: float, spread: float, az: float) -> Array:
	var a := az + rr(-spread, spread)
	var u := rr(-0.6, 0.6)
	var c := sqrt(1.0 - u * u)
	return [TOMB_POS + Vector3(sin(a) * c * r, u * r, cos(a) * c * r), a]

func cnt(kind: String) -> int:
	var n := 0
	for a in allies:
		if a.kind == kind and not a.dead:
			n += 1
	return n

func _flash(pos: Vector3, size: float, dur: float, col: Color) -> void:
	var f: Dictionary = flash_pool[flash_i]
	flash_i = (flash_i + 1) % flash_pool.size()
	f["t"] = 0.0
	f["dur"] = dur
	f["size"] = size
	f["col"] = col
	f["on"] = true
	var n: MeshInstance3D = f["n"]
	n.visible = true
	n.global_position = pos
	n.scale = Vector3.ONE * size

func _flyby(s: BShip, d: float) -> void:
	if not (is_fg(s.kind) or s.kind == "fly"):
		return
	if d < 140.0 and s.fly_prev >= 140.0 and s.vel.length() > 60.0:
		sfx_play("flyby", s.pos, -3.0, 0.25, 120.0)
	s.fly_prev = d

func _step_flashes(dt: float) -> void:
	for f in flash_pool:
		if not f["on"]:
			continue
		f["t"] += dt
		var k: float = f["t"] / f["dur"]
		if k >= 1.0:
			f["on"] = false
			(f["n"] as MeshInstance3D).visible = false
			continue
		var c: Color = f["col"]
		var a := (1.0 - k) * (1.0 - k)
		(f["m"] as StandardMaterial3D).albedo_color = Color(c.r * 3.0 * a, c.g * 3.0 * a, c.b * 3.0 * a, 1.0)
		(f["n"] as MeshInstance3D).scale = Vector3.ONE * float(f["size"]) * (0.5 + k)

func _warp_in(kind: String, pos: Vector3, big: bool, home: Vector3) -> void:
	_flash(pos, 2400.0 if big else 700.0, 0.7, Color(0.75, 0.88, 1.0))
	var s := mk_ship(kind, pos)
	face_tomb(s)
	s.home = home
	s.rally = gt + 30.0
	if is_fg(kind):
		s.spd = float(s.d["spd"]) * rr(0.85, 1.1)
		s.vel = fwd_of(s) * s.spd * 2.5
	else:
		s.vel = fwd_of(s) * float(s.d["spd"]) * 2.5

func _rally_point(kind: String) -> Array:
	var anchors: Array = []
	if clashy():   # Build 97（使用者 2026-12-31 指定）：會戰的增援直接折躍到黑塔空間站或仙舟無畏級身邊，抵達就能參戰
		for a in allies:
			if not a.dead and (a.kind == "hss" or a.kind == "xzd"):
				anchors.append(a)
		if not anchors.is_empty():
			var t0: BShip = anchors[randi() % anchors.size()]
			var r0 := t0.rad * 1.35 + (rr(300, 900) if is_fg(kind) else rr(500, 1300))
			var u0 := rr(-0.45, 0.45)
			var a0 := rr(0.0, TAU)
			var c0 := sqrt(1.0 - u0 * u0)
			var q0 := t0.pos + Vector3(cos(a0) * c0, u0, sin(a0) * c0) * r0
			return [q0, q0]
	for a in allies:
		if not a.dead and (a.kind == "moon" or a.kind == "hss"):
			anchors.append(a)
	if anchors.is_empty():
		return [ring_pos(rr(6000, 8000), rr(-SIDE_AZ, SIDE_AZ), rr(-0.5, 0.5)), ring_pos(12000.0, rr(-SIDE_AZ, SIDE_AZ), rr(-0.4, 0.4))]
	var t: BShip = anchors[randi() % anchors.size()]
	var rrad := t.rad * 1.3 + (rr(300, 900) if is_fg(kind) else rr(500, 1500))
	var u := rr(-0.5, 0.5)
	var a := rr(0.0, TAU)
	var c := sqrt(1.0 - u * u)
	var home := t.pos + Vector3(cos(a) * c * rrad, u * rrad, sin(a) * c * rrad)
	var away := (t.pos - TOMB_POS).normalized()
	var back := t.rad + rr(2800, 4200)
	return [home, t.pos + away * back + Vector3(rr(-600, 600), rr(-600, 600), rr(-600, 600))]

func _reinforce() -> void:
	reinf_n += 1
	var S := fsc()
	if reinf_n % 2 == 0 and cnt("cruis") + cnt("ipc") < 30 * S:
		for k_ in range(S):
			for kk in ["cruis", "ipc"]:
				var rp := _rally_point(kk)
				_warp_in(kk, rp[1], true, rp[0])
		say("Cruiser squadron warping in" + (" beside the flagships" if clashy() else ""), "巡洋艦中隊折躍" + ("至旗艦身旁" if clashy() else "進場"))
	if cnt("frig") < 46 * S:
		for i in range(3 * S):
			var rp3 := _rally_point("frig")
			_warp_in("frig", rp3[1], false, rp3[0])
		say("Alliance reinforcements warping in", "聯軍增援折躍抵達")
	if reinf_n % 2 == 1:
		var nf := 0
		for a in allies:
			if is_fg(a.kind) and not a.dead and not a.is_player:
				nf += 1
		if nf < 56 * S:
			for fk in ["fgt", "ifgt"]:   # 星槎與 IPC 戰機各一批
				var rp4 := _rally_point(fk)
				for k in range(3 * S):
					_warp_in(fk, rp4[1] + Vector3(rr(-500, 500), rr(-400, 400), rr(-500, 500)), false, rp4[0])
			say("Fighter wing warping in", "戰機中隊折躍進場")

func _launch_fighters() -> void:
	var hss: BShip = null
	var live := 0
	for a in allies:
		if a.dead:
			continue
		if a.kind == "hss":
			hss = a
		elif is_fg(a.kind) and not a.is_player:
			live += 1
	if hss == null or live >= 36:
		return
	var away := (hss.pos - TOMB_POS).normalized()
	for k in range(3):
		var f := mk_fighter("fgt", hss.pos + away * 700.0 + Vector3(rr(-120, 120), rr(-60, 60), rr(-120, 120)))
		face_tomb(f)
		f.thr = 0.8

# ───────────── 彈道、傷害、爆炸 ─────────────
# ───────────── 原生計算核心（Build 72，C++：tools-src/godot-native）─────────────
# 直射砲彈的飛行／命中／繪製資料、艦隊姿態打包交給 C++。擴充載不進來時 core 是 null，全部走原本的 GDScript 寫法
var core: RefCounted = null
var cb_t := PackedFloat32Array()     # Build 94：這個位置是什麼時候算的（−1＝就是現在）
var cb_pos := PackedVector3Array()
var cb_vel := PackedVector3Array()
var cb_ang := PackedVector3Array()
var cb_aux := PackedVector3Array()
var cb_fix := PackedFloat32Array()
var core_n := 0
const CORE_VER := 5   # 與 battle_core.cpp 的 version() 一致
var core_rest_l: Array = []
var big_l: Array = []    # Build 94：大艦清單、需要 CPU 算引擎光的艦（和 core_rest_l 一起整理），免得每次都掃過整個艦隊
var glow_l: Array = []
func bigs() -> Array:
	return big_l if core != null else (allies + enemies).filter(_f_big)
var core_rest := {}   # 還有一般零件（玻璃穹頂）或導引光束的艦種：仍要整理清單
var core_ki := {}
var core_ships: Array = []   # 序號 → 艦

func _core_init() -> void:
	if "--no-native" in OS.get_cmdline_user_args() or not ClassDB.class_exists("BattleCore"):
		print("[native] off")
		return
	var kd := PackedFloat32Array()
	for kind in vg_kinds:
		core_ki[kind] = core_ki.size()
		var f: Dictionary = fleets[kind]
		var c: Vector3 = f["center"]
		kd.append_array([float(f["sc"]), c.x, c.y, c.z])
	for kind in fleets:
		if not vg_kinds.has(kind) or not (fleets[kind]["parts"] as Array).is_empty() or fleets[kind]["guide"] != null:
			core_rest[kind] = true
	core = ClassDB.instantiate("BattleCore")
	if int(core.version()) != CORE_VER:   # 執行檔和腳本版本不同（例如更新時檔案被鎖住）：退回 GDScript
		push_warning("[native] version mismatch, using GDScript")
		core = null
		return
	core.set_kinds(kd)
	print("[native] on v", core.version())
	_core_tomb()

func _core_tomb() -> void:   # 鐵墓的命中球（只有劇本／自由模式有）
	if core == null:
		return
	var a := PackedFloat32Array()
	if tomb_on:
		for i in range(TOMB_PARTS.size()):
			var p := _tomb_part_pos(i)
			a.append_array([p.x, p.y, p.z, float(TOMB_PARTS[i][3]) * TOMB_SCALE_W])
	core.set_tomb(a)

## Build 75：以 Vector3 為單位打包（每艘寫 4 次；原本 12 次）。sep＝順便讓 C++ 處理大艦互相排斥
var sync_spawn := -1
var spawn_n := 0          # 艦隊名單變過幾次（加入、移出）；陣亡不算
var list_spawn := -1
var ai_sched := false
var due: Array = [[], [], [], []]   # 小艦的思考班表：第 (tick % 4) 格＝這一幀輪到誰
var slow_l: Array = []    # 每幀都要走訪的（大艦、專用艦，和還要逐艘擺零件的艦種）
func _core_lists() -> void:
	list_spawn = spawn_n
	core_rest_l.clear()
	big_l.clear()
	glow_l.clear()
	slow_l.clear()
	for list in [allies, enemies]:
		for s: BShip in list:
			if s.dead:
				continue
			var rest: bool = core_rest.has(s.kind)
			if float(s.d["hp"]) > 1000.0:
				big_l.append(s)
			if rest:
				core_rest_l.append(s)
			if efx == null or not efx.kinds.has(s.kind):
				glow_l.append(s)
			if s.is_player:
				continue
			if rest or s.d["cls"] != "fgt":
				slow_l.append(s)
			elif ai_sched and s.t_ai < 0.0:   # 新的小艦：下一幀開始排班
				s.t_ai = gt
				(due[(tick_n + 1) % 4] as Array).append(s)

func _ai_mode(on: bool, dt: float) -> void:   # 只有駕駛員模式用班表；指揮官與砲手模式每艘都要精準位置（選取框、標記）
	if on == ai_sched:
		return
	ai_sched = on
	due = [[], [], [], []]
	for list in [allies, enemies]:
		for s: BShip in list:
			if s.dead or s.is_player or s.d["cls"] != "fgt" or core_rest.has(s.kind):
				continue
			if on:
				s.t_ai = gt - dt
				(due[(tick_n + s.id) % 4] as Array).append(s)
			elif s.t_ai >= 0.0:
				s.pos += s.vel * clampf(gt - dt - s.t_ai, 0.0, 0.3)
				s.t_ai = -1.0
				s.acc = 0.0

func _core_dead(s: BShip) -> void:   # 陣亡：做記號就好，下次整隊重寫才讓出序號
	if core != null and s.slot >= 0 and s.slot < core_ships.size() and core_ships[s.slot] == s:
		core.mark_dead(s.slot)
		cb_fix[s.slot * 8 + 2] = 3.0
		cb_aux[s.slot] = Vector3.ZERO

func _core_put(s: BShip, think: bool) -> void:   # AI 迴圈裡把這艘的新狀態寫進要交給 C++ 的陣列
	var n := s.slot
	if n < 0 or n >= core_ships.size() or core_ships[n] != s:
		return
	cb_pos[n] = s.pos
	cb_t[n] = s.t_ai
	if think:
		cb_vel[n] = s.vel
		cb_ang[n] = Vector3(s.h, s.p, s.roll)
	if s.hp_max > 1000.0:
		cb_aux[n] = Vector3(hdmg.pack(s), minf(s.thr, 1.5), 0.0 if s.hidden else 1.0)
	elif think:
		cb_aux[n] = Vector3(0.0, minf(s.thr, 1.5), 0.0 if s.hidden else 1.0)

func _core_sync(sep: bool = false) -> void:
	var need := allies.size() + enemies.size() + 1
	if cb_pos.size() < need:
		var m := need + 100
		cb_pos.resize(m)
		cb_vel.resize(m)
		cb_ang.resize(m)
		cb_aux.resize(m)
		cb_fix.resize(m * 8)
		cb_t.resize(m)
		core_ships.resize(m)
	var n := 0
	# Build 94：AI 思考時已經順手寫好位置與姿態；沒有新艦加入就不必再掃一輪（陣亡的只做記號），每 32 幀仍完整重寫一次
	var quick := sep and spawn_n == sync_spawn and tick_n % 32 != 0 and core_n > 0
	sync_spawn = spawn_n
	if quick:
		n = core_n - (1 if tomb_on else 0)
	for list in ([] if quick else [allies, enemies]):
		for s: BShip in list:
			if s.dead:
				s.slot = -1
				continue
			s.slot = n
			if core_ships[n] != s:   # 序號換人才重寫不變的欄位
				_core_fix(n, s)
			cb_pos[n] = s.pos
			cb_t[n] = s.t_ai
			var big := s.hp_max > 1000.0
			cb_vel[n] = s.vel
			cb_ang[n] = Vector3(s.h, s.p, s.roll)
			cb_aux[n] = Vector3(hdmg.pack(s) if big else 0.0, minf(s.thr, 1.5), 0.0 if s.hidden else 1.0)
			n += 1
	if tomb_on:   # 鐵墓也能當飛彈目標（不參與砲彈命中，另外用命中球）
		if core_ships[n] != tomb_t:
			_core_fix(n, tomb_t)
			cb_fix[n * 8 + 2] = 2.0
			cb_fix[n * 8 + 3] = -1.0
		cb_fix[n * 8] = tomb_t.rad
		cb_fix[n * 8 + 5] = tomb_t.rad
		cb_pos[n] = tomb_t.pos
		cb_t[n] = -1.0
		cb_vel[n] = Vector3.ZERO
		cb_ang[n] = Vector3.ZERO
		cb_aux[n] = Vector3.ZERO
		tomb_t.slot = n
		n += 1
	core_n = n
	var ps: BShip = pl.get("ship") if not pl.is_empty() else null
	var pslot := ps.slot if ps != null else -1
	if pslot >= 0 and core_ships[pslot] != ps:   # 玩家的機體不在名單上（出擊中、已降落）
		pslot = -1
	if pslot >= 0 and quick:
		cb_pos[pslot] = ps.pos
		cb_t[pslot] = -1.0
		cb_vel[pslot] = ps.vel
	if pslot >= 0:
		var vis: bool = not (pl["dead"] or (cam_mode == 1 and doom == 0 and not death.out and not cine.on and not cine.photo)) and not ps.hidden
		cb_aux[pslot] = Vector3(cb_aux[pslot].x, clampf(ps.thr + (0.5 if pl["boost"] else 0.0), 0.0, 1.5), 1.0 if vis else 0.0)
	var mv: PackedFloat32Array = core.sync(cb_pos, cb_vel, cb_ang, cb_aux, cb_fix, cb_t, gt, n, tick_n if sep else -1, moon_ship.slot if moon_ship != null and not moon_ship.dead else -1, pslot)
	for i in range(0, mv.size(), 4):
		var ms: BShip = core_ships[int(mv[i])]
		ms.pos = Vector3(mv[i + 1], mv[i + 2], mv[i + 3])
		if ms.t_ai >= 0.0:   # 推開後的位置是「現在」的：退回它上次思考的時刻，之後推算才不會多走一段
			ms.pos -= ms.vel * clampf(gt - ms.t_ai, 0.0, 0.3)
		cb_pos[int(mv[i])] = ms.pos
	if pslot >= 0:
		core.set_basis(pslot, Basis(ps.q))

func _core_fix(n: int, s: BShip) -> void:
	core_ships[n] = s
	if s.ki == -2:
		s.ki = core_ki.get(s.kind, -1)
	var i := n * 8
	var big: bool = float(s.d.get("hp", 0.0)) > 1000.0
	cb_fix[i + 7] = 0.0 if s.is_tomb else (1 if big else 0) + (2 if is_fg(s.kind) else 0) + (4 if s.kind == "fly" else 0) + (8 if s.kind == "moon" else 0) + (16 if s.is_player else 0) + (32 if s.d.get("cls", "") == "fgt" else 0) + 256 * maxi(0, SwarmFx.KINDS.find(s.kind))
	cb_fix[i] = s.rad * (0.9 if s.hp_max > 1000.0 else 1.0)
	cb_fix[i + 1] = s.k
	cb_fix[i + 2] = s.side
	cb_fix[i + 3] = s.ki
	cb_fix[i + 4] = float(s.id % 97) / 97.0
	cb_fix[i + 5] = s.rad
	cb_fix[i + 6] = s.id

const TOMB_ID := 9999999

func _core_step(dt: float) -> void:
	for h in core.step(dt):
		match int(h[0]):
			-1:
				impact(h[1], 22.0, Color(1, 0.3, 0.4))
				iron_dmg += float(h[2])
				continue
			-2:
				_msl_ignite(h[1])
				continue
			-4:   # Build 100：飛彈追蟲，近炸——一次炸掉周圍幾隻
				var big_: bool = h[3]
				_msl_hit(h[1], big_, 0, Vector3.ZERO)
				if swarm != null:
					var mine_: bool = h[5] != null and ((h[5] as BShip).is_player or h[5] == gun_ship)
					var got := swarm.blast(h[1], swarm.t_blast if big_ else 75.0, mine_)
					if mine_ and got > 2:
						note("SPLASH ×%d" % got, 1)
				continue
			-3:
				_msl_strike(core_ships[int(h[3])], h[1], h[2], h[4], h[5], h[6])
				continue
		var s: BShip = core_ships[int(h[0])]
		if s.dead:
			continue
		impact(h[1], clampf(float(h[3]) * 1.4, 1.0, 14.0), h[4])
		damage(s, h[2], h[1], h[5])

func _msl_ignite(pos: Vector3) -> void:   # 主發動機點火（閃光＋熱浪）
	_flash(pos, 150.0, 0.3, Color(1.0, 0.8, 0.5))
	fxe.heat_ring(pos, 40.0)
	sfx_play("afterburner", pos, -12.0, 0.25, 500.0)

## Build 89：飛彈命中。有結構資料的艦：繼續飛到真正還在的結構才炸（打進舊洞就在洞底爆），並把那一塊炸掉
func _msl_strike(tg: BShip, pos: Vector3, dmg: float, big: bool, side: int, src) -> void:
	if tg.sh > 0.0 or hst == null or not hst.has(tg):
		_msl_hit(pos, big, side, hull_out(tg, pos))
		damage(tg, dmg, pos, src)
		return
	var e := hull_ext(tg)
	var aim := tg.pos + basis_of(tg) * Vector3(randf_range(-.35, .35) * e.x, randf_range(-.3, .3) * e.y, randf_range(-.75, .75) * e.z)
	var dir := (aim - pos).normalized()
	var off := hst.preview(tg, pos, dir) - tg.pos
	var d := (tg.pos + off).distance_to(pos)
	var dl := clampf(d / 420.0, 0.0, 0.6)
	if dl > 0.03:
		fxc.emit(pos, dir * d / dl, Color(3.0, 2.0, 1.0), 14.0 if big else 7.0, dl)
		fxc.beam(pos, tg.pos + off, Color(2.2, 1.2, .5), 3.0 if big else 1.6, dl, 40.0)
	fxc.later(dl, func() -> void:
		var p := tg.pos + off
		_msl_hit(p, big, side, hull_out(tg, p))
		if not tg.dead:
			damage(tg, dmg, p, src, dir))

func _msl_hit(pos: Vector3, big: bool, side: int, out: Vector3) -> void:
	Explosion.spawn(self, pos, 40.0 if big else 28.0, side, 0, false, out)
	fxe.heat_ring(pos, 30.0)
	boom_sfx(pos, 1.4)

func add_missile(m: BShot) -> void:
	if core == null:
		shots.append(m)
		return
	core.missile(m.pos, m.vel, m.fwd, PackedFloat32Array([m.life, m.dmg, m.w, m.len, m.spd, m.t1, m.cold, m.side, m.tgt.id if m.tgt != null else -1, 1.0 if m.vls else 0.0, 1.0 if m.big else 0.0]), m.col, m.up, m.dv, m.src)

func shot_count() -> int:
	return shots.size() + (core.count() if core != null else 0)

func fire_shot(src: BShip, o: Vector3, dir: Vector3, spd: float, dmg: float, w: float, len: float, col: Color, life: float) -> void:
	if shot_count() > 2900:
		return
	if core != null:
		if swarm != null and (src.is_player or src == gun_ship):
			core.mark_mine()
		core.fire(o, dir, spd, dmg * (enemy_dmg if src.side == 1 else 1.0), src.side, w, len, col, life, src)
		_muzzle_fx(src, o, dir, w, col)
		return
	var b := BShot.new()
	b.pos = o
	b.vel = dir * spd
	b.fwd = dir
	b.life = life
	b.dmg = dmg * (enemy_dmg if src.side == 1 else 1.0)
	b.side = src.side
	b.w = w
	b.len = len
	b.col = col
	b.src = src
	b.spd = spd
	shots.append(b)
	_muzzle_fx(src, o, dir, w, col)

func _muzzle_fx(src: BShip, o: Vector3, dir: Vector3, w: float, col: Color) -> void:
	if src.rad > 40.0 and w > 2.0 and o.distance_squared_to(cam.global_position) < 2.5e7:   # Build 56：艦砲砲口焰
		fxc.emit(o + dir * w * 2.0, src.vel, col * 1.6, w * 14.0, .09, 0.0, 1)
		fxc.emit(o, dir * 60.0 + src.vel, col * .5, w * 5.0, .22, 2.0, 0, 1.2)

func impact(pos: Vector3, big: float, col: Color) -> void:
	_flash(pos, big * 6.0, 0.18, Color(1.0, 0.95, 0.85))
	if pos.distance_squared_to(cam.global_position) < 9.0e6:   # Build 56：命中飛濺的裝甲碎屑
		var away := (cam.global_position - pos).normalized()
		for i_ in range(5):
			fxc.emit(pos, (away * .6 + FxCore.rdir()) * rr(20.0, 90.0), Color(2.6, 1.7, .8), big * rr(.15, .35), rr(.3, .9), 1.0, 3)
	if big >= 4.0 and randf() < 0.5:
		_flash(pos, big * 12.0, 0.3, col)

func _shield_absorb(s: BShip, dmg: float, pos: Vector3) -> float:
	var take: float = minf(s.sh, dmg)
	s.sh -= take
	s.sh_t = gt
	if gt - s.shield_fx_t > 0.25 and s.rad > 30.0:
		s.shield_fx_t = gt
		fxe.shield_hit(s, pos)
	if s.sh <= 0.5:
		s.sh = 0.0
		s.sh_down = gt + 7.0
		fxe.shield_break(s)
		sfx_play("explosion_med", s.pos, -4.0, 0.15, 500.0)
		if s.side == 0 and s.d["hp"] >= 8000.0:
			say(str(s.d["name"]) + " shields down", str(s.d["name"]) + " 護盾失效", true)
	return dmg - take

func _step_shields(dt: float) -> void:
	if tick_n % 6 != 0:   # 回復很慢，每 6 幀結算一次
		return
	dt *= 6.0
	for list in [allies, enemies]:
		for s in list:
			if s.dead or s.sh_max <= 0.0 or s.sh >= s.sh_max:
				continue
			if gt > s.sh_t + 5.0 and gt > s.sh_down:
				s.sh = minf(s.sh_max, s.sh + s.sh_max * 0.05 * dt)

func damage(s: BShip, dmg: float, pos: Vector3, src: BShip, msl := Vector3.ZERO) -> void:
	if s.dead or s.doomed:
		return
	if s.bug:
		core.swarm_hit(s.id, 5 if dmg > 100.0 else 1, src != null and (src.is_player or src == gun_ship))
		return
	if s.is_player:
		_hurt_player(dmg)
		return
	if s.kind == "hss":
		dmg /= hss_k()
	if src != null and (src.is_player or src == gun_ship):
		sfx_play("hit_tick", null, -10.0, 0.09)
		hit_t = gt
	if float(s.d["hp"]) > 1000.0 and src != null and is_fg(src.kind):
		dmg *= 10.0 if dmg > 100.0 else 6.0   # 戰機武器針對艦艇的反艦倍率
	if s.sh > 0.0:
		dmg = _shield_absorb(s, dmg, pos)
		if dmg <= 0.0:
			return
	s.hp -= dmg
	hdmg.hit(s, dmg, pos, msl)
	if s.side == 0 and s.hp > 0.0 and s.hp < s.hp_max * 0.5 and not s.hit_called:
		s.hit_called = true
		radio_say(s, "hit")
	if s.hp <= 0.0:
		if float(s.d["boom"]) >= 6.0 and doom == 0 and hfx != null:
			hfx.doom(s, src)
		else:
			_kill(s, src)

func _kill(s: BShip, src: BShip) -> void:
	if s.dead:
		return
	s.dead = true
	_core_dead(s)
	if core != null:
		core.mark_dead(s.slot)
	var mine := src != null and s.side == 1 and (src.is_player or src == gun_ship)
	var length := float(KMODEL[s.kind][1]) * s.k if KMODEL.has(s.kind) else 100.0
	if mine:
		kill_t = gt
	if s.side == 1 and src != null and src.side == 0:
		kills += 1
		if src.is_player:
			pl["kills"] += 1
		elif is_fg(src.kind) and randf() < 0.4:
			radio_say(src, "kill")
	var style := 1 if s.side == 1 else 0
	var size := clampf(length * 0.35, 25.0, 300.0)
	var frag: String = KMODEL[s.kind][2] if KMODEL.has(s.kind) else ""
	if frag != "":
		var f: Dictionary = fleets[s.kind]
		var bs := basis_of(s) * float(f["sc"]) * s.k
		var xf := Transform3D(bs, s.pos - bs * (f["center"] as Vector3))
		Breakup.spawn(self, frag, xf, s.vel, style, vg.chunk_mats(s.kind, _hull_by_name, not s.st.is_empty()), "", s)
	Explosion.spawn(self, s.pos, size, style, -1, s.d["boom"] >= 3.0, Vector3.ZERO if s.d["boom"] >= 3.0 else s.vel.normalized())   # 戰機順著慣性往前散；大艦整艘炸開不偏向
	if size >= 60.0:
		fxe.heat_ring(s.pos, size)
	var bm_: float = s.d["boom"]
	if bm_ >= 3.0 and hfx != null:
		hfx.capital_flash(s)
		cine.kill(s, mine)
	boom_sfx(s.pos, bm_, mine)
	if bm_ >= 9.0 and s.pos.distance_to(cam.global_position) > 1800.0:   # 遠方大爆炸：晚一點到的低沉回響
		var pos_: Vector3 = s.pos
		fxc.later(minf(s.pos.distance_to(cam.global_position) / 1500.0, 2.5), func(): sfx_play("explosion_big", pos_, -7.0, 0.0, 1400.0))
	if float(s.d["boom"]) >= 3.0:
		say(str(s.d["name"]) + " destroyed" + (" · " + s.cs if s.side == 0 else ""), str(s.d["name"]) + " 被擊毀", s.side == 0)
	if s.kind == "awacs":
		say("IPC SID lost — datalink degraded, units on local control", "戰略投資部專用艦失去聯繫——資料鏈降級，各單位改為自主作戰", true)
		for u in allies:
			u.aw_tgt = null
		pl["suggest"] = null
		awacs_pending = gt + rr(55.0, 80.0)
	if s.side == 0 and not s.is_player:
		radio_say(s, "final")
	if s.is_player:
		return
	if pl.has("target") and pl["target"] == s:
		pl["target"] = null
	if s.is_orig:
		pl["orig"] = null

func _hurt_player(dmg: float) -> void:
	if pl["dead"] or dying():
		return
	pl["last_hit"] = gt
	cam_shake = minf(1.6, cam_shake + dmg * 0.02 + 0.2)
	if cabin != null:
		cabin.hurt(dmg)
	if pl["shield"] > 0.0:
		sfx_play("shield_hit", null, -3.0, 0.1)
		var a: float = minf(pl["shield"], dmg)
		pl["shield"] -= a
		dmg -= a
		hurt_k = minf(1.0, hurt_k + 0.06)
	if dmg > 0.0:
		sfx_play("hit_hull", null, -2.0, 0.1)
		pl["hull"] -= dmg
		hurt_k = minf(1.0, hurt_k + 0.3 + dmg * 0.01)
		if pl["hull"] <= 0.0:
			if cabin != null and cabin.on and bool(opt.get("death_fx", true)) and doom == 0 and result == "":
				pl["hull"] = 1.0
				death.start()
			else:
				_player_die()

func _player_die(quiet := false) -> void:
	var s: BShip = pl["ship"]
	pl["dead"] = true
	pl["respawn"] = 5.0
	deaths += 1
	s.dead = true
	_core_dead(s)
	if not quiet:
		Explosion.spawn(self, s.pos, 60.0, 0, -1, true, s.vel.normalized())
		fxc.boom(s.pos, s.vel, 30.0, 2.4, 0)
		if death != null and (cabin == null or not cabin.on):
			death.scatter(s, pl["vel"], pl["w"])
	say("Pilot lost. Re-deploying from the HSS hangar…", "飛行員陣亡，正從 HSS 機庫重新部署…", true)
	if s.is_orig:
		pl["orig"] = null

# ───────────── 空間格與命中判定 ─────────────
func _cell(p: Vector3) -> Vector3i:
	return Vector3i(floori(p.x / CELL), floori(p.y / CELL), floori(p.z / CELL))

## Build 67：中型艦登記在它蓋到的每一格，查詢時只要看彈道經過的那一兩格（原本每發都要翻 8 格以上）
func _build_grid() -> void:
	for side in range(2):
		var g := {}
		var big: Array = []
		for s in (allies if side == 0 else enemies):
			if s.dead:
				continue
			var r: float = s.rad
			var p: Vector3 = s.pos
			if r >= SMALL_MAX_RAD:
				big.append(s)
			elif r <= GRID_PAD:
				var c := Vector3i((p / CELL).floor())
				if g.has(c):
					g[c].append(s)
				else:
					g[c] = [s]
			else:
				var e := Vector3.ONE * (r + 8.0)   # 多 8 公尺：網格隔幀才重建
				var c0 := Vector3i(((p - e) / CELL).floor())
				var c1 := Vector3i(((p + e) / CELL).floor())
				for x in range(c0.x, c1.x + 1):
					for y in range(c0.y, c1.y + 1):
						for z in range(c0.z, c1.z + 1):
							var k := Vector3i(x, y, z)
							if g.has(k):
								g[k].append(s)
							else:
								g[k] = [s]
		grid[side] = g
		big_list[side] = big

# 線段 a→b 對敵對陣營（side 為射手陣營）的最近命中；回傳 [ship, t] 或空陣列
func _hit_test(a: Vector3, b: Vector3, side: int) -> Array:
	var foe := 1 - side
	var best: BShip = null
	var bt := 2.0
	var d := b - a
	var l2 := maxf(d.length_squared(), 0.0001)
	var lo := Vector3(minf(a.x, b.x), minf(a.y, b.y), minf(a.z, b.z)) - Vector3.ONE * GRID_PAD
	var hi := Vector3(maxf(a.x, b.x), maxf(a.y, b.y), maxf(a.z, b.z)) + Vector3.ONE * GRID_PAD
	var c0 := _cell(lo)
	var c1 := _cell(hi)
	var g: Dictionary = grid[foe]
	var cand: Array = []
	if not g.is_empty():
		for x in range(c0.x, c1.x + 1):
			for y in range(c0.y, c1.y + 1):
				for z in range(c0.z, c1.z + 1):
					var key := Vector3i(x, y, z)
					if g.has(key):
						cand.append_array(g[key])
	cand.append_array(big_list[foe])
	for s in cand:
		var sh: BShip = s
		if sh.dead:
			continue
		var rrad := sh.rad * (0.9 if float(sh.d["hp"]) > 1000.0 else 1.0)
		var t := clampf((sh.pos - a).dot(d) / l2, 0.0, 1.0)
		var pp := a + d * t - sh.pos
		if pp.length_squared() < rrad * rrad and t < bt:
			bt = t
			best = sh
	if best == null:
		return []
	return [best, bt]

func _tomb_part_pos(i: int) -> Vector3:
	var P: Array = TOMB_PARTS[i]
	return TOMB_POS + Vector3(P[0], P[1], P[2]) * TOMB_SCALE_W

func _tomb_hit(a: Vector3, b: Vector3) -> bool:
	if not tomb_on:
		return false
	var d := b - a
	var l2 := maxf(d.length_squared(), 0.0001)
	for i in range(TOMB_PARTS.size()):
		var c := _tomb_part_pos(i)
		var r: float = float(TOMB_PARTS[i][3]) * TOMB_SCALE_W
		var t := clampf((c - a).dot(d) / l2, 0.0, 1.0)
		if (a + d * t - c).length_squared() < r * r:
			return true
	return false

func _tomb_target(from: Vector3) -> BShip:
	var bi := 0
	var bd := 1e18
	for i in range(TOMB_PARTS.size()):
		var d2 := _tomb_part_pos(i).distance_squared_to(from)
		if d2 < bd:
			bd = d2
			bi = i
	tomb_t.pos = _tomb_part_pos(bi)
	tomb_t.rad = float(TOMB_PARTS[bi][3]) * TOMB_SCALE_W
	return tomb_t

func _step_shots(dt: float) -> void:
	var i := shots.size() - 1
	while i >= 0:
		var b: BShot = shots[i]
		if b.homing:
			if not _step_missile(b, dt):
				shots.remove_at(i)
			i -= 1
			continue
		b.pos += b.vel * dt
		b.life -= dt
		b.age += dt
		var dead := b.life <= 0.0
		if not dead and (i + tick_n) % 2 == 0 and b.age < 0.06:   # Build 67：每發砲彈隔幀才做命中測試，測試的線段涵蓋兩幀的路徑，不會漏
			i -= 1
			continue
		var prev := b.pos - b.vel * b.age
		b.age = 0.0
		var h := _hit_test(prev, b.pos, b.side)
		if not h.is_empty():
			var hs: BShip = h[0]
			var hp := prev + (b.pos - prev) * float(h[1])
			b.pos = hp
			impact(hp, clampf(b.w * 1.4, 1.0, 14.0), b.col)
			damage(hs, b.dmg, hp, b.src)
			dead = true
		elif b.side == 0 and _tomb_hit(prev, b.pos):
			impact(b.pos, 22.0, Color(1, 0.3, 0.4))
			iron_dmg += b.dmg
			dead = true
		if dead:
			shots.remove_at(i)
		i -= 1

const MSL_WMAX := 4.6
const MSL_AC := 20.0
const MSL_SPD := 470.0
const MSL_ACC := 640.0

func _step_vls(m: BShot, dt: float) -> bool:
	m.age += dt
	m.life -= dt
	var tg := m.tgt
	if m.stage == 0:
		var k := clampf(m.age / m.t1, 0.0, 1.0)
		var sp := m.cold * (1.0 - 0.5 * k)
		m.vel = m.up * sp + m.dv
		m.pos += m.vel * dt
		m.fwd = m.up
		if m.age >= m.t1:   # 第二段：主發動機點火（閃光＋熱浪）
			m.stage = 1
			m.spd = maxf(sp, 60.0)
			m.col = Color(1.0, 0.65, 0.3)
			_msl_ignite(m.pos)
		return m.life > 0.0
	if tg != null and not tg.dead:
		var D := lead_point(m.pos, tg, maxf(m.spd, 100.0))
		var to := D - m.pos
		var dist := to.length()
		var V := to / maxf(dist, 0.001)
		var nose := m.fwd
		var cr := nose.cross(V)
		var sn := cr.length()
		var ang := atan2(sn, nose.dot(V))
		var w_t := minf(MSL_WMAX, sqrt(2.0 * MSL_AC * ang * 0.8))
		m.wrate += clampf(w_t - m.wrate, -MSL_AC * dt, MSL_AC * dt)
		var step := minf(m.wrate * dt, ang)
		if sn > 1e-5 and step > 0.0:
			m.fwd = nose.rotated(cr / sn, step).normalized()
		m.spd = minf(m.spd + MSL_ACC * dt, MSL_SPD)
		var sl := minf(1.0, 4.2 * dt)   # 速度向量延遲追上彈頭方向（慣性滑移）
		m.vel += (m.fwd * m.spd - m.vel) * sl
		if dist < tg.rad + 14.0:
			_msl_strike(tg, m.pos, m.dmg, m.big, m.side, m.src)
			return false
	else:
		m.spd = minf(m.spd + MSL_ACC * dt, MSL_SPD)
		m.vel = m.fwd * m.spd
	m.pos += m.vel * dt
	return m.life > 0.0

func _step_missile(m: BShot, dt: float) -> bool:
	if m.vls:
		return _step_vls(m, dt)
	var tg := m.tgt
	if tg != null and not tg.dead:
		var to := tg.pos - m.pos
		var dist := to.length()
		var dir := to / maxf(dist, 0.001)
		var sp := minf(m.spd + 330.0 * dt, 340.0)
		var v := m.vel.normalized().lerp(dir, minf(1.0, 2.6 * dt)).normalized()
		m.spd = sp
		m.vel = v * sp
		m.fwd = v
		if dist < tg.rad + 14.0:
			_msl_strike(tg, m.pos, m.dmg, m.big, m.side, m.src)
			return false
	else:
		m.spd = minf(m.spd + 330.0 * dt, 340.0)
		m.vel = m.fwd * m.spd
	m.pos += m.vel * dt
	m.life -= dt
	return m.life > 0.0

# ───────────── AI ─────────────
## Build 94：找目標交給原生核心（battle_core.cpp 的 nearest／pick／cluster）；沒有核心時走下面原本的版本
enum { B_BIG = 1, B_FG = 2, B_FLY = 4, B_MOON = 8, B_PL = 16 }
static func _f_big(e) -> bool: return e.d["hp"] > 1000.0
static func _f_fly(e) -> bool: return e.kind == "fly"
static func _f_fg(e) -> bool: return e.kind == "fgt" or e.kind == "ifgt"
static func _f_cap(e) -> bool: return e.d["cls"] != "fgt"
func near_of(from: Vector3, side: int, max_d: float, need := 0) -> BShip:   # side＝要找哪一方；軍團找聯軍時略過螺絲星
	if core != null and core_n > 0:
		var i: int = core.nearest(from, side, max_d, need, B_MOON if side == 0 else 0)
		var hit: BShip = core_ships[i] if i >= 0 and not (core_ships[i] as BShip).dead else null
		if swarm != null and side == 1 and need != B_BIG:   # 蟲群：小艦打蟲，比王蟲優先
			var bg = swarm.near(from, max_d)
			if bg != null:
				return bg
		return hit
	var fl := Callable()
	match need:
		B_BIG: fl = _f_big
		B_FLY: fl = _f_fly
		B_FG: fl = _f_fg
	return nearest(from, allies if side == 0 else enemies, max_d, fl, 1 - side)

func rand_big(from: Vector3, side: int, range_: float) -> BShip:   # 射程內隨機一艘大艦
	if swarm != null and side == 1 and (king == null or king.dead or randf() < swarm.t_bug):
		var bg = swarm.ref_of(core.swarm_pick(from, range_))
		if bg != null:
			return bg
	if core != null and core_n > 0:
		var i: int = core.pick(from, side, range_, 0, 32 + B_PL + (B_MOON if side == 0 else 0))
		return core_ships[i] if i >= 0 and not (core_ships[i] as BShip).dead else null
	return random_target(from, allies if side == 0 else enemies, range_, _f_cap, 1 - side)

func nearest(from: Vector3, list: Array, max_d: float, filt: Callable = Callable(), from_side: int = 0) -> BShip:
	var best: BShip = null
	var bd := max_d * max_d
	for e in list:
		var s: BShip = e
		if s.dead or (filt.is_valid() and not filt.call(s)) or (s.kind == "moon" and from_side == 1):
			continue
		var d := s.pos.distance_squared_to(from)
		if d < bd:
			bd = d
			best = s
	return best

func random_target(from: Vector3, foes: Array, range_: float, filt: Callable = Callable(), from_side: int = 0) -> BShip:
	var pick_: BShip = null
	var n := 0
	var r2 := range_ * range_
	for e in foes:
		var s: BShip = e
		if s.dead or s.is_player or (filt.is_valid() and not filt.call(s)) or (s.kind == "moon" and from_side == 1):
			continue
		if s.pos.distance_squared_to(from) < r2:
			n += 1
			if randf() * n < 1.0:
				pick_ = s
	return pick_

func lead_point(src: Vector3, tgt: BShip, spd: float) -> Vector3:
	var d := tgt.pos - src
	var v := tgt.vel
	var a := v.length_squared() - spd * spd
	var b := 2.0 * d.dot(v)
	var c := d.length_squared()
	var tt := 0.0
	if absf(a) < 1e-4:
		tt = -c / (b if b != 0.0 else 1.0)
	else:
		var disc := b * b - 4.0 * a * c
		if disc >= 0.0:
			var r1 := (-b - sqrt(disc)) / (2.0 * a)
			var r2 := (-b + sqrt(disc)) / (2.0 * a)
			tt = minf(r1 if r1 > 0.0 else 1e9, r2 if r2 > 0.0 else 1e9)
			if tt > 1e8:
				tt = sqrt(c) / spd
		else:
			tt = sqrt(c) / spd
	tt = clampf(tt, 0.0, 6.0)
	return tgt.pos + v * tt

func turn_toward(s: BShip, t: Vector3, dt: float, rate: float) -> float:
	var d := t - s.pos
	var hd := atan2(d.x, d.z)
	var pd := atan2(d.y, Vector2(d.x, d.z).length())
	var dh := hd - s.h
	dh = atan2(sin(dh), cos(dh))
	var dp_ := pd - s.p
	var mh := clampf(dh, -rate * dt, rate * dt)
	var mp := clampf(dp_, -rate * 0.8 * dt, rate * 0.8 * dt)
	s.h += mh
	s.p = clampf(s.p + mp, -1.25, 1.25)
	s.roll += (clampf(-mh / maxf(dt, 0.0001) * 0.45, -1.1, 1.1) - s.roll) * minf(1.0, dt * 4.0)
	return absf(dh) + absf(dp_)

func move_fwd(s: BShip, spd: float, dt: float) -> void:
	s.vel = fwd_of(s) * spd
	s.pos += s.vel * dt

func active_order(s: BShip) -> Dictionary:
	if s.order.is_empty():
		return s.order
	if s.order.has("until") and gt > float(s.order["until"]):
		s.order = {}
		return s.order
	if s.order["type"] == "focus" and (s.order["tgt"] == null or (s.order["tgt"] as BShip).dead):
		s.order = {}
	return s.order

func exclude(s: BShip, lim: float) -> void:
	var t := s.pos - TOMB_POS
	var td := t.length()
	if td < lim:
		s.pos = TOMB_POS + t * (lim / maxf(td, 0.001))

func gun_pos(s: BShip) -> Vector3:
	var b := basis_of(s)
	return s.pos + b.z * s.rad * 0.6 + b.x * (randf_range(-1, 1) * minf(s.rad * 0.25, 40.0))

func fighter_fire(s: BShip, tg: BShip, dt: float) -> void:
	s.cd -= dt
	if s.cd <= 0.0:
		s.cd = 0.18 if s.side == 0 else 0.32
		var f := fwd_of(s) + Vector3(rr(-0.012, 0.012), rr(-0.012, 0.012), rr(-0.012, 0.012))
		var dmg := 10.0 if s.side == 0 else (7.0 if tg.is_player else 9.0)
		var gp_ := gun_pos(s)
		fire_shot(s, gp_, f.normalized(), 1300.0, dmg, 0.35, 28.0, Color(0.3, 0.72, 1) if s.side == 0 else Color(0.62, 0.22, 1), 1.6)
		if gp_.distance_squared_to(cam.global_position) < 2500.0 * 2500.0:
			sfx_play("blaster" if s.side == 0 else "enemy_blaster", gp_, -8.0, 0.06, 160.0)

func ai_fighter(s: BShip, dt: float) -> void:
	var d := s.d
	var o: Dictionary = (s.order if s.order.is_empty() else active_order(s))
	s.mt -= dt
	var tg := s.tgt
	var old_tg := s.tgt
	var spd := s.spd if s.spd > 0.0 else float(d["spd"])
	if not o.is_empty() and (o["type"] == "move" or o["type"] == "hold"):   # 移動／固守：前往集結點，在附近巡邏並攔截 2.5 km 內的敵機
		var wp: Vector3 = s.home if o["type"] == "hold" else (o["pos"] as Vector3)
		if o["type"] == "hold" and not o.has("set"):
			o["set"] = true
			s.home = s.pos
			wp = s.pos
		var near := near_of(wp, 1, 2500.0)
		if near != null:
			tg = near
			s.tgt = near
		elif tg != null and (tg.dead or tg.pos.distance_to(wp) > 3200.0):
			tg = null
			s.tgt = null
		if tg == null:
			if wp.distance_to(s.pos) > 700.0:
				turn_toward(s, wp, dt, float(d["turn"]))
				move_fwd(s, spd, dt)
			else:
				s.h += 0.45 * dt
				s.roll += (-0.5 - s.roll) * dt * 2.0
				move_fwd(s, spd * 0.7, dt)
			return
	elif not o.is_empty() and (o["type"] == "focus" or o["type"] == "tomb"):
		tg = (_tomb_target(s.pos) if o["type"] == "tomb" else o["tgt"])
		s.tgt = tg
	elif not o.is_empty() and o["type"] == "charge":
		if tg == null or tg.dead or s.mt <= 0.0:
			tg = near_of(s.pos, 1, 14000.0, B_BIG)
			if tg == null:
				tg = near_of(s.pos, 1, 14000.0)
			s.tgt = tg
			s.mt = rr(3, 6)
	elif tg == null or tg.dead or (s.mt <= 0.0 and s.mode == 0 and randf() < 0.02):
		if s.side == 0:
			tg = s.aw_tgt if (s.aw_tgt != null and not s.aw_tgt.dead) else null
			if tg == null:
				tg = near_of(s.pos, 1, 6000.0, B_FLY)
			if tg == null:
				tg = near_of(s.pos, 1, 9000.0)
		else:
			var pf: BShip = null
			if role == "pilot" and not pl.is_empty() and not pl["dead"] and randf() < 0.18:
				pf = pl["ship"]
			tg = pf
			if tg == null and randf() < 0.12:
				tg = _awacs_unit()
			if tg == null and randf() < 0.45:
				tg = near_of(s.pos, 0, 4000.0, B_FG)
			if tg == null:
				tg = near_of(s.pos, 0, 9000.0, B_BIG)
			if tg == null:
				tg = near_of(s.pos, 0, 12000.0)
		if s.side == 0 and tg != null and tg != old_tg:
			radio_say(s, "lock")
		s.tgt = tg
		s.mt = rr(4, 9)
	if tg == null:
		turn_toward(s, s.pos + Vector3(sin(s.h), 0, cos(s.h)) * 500.0, dt, 0.5)
		move_fwd(s, spd * 0.7, dt)
		return
	var dist := s.pos.distance_to(tg.pos)
	var big: bool = tg.is_tomb or float(tg.d["hp"]) > 1000.0
	if s.mode == 1:   # 突破後脫離：朝隨機方向拉開再回頭
		turn_toward(s, s.bpos, dt, float(d["turn"]))
		move_fwd(s, spd * 1.1, dt)
		s.mt -= dt
		if s.pos.distance_to(s.bpos) < 300.0 or s.mt < -5.0:
			s.mode = 0
			s.mt = 0.0
		if tomb_on and s.side == 0:
			exclude(s, aura() - 300.0)
		return
	var err := 0.0
	if core != null:   # Build 75：預判、轉向、前進合成一次 C++ 呼叫（算式與下面相同）
		var sr: Transform3D = core.steer(s.pos, Vector3(s.h, s.p, s.roll), tg.pos, tg.vel, Vector4(760.0 if big else 1300.0, float(d["turn"]), spd, dt))
		var sa := sr.basis.x
		s.h = sa.x
		s.p = sa.y
		s.roll = sa.z
		s.vel = sr.basis.y
		err = sr.basis.z.x
		s.pos = sr.origin
	else:
		var aim := lead_point(s.pos, tg, 760.0 if big else 1300.0)
		err = turn_toward(s, aim, dt, float(d["turn"]))
		move_fwd(s, spd * 0.9 if dist < 260.0 else spd, dt)
	if tomb_on and s.side == 0:
		exclude(s, aura() - 300.0)
	if err < 0.1 and dist < (1100.0 if big else 900.0):
		fighter_fire(s, tg, dt)
		if gt - s.pursued > 14.0:
			s.pursued = gt
			if s.side == 0:
				radio_say(s, "pursue")
	else:
		s.cd -= dt
	if dist < (tg.rad * 0.7 + 90.0 if big else 120.0):
		s.mode = 1
		s.bpos = s.pos + Vector3(rr(-1, 1) * 900.0, rr(-1, 1) * 500.0, rr(-1, 1) * 900.0) + fwd_of(s) * 500.0
		s.mt = 0.0

func ally_cap_target(s: BShip) -> BShip:
	if s.aw_tgt != null and not s.aw_tgt.dead and s.pos.distance_to(s.aw_tgt.pos) < 12000.0:
		return s.aw_tgt
	var t := near_of(s.pos, 1, 12000.0, B_BIG)
	if t == null:
		t = near_of(s.pos, 1, 12000.0)
	return t

func ai_capital(s: BShip, dt: float) -> void:
	if s.kind == "orb":   # 王蟲的水晶球由 swarm.gd 操縱
		return
	var d := s.d
	var o: Dictionary = active_order(s) if s.side == 0 else {}
	s.mt -= dt
	var fire_target: BShip = null
	if s.side == 0:
		var want := Vector3.ZERO
		var sp := float(d["spd"])
		var face_pos := Vector3.ZERO
		var has_face := false
		if s.mt <= 0.0:
			s.tgt = ally_cap_target(s)
			s.mt = rr(2.5, 4.5)
		var auto: BShip = s.tgt if (s.tgt != null and not s.tgt.dead) else null
		var lat := float((s.id % 7) - 3) * 160.0
		if s.rally > 0.0 and o.is_empty() and gt < s.rally and s.pos.distance_to(s.home) > 450.0:   # 增援剛抵達：先靠攏到螺絲咕姆／空間站身邊
			var dd := s.home - s.pos
			var l := dd.length()
			want = dd / maxf(l, 0.001)
			sp = minf(sp * 1.3, l * 0.4 + 2.0)
			face_pos = auto.pos if auto != null else s.home
			has_face = true
		elif not o.is_empty() and o["type"] == "move":
			var mv: Vector3 = (o["pos"] as Vector3) - s.pos
			var ml := mv.length()
			if ml > 140.0:
				want = mv / ml
				sp = minf(sp, ml * 0.3 + 1.0)
				face_pos = auto.pos if (auto != null and s.pos.distance_to(auto.pos) < float(d["range"]) * 1.1) else (o["pos"] as Vector3)
			else:
				sp = 0.0
				face_pos = auto.pos if auto != null else s.pos + fwd_of(s) * 100.0
			has_face = true
		elif not o.is_empty() and o["type"] == "hold":
			sp = 0.0
			face_pos = auto.pos if auto != null else s.pos + fwd_of(s) * 100.0
			has_face = true
		elif not o.is_empty():
			var tg: BShip = _tomb_target(s.pos) if o["type"] == "tomb" else (o["tgt"] if o["type"] == "focus" else auto)
			if tg != null:
				var dv := tg.pos - s.pos
				var dist := maxf(dv.length(), 0.001)
				var engage := float(d["range"]) * (0.4 if o["type"] == "charge" else 0.6) + tg.rad * 0.5
				if o["type"] == "tomb" and (s.pos - TOMB_POS).length() < aura() + s.rad * 0.5 + 60.0:
					sp = 0.0
				elif dist > engage:
					want = dv / dist + Vector3(-dv.z, 0, dv.x) / dist * lat / dist
					if o["type"] == "charge":
						sp *= 1.25
				else:
					var side := 1.0 if s.id % 2 == 1 else -1.0
					want = Vector3(-dv.z / dist * side, (engage - dist) / engage * 0.5, dv.x / dist * side)
					sp *= 0.35
				face_pos = tg.pos
				has_face = true
				fire_target = tg
		elif auto != null:   # 預設：主動前壓，到有效射程後繞著目標側移
			var dv2 := auto.pos - s.pos
			var dist2 := maxf(dv2.length(), 0.001)
			var engage2 := float(d["range"]) * 0.55 + auto.rad * 0.6
			if dist2 > engage2:
				want = dv2 / dist2 + Vector3(-dv2.z, 0, dv2.x) / dist2 * lat / dist2
			else:
				var side2 := 1.0 if s.id % 2 == 1 else -1.0
				want = Vector3(-dv2.z / dist2 * side2, (engage2 - dist2) / engage2 * 0.5, dv2.x / dist2 * side2)
				sp *= 0.35
			face_pos = auto.pos
			has_face = true
		else:
			var hv := s.home - s.pos
			var hl := maxf(hv.length(), 0.001)
			want = hv / hl
			sp = minf(sp, hl * 0.3)
			var tt := near_of(s.pos, 1, 1e9)
			face_pos = tt.pos if tt != null else TOMB_POS
			has_face = true
		if has_face:
			turn_toward(s, face_pos, dt, float(d["turn"]))
		var kk := 1.0 - exp(-dt * 0.5)
		s.vel += (want * sp - s.vel) * kk
		s.pos += s.vel * dt
		s.p *= 0.99
		exclude(s, aura() + s.rad * 0.5)
	else:   # 反物質軍團：朝最近的聯軍大艦推進，接近後減速
		if s.mt <= 0.0:
			s.tgt = near_of(s.pos, 0, 14000.0, B_BIG)
			s.mt = 6.0
		var tg2 := s.tgt if (s.tgt != null and not s.tgt.dead) else null
		if tg2 != null:
			var dist3 := s.pos.distance_to(tg2.pos)
			var sp3 := float(d["spd"]) if dist3 > 1500.0 else float(d["spd"]) * 0.3
			if core != null:   # 同戰機：轉向與前進合成一次呼叫（不預判）
				var sr: Transform3D = core.steer(s.pos, Vector3(s.h, s.p, s.roll), tg2.pos, Vector3.ZERO, Vector4(0.0, float(d["turn"]), sp3, dt))
				var sa := sr.basis.x
				s.h = sa.x
				s.p = sa.y
				s.roll = sa.z
				s.vel = sr.basis.y
				s.pos = sr.origin
			else:
				turn_toward(s, tg2.pos, dt, float(d["turn"]))
				move_fwd(s, sp3, dt)
		else:
			move_fwd(s, float(d["spd"]) * 0.5, dt)
	if d.get("noGun", false) or s == gun_ship:
		return
	# 光束砲／光束泡
	s.bcd = (randf() * 2.0 if s.bcd < 0.0 else s.bcd) - dt
	if d.get("bubble", false) and s.bcd <= 0.0:
		s.bcd = float(d["cd"]) * rr(0.8, 1.2)
		var bt: BShip = fire_target if (fire_target != null and fire_target.is_tomb) else _bubble_target(s, float(d["range"]) * 1.15)
		if bt != null:
			_launch_bubble(s, bt)
	s.bmcd = (randf() * 2.0 if s.bmcd < 0.0 else s.bmcd) - dt
	if d.has("beam") and s.bmcd <= 0.0:
		var spec: Dictionary = d["beam"]
		s.bmcd = float(spec["cd"]) * rr(0.8, 1.25)
		var range_ := float(d["range"]) * 1.25
		for v in range(int(spec["n"])):
			var tg3: BShip = null
			if fire_target != null and fire_target.d["cls"] != "fgt" and s.pos.distance_to(fire_target.pos) < range_:
				tg3 = fire_target
			if tg3 == null and not (not o.is_empty() and (o["type"] == "focus" or o["type"] == "tomb")):
				if s.aw_tgt != null and not s.aw_tgt.dead and s.aw_tgt.d["cls"] != "fgt" and randf() < 0.6 and s.pos.distance_to(s.aw_tgt.pos) < range_:
					tg3 = s.aw_tgt
				else:
					tg3 = rand_big(s.pos, 1 - s.side, range_)
				if tg3 == null and s.side == 0 and tomb_on:
					var tt2 := _tomb_target(s.pos)
					if s.pos.distance_to(tt2.pos) < range_:
						tg3 = tt2
			if tg3 != null:
				_fire_beam(s, tg3, spec)
	# 飛彈齊射（仙舟無畏艦）
	if d.has("msl"):
		s.mcd = (randf() * 3.0 if s.mcd < 0.0 else s.mcd) - dt
		if s.mcd <= 0.0:
			var ms: Dictionary = d["msl"]
			s.mcd = float(ms["cd"]) * rr(0.8, 1.2)
			var rg := float(d["range"]) * float(ms.get("k", 1.4))
			var tg4: BShip = null
			if fire_target != null and fire_target.d["cls"] != "fgt" and not fire_target.is_tomb and s.pos.distance_to(fire_target.pos) < rg:
				tg4 = fire_target
			if tg4 == null:
				if s.aw_tgt != null and not s.aw_tgt.dead and s.aw_tgt.d["cls"] != "fgt" and s.pos.distance_to(s.aw_tgt.pos) < rg:
					tg4 = s.aw_tgt
				else:
					tg4 = rand_big(s.pos, 1 - s.side, rg)
			if tg4 != null:
				_fire_ship_missiles(s, tg4, ms)
	if d.has("flak") and (swarm == null or s.side == 1):
		flak.step(s, dt)

## 爆炸往哪邊噴：大艦＝命中點的外殼法線（橢球），小艇＝飛行方向
func hull_out(s: BShip, p: Vector3) -> Vector3:
	if s.d["hp"] <= 1000.0:
		return s.vel.normalized()
	var bs := basis_of(s)
	var e := hull_ext(s).max(Vector3.ONE * s.rad * 0.12)
	return (bs * ((bs.transposed() * (p - s.pos)) / (e * e))).normalized()

func hull_ext(s: BShip) -> Vector3:   # 艦體半長（公尺，艦體座標）
	var f: Dictionary = fleets.get(s.kind, {})
	if f.is_empty():
		return Vector3.ONE * s.rad * 0.4
	return (f["size"] as Vector3) * (float(f["sc"]) * s.k * 0.46)

func _awacs_unit() -> BShip:
	for a in allies:
		if a.kind == "awacs" and not a.dead:
			return a
	return null

func ai_awacs(s: BShip, dt: float) -> void:
	var base := TOMB_POS + Vector3(0, 0, 8200)
	for a in allies:
		if a.kind == "hss" and not a.dead:
			base = a.pos
	var away := (base - TOMB_POS).normalized()
	var t := base + away * 2600.0 + Vector3(sin(gt * 0.03 + s.id) * 900.0, 300.0, cos(gt * 0.03 + s.id) * 900.0)
	var near := near_of(s.pos, 1, 3000.0)
	if near != null:
		t = s.pos + (s.pos - near.pos).normalized() * 2000.0
	turn_toward(s, t, dt, float(s.d["turn"]))
	move_fwd(s, float(s.d["spd"]) * (1.2 if near != null else 0.6), dt)

# 球體太大，一般的互相排斥不夠：戰機、玩家、大艦一律推到球殼外
func moon_push(pos: Vector3, pad: float) -> Vector3:
	if moon_ship == null or moon_ship.dead:
		return pos
	var dv := pos - moon_ship.pos
	var mn := moon_ship.rad * 1.05 + pad
	if dv.length_squared() >= mn * mn or dv.length_squared() < 1.0:
		return pos
	return moon_ship.pos + dv.normalized() * mn

func _separate_caps() -> void:
	var L: Array = []
	for list in [allies, enemies]:
		for s in list:
			if not s.dead and float(s.d["hp"]) > 1000.0:
				L.append(s)
	for i in range(tick_n % 5, L.size(), 5):   # Build 67：每幀只處理五分之一
		var a: BShip = L[i]
		if a == moon_ship:
			continue
		var ap: Vector3 = a.pos
		var ar: float = a.rad
		for j in range(i + 1, L.size()):
			var b: BShip = L[j]
			var dv := b.pos - ap
			var mn := (ar + b.rad) * 0.85
			var d2 := dv.length_squared()
			if d2 < mn * mn and d2 > 1.0 and b != moon_ship:
				var dd := sqrt(d2)
				var push := (mn - dd) * 0.42 / dd
				a.pos -= dv * push
				ap = a.pos
				b.pos += dv * push
	for list in [allies, enemies]:
		for ui in range(tick_n % 5, list.size(), 5):
			var u: BShip = list[ui]
			if u != moon_ship and not u.dead and not u.is_player:
				u.pos = moon_push(u.pos, u.rad)

# ───────────── 光束砲、飛彈、光束泡 ─────────────
func _fire_beam(s: BShip, tg: BShip, spec: Dictionary) -> void:
	var away := (s.pos - tg.pos).normalized()
	var rrad := maxf(tg.rad, 10.0) * 0.75
	var off := away * rrad + Vector3(rr(-1, 1) * rrad * 0.45, rr(-1, 1) * rrad * 0.4, rr(-1, 1) * rrad * 0.45)
	if tg.hp_max > 1000.0 and not tg.is_tomb and tg.kind != "moon":   # Build 95：命中點分散到整個艦身（同網頁），再往射手那一側推出去
		var e := hull_ext(tg)
		off = basis_of(tg) * Vector3(rr(-0.5, 0.5) * e.x, rr(-0.4, 0.4) * e.y, rr(-0.95, 0.95) * e.z) + away * minf(e.x, e.y)
	var col: Color = spec["col"]
	var bb := BBeam.new()
	bb.s = s
	bb.tg = tg
	bb.w = spec["w"]
	bb.col = col
	bb.dmg = float(spec["dmg"]) * BEAM_TICK / BEAM_DUR
	bb.off = off
	if tg.bug:   # Build 100：打蟲的光束固定方向、慢慢掃；巡洋艦級打穿兩三隻，旗艦級（主砲）打穿路徑上一整排
		bb.sw = swarm.t_beam if s.d["cls"] == "cap" else 3
		bb.off = tg.pos
		bb.drift = FxCore.rdir() * 26.0
	bbeams.append(bb)
	_flash(gun_pos(s), float(spec["w"]) * 7.0, 0.4, spec["col"])
	sfx_play("cannon", s.pos, -4.0, 0.3, 700.0)
	if s == gun_ship:   # 能量海嘯只給砲手操作的艦與旗艦級
		sfx_play("beam_fire", null, -2.0, 1.2)
	elif s.d["cls"] == "cap":
		sfx_play("beam_fire", s.pos, 0.0, 1.6, 1500.0)

const BEAM_DUR := 2.0
const BEAM_TICK := 0.2

class BBeam:   # Build 94：光束（原本是字典，每幀查十幾次欄位名稱）
	var s: BShip
	var tg: BShip
	var w := 1.0
	var dmg := 0.0
	var age := 0.0
	var tick := 0.0
	var off := Vector3.ZERO
	var vis := -1
	var col := Color.WHITE
	var trk: Array = []        # Build 94：命中點在船殼上的拖行路徑
	var trk_on := false
	var burn := {}
	var sw := 0                # Build 100：還能打穿幾隻蟲（0＝不是打蟲的光束）
	var drift := Vector3.ZERO
	var fx_t := 0.0

func _step_beams(dt: float) -> void:
	var cp := cam.global_position
	var n := 0
	var i := bbeams.size() - 1
	while i >= 0:
		var b: BBeam = bbeams[i]
		var s: BShip = b.s
		var tg: BShip = b.tg
		var end := s.dead or (tg.dead and not tg.is_tomb and b.sw == 0 and not tg.bug) or b.age + dt > BEAM_DUR
		if end:
			if not b.burn.is_empty() and not tg.dead:
				hdmg.burn_end(tg, b.burn)
			bbeams.remove_at(i)
			i -= 1
			continue
		b.age += dt
		if tg.is_tomb:
			_tomb_target(s.pos)
		var tp := tg.pos + b.off
		var nrm := Vector3.ZERO
		if tg.bug:
			b.off += b.drift * dt
			var g0 := s.pos + fwd_of(s) * s.rad * 0.5
			tp = g0 + (b.off - g0).normalized() * float(s.d["range"]) * 1.25
		if not tg.is_tomb and tg.hp_max > 1000.0:   # Build 94：命中點貼著船殼慢慢拖行，留下熔痕
			if not b.trk_on:
				b.trk_on = true
				if tp.distance_squared_to(cp) < 3.0e7 + tg.rad * tg.rad:   # 五公里外看不到拖行，省下來
					b.trk = hdmg.track(tg, tp, clampf(hull_ext(tg).z / .23 * .11, 18.0, 120.0))
			if not b.trk.is_empty():
				var u := minf(1.0, b.age / BEAM_DUR)
				var h: Array = hdmg.track_at(tg, b.trk, u)
				tp = h[0]
				nrm = h[1]
				if b.burn.is_empty() and tg.sh <= 0.0 and u < 0.9:
					b.burn = hdmg.burn(tg, b.trk, u, BEAM_DUR - b.age, maxf(1.2, b.w * 0.22))
		var gp := s.pos + fwd_of(s) * s.rad * 0.5
		var age := b.age
		var k := age / 0.15 if age < 0.15 else (maxf(0.05, (BEAM_DUR - age) / 0.25) if age > BEAM_DUR - 0.25 else 1.0)
		var dv := tp - gp
		var l := dv.length()
		var dir := dv / maxf(l, 0.001)
		if n < BEAM_MAX:
			var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
			var lb := Basis.looking_at(dir, up)
			var w := b.w * k * (1.0 + sin(gt * 40.0 + s.id) * 0.12)
			beam_mm.set_instance_transform(n, Transform3D(Basis(lb.x * w, lb.z * l, -lb.y * w), gp + dv * 0.5))
			beam_mm.set_instance_color(n, b.col)
			n += 1
		b.fx_t -= dt
		if b.fx_t <= 0.0:   # 砲口與命中點的光；近處再甩出慢速熔滴
			var dc := tp.distance_to(cp)
			b.fx_t = 0.07 if dc < 3000.0 else (0.12 if dc < 6000.0 else 0.2)
			fxc.emit(gp, s.vel, Color(b.col.r, b.col.g, b.col.b) * 0.8, b.w * 1.1 * k, b.fx_t + 0.04, 0.0, 1)
			fxc.emit(tp, tg.vel, Color(b.col.r * 0.6 + 0.5, b.col.g * 0.6 + 0.5, b.col.b * 0.6 + 0.5), maxf(2.5, b.w * 0.45), b.fx_t + 0.04, 0.0, 1)
			if dc < 6000.0:   # 電焊般的細碎火花（同網頁 weldSparks）：往表面外噴，速度差很大；遠處減量、放大
				var N := nrm if nrm != Vector3.ZERO else -dir
				var far := clampf(1600.0 / (dc + 1.0), 0.15, 1.0)
				for q in range(1 + int(7.0 * far)):
					var v := (N * rr(0.2, 1.1) + FxCore.rdir()).normalized()
					if v.dot(N) < 0.0:
						v = -v
					var hue := randf()
					var c := Color(b.col.r * 2.2 + 0.2, b.col.g * 2.2 + 0.2, b.col.b * 2.2 + 0.2) if hue < 0.6 else (Color(2.4, 2.4, 2.4) if hue < 0.8 else Color(3.0, 1.7, 0.6))
					fxc.emit(tp, tg.vel + v * b.w * (rr(14.0, 30.0) if randf() < 0.2 else rr(3.0, 18.0)), c, maxf(0.8, b.w * rr(0.05, 0.1)) / sqrt(far), rr(0.35, 1.1), 1.6, 3)
				if not b.burn.is_empty() and dc < 4500.0:   # 甩出來的熔滴：慢、飄得久
					fxc.emit(tp, tg.vel + N * rr(4.0, 16.0) + FxCore.rdir() * 8.0, Color(1.7, 0.7, 3.0) if tg.side == 1 else Color(3.0, 1.3, 0.3), b.w * rr(0.08, 0.15), rr(1.1, 2.4), 0.5, 3)
		b.tick += dt
		if b.tick >= BEAM_TICK:
			b.tick -= BEAM_TICK
			if tg.bug:
				if b.sw > 0:
					b.sw -= int(core.swarm_ray(gp, dir, l, b.w * 0.6 + 2.0, b.sw, s == gun_ship))
			elif tg.is_tomb:
				iron_dmg += b.dmg
			else:
				damage(tg, b.dmg, tp, s)
		i -= 1
	beam_mm.visible_instance_count = n

func _fire_ship_missiles(s: BShip, tg: BShip, spec: Dictionary) -> void:
	# 垂直發射：從艦背沿艦艇「上方」冷發射，再二段點火轉向目標（網頁版 v2 的 fireShipMissiles）
	for i in range(int(spec["n"])):
		get_tree().create_timer(i * 0.12).timeout.connect(func():
			if s.dead or tg.dead:
				return
			var bs := basis_of(s)
			var up := bs.y
			var o := s.pos + bs.x * (rr(-0.6, 0.6) * s.rad * 0.5) + bs.z * (rr(-0.55, 0.55) * s.rad * 0.7) + up * (s.rad * 0.3)
			up = (up + bs.x * rr(-0.1, 0.1) + bs.z * rr(-0.1, 0.1)).normalized()   # 微小散布，齊射時呈扇形
			var m := BShot.new()
			m.pos = o
			m.fwd = up
			m.vel = up * 130.0
			m.spd = 130.0
			m.life = 18.0
			m.big = true
			m.homing = true
			m.vls = true
			m.stage = 0
			m.t1 = rr(0.6, 0.85)
			m.cold = rr(110.0, 150.0)
			m.up = up
			m.dv = s.vel
			m.dmg = float(spec["dmg"]) * (enemy_dmg if s.side == 1 else 1.0)
			m.side = s.side
			m.src = s
			m.tgt = tg
			m.w = 6.0
			m.len = 40.0
			m.col = Color(0.8, 0.82, 0.88)
			add_missile(m)
			_flash(o, 55.0, 0.22, Color(0.9, 0.92, 1.0))
			fxe.heat_ring(o, 18.0)
			sfx_play("missile_launch", o, -5.0, 0.18, 700.0))

func _bubble_target(s: BShip, range_: float) -> BShip:
	if core != null and core_n > 0:
		var i: int = core.cluster(s.pos, 1, range_)
		return core_ships[i] if i >= 0 and not (core_ships[i] as BShip).dead else null
	var best: BShip = null
	var bs := -1
	for k in range(14):
		if enemies.is_empty():
			break
		var e: BShip = enemies[randi() % enemies.size()]
		if e.dead or s.pos.distance_to(e.pos) > range_:
			continue
		var n := 0
		for q in enemies:
			if not q.dead and q.pos.distance_to(e.pos) < 900.0:
				n += 1 if q.d["cls"] == "fgt" else 4
		if n > bs:
			bs = n
			best = e
	return best

func _launch_bubble(s: BShip, tg: BShip) -> void:
	var lp := _tomb_target(s.pos).pos if tg.is_tomb else lead_point(s.pos, tg, 300.0)
	bubbles.append({"pos": s.pos, "tgt": lp, "tomb": tg.is_tomb, "spd": 300.0, "age": 0.0, "src": s, "r": 950.0, "dmg": 15000.0, "node": _make_bubble_node()})
	_flash(s.pos, 600.0, 0.5, Color(1, 0.85, 0.35))

func _make_bubble_node() -> Node3D:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 50.0
	sm.height = 100.0
	mi.mesh = sm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(3.0, 2.2, 0.8)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi

func _step_bubbles(dt: float) -> void:
	var i := bubbles.size() - 1
	while i >= 0:
		var b: Dictionary = bubbles[i]
		b["age"] += dt
		var dv: Vector3 = b["tgt"] - b["pos"]
		var d := dv.length()
		if d <= float(b["spd"]) * dt + 20.0:
			_detonate_bubble(b)
			(b["node"] as Node3D).queue_free()
			bubbles.remove_at(i)
			i -= 1
			continue
		b["pos"] += dv / d * float(b["spd"]) * dt
		(b["node"] as Node3D).global_position = b["pos"]
		if b["age"] > 40.0:
			(b["node"] as Node3D).queue_free()
			bubbles.remove_at(i)
		i -= 1

func _detonate_bubble(b: Dictionary) -> void:
	var p: Vector3 = b["pos"]
	Explosion.spawn(self, p, 260.0, 0, 0, false)
	_flash(p, float(b["r"]) * 2.0, 0.6, Color(1, 0.8, 0.4))
	if b["tomb"]:
		iron_dmg += 9000.0
		return
	for e in enemies:
		if e.dead:
			continue
		var dd: float = e.pos.distance_to(p)
		if dd < float(b["r"]) + e.rad:
			damage(e, float(b["dmg"]) * (1.0 - dd / (float(b["r"]) + e.rad)) + 900.0, e.pos, b["src"])

# ───────────── 預警機資料鏈 ─────────────
## Build 68：逐艦挑目標很花時間（艦數×敵數），排成佇列、分攤到約 20 幀，不再每兩秒頓一下
var alloc_q: Array = []
func _alloc_step() -> void:
	for i_ in range(mini(alloc_q.size(), 5)):
		var u: BShip = alloc_q.pop_back()
		if u.dead or u.is_player:
			continue
		var rng_ := 2600.0 if is_fg(u.kind) else float(u.d.get("range", 2000.0)) * 1.3
		var best: BShip = null
		var bs := -1e9
		for e in enemies:
			if e.dead:
				continue
			var dist: float = u.pos.distance_to(e.pos)
			if dist > rng_:
				continue
			var capacity := maxf(1.0, ceilf(e.hp / (400.0 if is_fg(u.kind) else 4000.0)))
			var score: float = e.threat * 0.6 - dist / rng_ * 20.0 - (e.load_n / capacity) * 25.0 - (15.0 if (is_fg(u.kind) and e.d["hp"] > 1000.0) else 0.0)
			if score > bs:
				bs = score
				best = e
		u.aw_tgt = best
		if best != null:
			best.load_n += 1

func _allocate_targets() -> void:
	var A := _awacs_unit()
	alloc_q.clear()
	if A == null:
		for u in allies:
			u.aw_tgt = null
		pl["suggest"] = null
		return
	var hvt: Array = []
	for a in allies:
		if not a.dead and (a.kind == "hss" or a.kind == "moon" or a.kind == "awacs"):
			hvt.append(a)
	for e in enemies:
		if e.dead:
			continue
		e.load_n = 0
		var near := 1e9
		for h in hvt:
			near = minf(near, e.pos.distance_to(h.pos))
		e.threat = (45.0 if e.kind == "whale" else 12.0) + 40.0 * clampf(1.0 - near / 5000.0, 0.0, 1.0) + (10.0 if (e.tgt != null and e.tgt.d["hp"] > 10000.0) else 0.0)
	var units: Array = []
	for u in allies:
		if not u.dead and not u.is_player and u.kind != "awacs" and active_order(u).is_empty():
			units.append(u)
	units.shuffle()
	alloc_q = units
	var best2: BShip = null
	var bs2 := -1e9
	var ppos: Vector3 = (pl["ship"] as BShip).pos
	for e in enemies:
		if e.dead:
			continue
		var dist2: float = ppos.distance_to(e.pos)
		if dist2 > 5200.0:
			continue
		var sc: float = e.threat - dist2 / 80.0
		if sc > bs2:
			bs2 = sc
			best2 = e
	pl["suggest"] = best2

# ───────────── 玩家 ─────────────
func _k(key: int) -> bool:
	return control and not walking() and not cine.on and Input.is_key_pressed(key)

func _mb(btn: int) -> bool:
	return control and not walking() and not cine.on and Input.is_mouse_button_pressed(btn)

func _step_player(dt: float) -> void:
	if pl.is_empty() or role != "pilot":
		return
	var P := pl
	var s: BShip = P["ship"]
	if P["dead"]:
		if fp_done or doom > 0:   # 結局：不再重新起飛
			return
		P["respawn"] -= dt
		if P["respawn"] <= 0.0:
			_spawn_player(true)
		return
	if cine.on:   # 電影鏡頭播放中：玩家的機體不動作
		mouse_dx = 0.0
		mouse_dy = 0.0
		if launch.on:
			return
	if death.on:
		death.step(dt)
		return
	if launch.on:
		launch.step(dt)
		return
	if walk.on:   # 飛行中起身：戰機保持航向，不能操作
		walk.step(dt)
		mouse_dx = 0.0
		mouse_dy = 0.0
	if launch.land_step(dt):
		return
	if autoplay:   # 測試用：自動鎖定最近敵機、對準並開火
		var tg_: BShip = P["target"]
		if tg_ == null or tg_.dead:
			_cycle_target("next")
			tg_ = P["target"]
		if tg_ != null:
			var f_ := (lead_point(s.pos, tg_, 1900.0) - s.pos).normalized()
			s.q = s.q.slerp(Quaternion(Basis.looking_at(-f_, Vector3.UP)), minf(1.0, dt * 3.0))
			P["thr"] = 0.5
	var sens := 0.0016 * mouse_sens
	var inv := -1.0 if P["invert"] else 1.0
	var tx := clampf(mouse_dy * sens / dt * inv, -1.7, 1.7) if control else 0.0
	var ty := clampf(-mouse_dx * sens / dt, -1.5, 1.5) if control else 0.0
	mouse_dx = 0.0
	mouse_dy = 0.0
	if _k(KEY_UP): tx += -1.2 * inv
	if _k(KEY_DOWN): tx += 1.2 * inv
	if _k(KEY_LEFT): ty += 1.1
	if _k(KEY_RIGHT): ty -= 1.1
	var tz := ((1.0 if _k(KEY_E) else 0.0) - (1.0 if _k(KEY_Q) else 0.0)) * 2.0
	var kk := 1.0 - exp(-dt * 7.0)
	var w: Vector3 = P["w"]
	w.x += (tx - w.x) * kk
	w.y += (ty - w.y) * kk
	w.z += (tz - w.z) * kk
	P["w"] = w
	var q: Quaternion = s.q
	q = q * Quaternion(Vector3.RIGHT, w.x * dt)
	q = q * Quaternion(Vector3.UP, w.y * dt)
	q = q * Quaternion(Vector3.BACK, w.z * dt)
	s.q = q.normalized()
	var bas := Basis(s.q)
	if _k(KEY_W): P["thr"] = minf(1.0, P["thr"] + dt * 0.5)
	if _k(KEY_S): P["thr"] = maxf(0.0, P["thr"] - dt * 0.5)
	if _k(KEY_X): P["thr"] = maxf(0.0, P["thr"] - dt * 2.5)
	var was_boost: bool = P["boost"]
	P["boost"] = _k(KEY_SHIFT) and P["energy"] > 4.0 and P["thr"] > 0.05
	if P["boost"] and not was_boost:
		sfx_play("afterburner", null, -4.0)
	P["energy"] = clampf(P["energy"] + (-26.0 if P["boost"] else 11.0) * dt, 0.0, 100.0)
	var vt: float = P["thr"] * 170.0 * (2.4 if P["boost"] else 1.0)
	var sx := ((1.0 if _k(KEY_A) else 0.0) - (1.0 if _k(KEY_D) else 0.0)) * 55.0
	var sy := ((1.0 if _k(KEY_R) else 0.0) - (1.0 if _k(KEY_F) else 0.0)) * 55.0
	var want: Vector3 = bas * Vector3(sx, sy, vt)
	var vel: Vector3 = P["vel"]
	if P["assist"]:
		vel = vel.lerp(want, 1.0 - exp(-dt * (2.4 if _k(KEY_X) else 1.1)))
	else:
		vel += (bas * Vector3(sx * 0.6, sy * 0.6, P["thr"] * 90.0 * (2.4 if P["boost"] else 1.0))) * dt
		if vel.length() > 420.0:
			vel = vel.normalized() * 420.0
	var pos: Vector3 = s.pos + vel * dt
	var from_tomb := pos - TOMB_POS
	if from_tomb.length() > ARENA_R:
		vel -= from_tomb.normalized() * 140.0 * dt
		P["msg"] = "LEAVING BATTLE AREA · TURN BACK"
	elif tomb_on and from_tomb.length() < TOMB_AURA:
		vel += from_tomb.normalized() * 220.0 * dt
		P["msg"] = "IRONTOMB EXCLUSION ZONE · TURN BACK"
	else:
		P["msg"] = ""
	var mp := moon_push(pos, 25.0)
	if mp != pos:   # 貼著球殼滑行
		var nrm := (mp - moon_ship.pos).normalized()
		vel -= nrm * minf(vel.dot(nrm), 0.0)
		pos = mp
	P["vel"] = vel
	s.pos = pos
	s.vel = vel
	if P["hull"] < P["hull_max"] * 0.35:
		sfx_play("alarm", null, -8.0, 1.4)
	if gt - float(P["last_hit"]) > 4.0:
		P["shield"] = minf(P["shield_max"], P["shield"] + 55.0 * dt)
	P["heat"] = clampf(P["heat"] + 24.0 * dt, 0.0, 100.0)
	P["fire_cd"] -= dt
	P["msl_cd"] -= dt
	P["sup_cd"] -= dt
	_step_resupply(dt)
	var firing := is_firing()
	if firing and P["fire_cd"] <= 0.0 and P["heat"] > 8.0:
		_player_fire()
	if (_mb(MOUSE_BUTTON_RIGHT) or _k(KEY_CTRL)) and P["msl_cd"] <= 0.0:
		_player_missile()
	cam_shake *= exp(-dt * 5.0)

var gun_side := 0
func _player_fire() -> void:
	var P := pl
	var s: BShip = P["ship"]
	P["fire_cd"] = 0.11
	P["heat"] -= 3.2
	gun_side = (gun_side + 1) % 4
	sfx_play("blaster", null, -6.0, 0.05)
	var bas := Basis(s.q)
	var f := bas.z
	var gun := s.pos + bas.z * 8.0 + bas.x * (-3.0 if gun_side < 2 else 3.0) + bas.y * (-1.0 if gun_side % 2 == 0 else 1.0)
	var tp := s.pos + f * 900.0
	var tgt: BShip = P["target"]
	if tgt != null and not tgt.dead:
		var l := lead_point(gun, tgt, 1900.0)
		if (l - s.pos).normalized().dot(f) > 0.985:
			tp = l
	fire_shot(s, gun, (tp - gun).normalized(), 1900.0 + (P["vel"] as Vector3).length() * 0.3, 16.0, 0.5, 34.0, Color(0.3, 0.72, 1), 2.1)
	if muzzle == null:   # 砲口閃光：單一短命點光源（不投影），每發重新定位並歸零衰減
		muzzle = OmniLight3D.new()
		muzzle.light_color = Color(0.45, 0.75, 1.0)
		muzzle.omni_range = 90.0
		muzzle.shadow_enabled = false
		muzzle.light_energy = 0.0
		add_child(muzzle)
	muzzle.global_position = gun + f * 3.0
	muzzle.light_energy = 3.0
	if cabin != null and cabin.on:
		cabin.muzzle(s.q.inverse() * (gun - cam.global_position))

func _player_missile() -> void:
	var P := pl
	var tgt: BShip = P["target"]
	if P["missiles"] <= 0 or tgt == null or tgt.dead:
		return
	var s: BShip = P["ship"]
	P["msl_cd"] = 0.8
	P["missiles"] -= 1
	sfx_play("missile_launch", null, -2.0)
	msl_t = gt
	if cabin != null:
		cabin.muzzle(Vector3.ZERO, true)
	var f := Basis(s.q).z
	var m := BShot.new()
	m.pos = s.pos + f * 12.0 - Vector3(0, 3, 0)
	m.vel = P["vel"]
	m.fwd = f
	m.spd = maxf(150.0, (P["vel"] as Vector3).length())
	m.life = 9.0
	m.dmg = 420.0
	m.homing = true
	m.side = 0
	m.src = s
	m.tgt = tgt
	m.w = 2.0
	m.len = 14.0
	m.col = Color(1.0, 0.6, 0.25)
	add_missile(m)

func _supply_ship() -> BShip:
	var best: BShip = null
	var bd := 1e18
	var pp: Vector3 = (pl["ship"] as BShip).pos
	for a in allies:
		if a.dead or not (a.kind in ["hss", "cap", "xzd"]):
			continue
		var d: float = pp.distance_squared_to(a.pos)
		if d < bd:
			bd = d
			best = a
	return best

func _step_resupply(dt: float) -> void:
	var P := pl
	if P["missiles"] > 2 and not P["need_supply"]:
		P["res_t"] = 0.0
		return
	if P["missiles"] <= 2:
		P["need_supply"] = true
	var sh := _supply_ship()
	P["supply_tgt"] = sh
	if sh == null:
		P["res_t"] = 0.0
		return
	if (pl["ship"] as BShip).pos.distance_to(sh.pos) < sh.rad + 450.0:
		P["res_t"] += dt
		if P["res_t"] >= 2.0:
			P["missiles"] = 8
			P["need_supply"] = false
			P["res_t"] = 0.0
			note("MISSILES RESUPPLIED", 1)
	else:
		P["res_t"] = maxf(0.0, P["res_t"] - dt * 2.0)

var swarm: SwarmFx = null   # Build 100：蟲群任務
var king: BShip = null
var king_end := -1.0
const SWARM_KING_WAVE := 5
func _swarm_begin() -> void:
	if core == null:   # 沒有原生核心就跑不動幾千隻
		say("Native core missing — Swarm mission unavailable, switching to fleet clash.", "缺少原生核心，無法執行蟲群任務，改為會戰。", true)
		game_mode = "clash"
		_spawn_wave()
		return
	swarm = SwarmFx.new()
	add_child(swarm)
	swarm.setup(self)
	_swarm_wave()
	theme_rally(9.0)
	next_wave = gt + 36.0
	say("Long-range sensors are saturated. It is the Swarm — thousands of them. Hold the station.", "遠程感測器全數飽和。是蟲群——成千上萬。守住空間站。", true)

func _swarm_wave() -> void:
	wave += 1
	var n := roundi(swarm.t_n * (1650.0 + swarm.t_grow * mini(wave, 6)) * [0.6, 1.0, 1.35, 1.7][fsc() - 1])
	var face := hss_at if hss_at != Vector3.ZERO else TOMB_POS + Vector3(0, 0, 8200)
	var parts := 3 + mini(wave, 4)
	for i in range(parts):   # 分幾團蟲雲，從正面與兩側壓過來
		var q := face + (ring_pos(1.0, rr(-1.5, 1.5), rr(-0.7, 0.7)) - TOMB_POS) * -rr(4200.0, 6400.0)
		q = face + Vector3(q.x - face.x, q.y - face.y, -absf(q.z - face.z))
		var v := (face - q).normalized() * 120.0
		_void_in(q, i % 2 == 0, func(): if swarm != null: swarm.cloud(q, v, n / parts, (wave - 1) / 2 if i == 0 else 0, rr(260.0, 620.0)))
	if wave > 1:
		theme_rally(3.0)
		say("Swarm wave %d inbound" % wave, "蟲群第 %d 波接近" % wave, true)

func swarm_obj() -> String:
	return str(tr_("objSwarmKing" if king != null and not king.dead else "objSwarm"))

func _swarm_tick(dt: float) -> void:
	if result != "" or swarm == null:
		return
	clash_t += dt
	if gt >= next_wave:
		next_wave = gt + (42.0 if king == null else 60.0)
		if swarm.count() < swarm.cap * 0.8:
			_swarm_wave()
		if wave == SWARM_KING_WAVE and king == null:
			_king_arrive()
	var h: BShip = null
	for a in bigs():
		if a.kind == "hss" and not a.dead:
			h = a
			hss_at = a.pos
	if h == null and clash_t > 3.0 and king_end < 0.0:
		_end_clash("lose")
	elif king != null and king.dead:   # 王蟲死亡：先看牠炸開、蟲群潰散，再進勝利畫面
		if king_end < 0.0:
			king_end = gt + 6.0
			next_wave = gt + 999.0
			void_q.clear()
			core.swarm_scatter()
			say("The Swarm King is down! The Swarm is losing cohesion!", "碎星王蟲倒下！蟲群失去指揮、開始潰散！", false)
			var kp := king.pos
			for i in range(9):
				fxc.later(0.15 + i * 0.36, func():
					var q := kp + FxCore.rdir() * rr(40, 260)
					Explosion.spawn(self, q, rr(90, 200), 1 if i % 2 else 0, -1, true)
					_flash(q, 600.0, 0.5, Color(0.15, 0.6, 1.0))
					if i % 2 == 0:
						boom_sfx(q, 9.0))
			if cine.enabled() and not dying() and not ("--demo-cam" in OS.get_cmdline_user_args()):
				cine.play([{"type": "orbit", "at": {"xf": Transform3D(basis_of(king), kp)}, "dur": 5.4, "d0": 1150.0, "d1": 1500.0, "az": .45, "sweep": .5, "el0": .02, "el1": .16, "fov": [42.0, 50.0], "hand": 1.8, "name": "SKARACABAZ", "dof": 0.0}], {})
		elif gt > king_end:
			_end_clash("win")

func _king_arrive() -> void:   # 登場：巨大虛空裂口、逆光剪影、先睜眼再亮起全身，背後跟著蟲海
	var h: BShip = null
	for a in bigs():
		if a.kind == "hss":
			h = a
	var at := h.pos if h != null else hss_at
	var q := at + Vector3(rr(-900, 900), 500, -5600)
	say("Massive signature breaching — it's the Swarm King!", "偵測到巨大反應突破虛空——是碎星王蟲！", true)
	sfx_play("lance", q, 2.0, 0.0, 9000.0)
	void_fx.big(q, 3200.0, 2.6)
	_flash(q, 1500.0, 2.6, Color(0.15, 0.25, 0.9))
	void_q.append({"t": gt + 2.6, "pos": q, "big": true, "make": func():
		if swarm == null or result != "":
			return
		king = mk_ship("king", q, 0.0)
		king.hp_max *= enemy_hp * swarm.t_king * float(swarm.K_SC[fsc() - 1])
		king.hp = king.hp_max
		swarm.king_begin(king)
		for i in range(4):
			swarm.cloud(q + Vector3(rr(-1500, 1500), rr(-700, 700), -rr(300, 1200)), Vector3(0, 0, 110), 260, 1, 700.0)
		cam_shake = maxf(cam_shake, 0.8)
		sfx_play("king_roar", null, 2.0)
		if cine.enabled() and not dying() and not ("--demo-cam" in OS.get_cmdline_user_args()):
			cine.play([{"type": "dolly", "at": king, "dur": 3.4, "from": Vector3(-160, -90, 1050), "to": Vector3(40, -40, 620), "look": Vector3(0, 40, 0), "fov": [40.0, 34.0], "hand": 2.0, "name": "SKARACABAZ", "dof": .2}, {"type": "orbit", "at": king, "dur": 2.6, "d0": 900.0, "d1": 1250.0, "az": .5, "sweep": .35, "el0": -.08, "el1": .12, "fov": [44.0, 50.0], "hand": 1.4, "dof": 0.0}], {})})

func _cycle_target(mode: String) -> void:
	var P := pl
	var s: BShip = P["ship"]
	if mode == "awacs":
		var sg = P["suggest"]
		if sg != null and not sg.dead:
			P["target"] = sg
		return
	var list: Array = []
	for e in enemies:
		if not e.dead and s.pos.distance_to(e.pos) < 6000.0:
			list.append(e)
	if swarm != null:   # 蟲太多：準星模式看眼前最近的 90 隻，下一個模式看最近 12 隻
		var fz := Basis(s.q).z
		for id in core.swarm_near(s.pos + fz * (700.0 if mode == "reticle" else 0.0), 2600.0, 90 if mode == "reticle" else 12):
			var bg = swarm.ref_of(id)
			if bg != null:
				list.append(bg)
	if list.is_empty():
		P["target"] = null
		return
	var f := Basis(s.q).z
	if mode == "reticle":
		var b: BShip = null
		var bs := -2.0
		for e in list:
			var v: Vector3 = e.pos - s.pos
			var sc := v.normalized().dot(f) - v.length() * 0.00002 + (0.0 if e.d["hp"] > 1000.0 else 0.02)
			if sc > bs:
				bs = sc
				b = e
		P["target"] = b
	else:
		list.sort_custom(func(a, b): return s.pos.distance_squared_to(a.pos) < s.pos.distance_squared_to(b.pos))
		var i := list.find(P["target"])
		P["target"] = list[(i + 1) % list.size()]

func _call_support(type: String) -> void:
	var P := pl
	var tg: BShip = P["target"]
	if tg == null or tg.dead:
		note("No target locked (T)", 2)
		return
	if P["sup_cd"] > 0.0:
		note("Comms cooling down", 2)
		return
	var ppos: Vector3 = (P["ship"] as BShip).pos
	var R := 20000.0 if _awacs_unit() != null else 6000.0
	var cap := 12 if _awacs_unit() != null else 6
	var list: Array = []
	for u in allies:
		if u.dead or u.is_player or u.kind == "awacs":
			continue
		if ppos.distance_to(u.pos) > R:
			continue
		var reach := 2600.0 if is_fg(u.kind) else float(u.d.get("range", 2000.0)) * 1.15
		var dd: float = u.pos.distance_to(tg.pos)
		if dd <= reach:
			list.append([u, dd])
	if list.is_empty():
		note("No friendly in range", 2)
		return
	list.sort_custom(func(a, b): return a[1] < b[1])
	var n := mini(cap, list.size())
	for i in range(n):
		(list[i][0] as BShip).order = {"type": "focus" if type == "focus" else "charge", "tgt": tg, "until": gt + 30.0}
	P["sup_cd"] = 8.0 if _awacs_unit() != null else 16.0
	note(("FOCUS FIRE" if type == "focus" else "CHARGE") + " · %d responding" % n)

# ───────────── 損傷特效：重傷的大艦冒小爆炸 ─────────────
func _step_damage_fx(dt: float) -> void:
	hfx.damage_fx(dt)

# ───────────── 主迴圈 ─────────────
func _process(delta: float) -> void:
	Breakup.poll()   # 標題畫面就開始收載好的斷片
	if started and cine.photo:   # 拍照：時間停住
		_render_ships()
		_update_cam(delta)
		bhud.queue_redraw()
		return
	if not started:
		Breakup.warm(self, cam, func(k: String): return vg.chunk_mats(k, _hull_by_name))
		menu_cam(delta)
		bhud.queue_redraw()
		return
	if bpaused:
		_update_cam(delta)
		bhud.queue_redraw()
		return
	_governor(delta)
	if role == "commander" and started:
		_commander_move(minf(delta, 0.1))
	elif role == "gunner" and started:
		_gun_tick(minf(delta, 0.1))
	var dt := cine.time(minf(delta, 0.2 if big_step else 0.05), delta)
	gt += dt
	if game_mode == "script":
		_script_tick(dt)
		if gt < float(data["T"]["REVEAL"]):   # 開場黑幕：世界先不動，只有字幕與配音
			_render_ships()
			_update_cam(dt)
			bhud.queue_redraw()
			return
	if game_mode == "script":
		if gt >= next_wave and gt < float(data["T"]["FLASH"]) - 10.0:
			next_wave = gt + maxf(12.0, 18.0 - wave * 0.5)
			_spawn_wave()
		_doom_step(dt)
	elif game_mode == "clash":
		_clash_tick(dt)
	elif game_mode == "swarm":
		_swarm_tick(dt)
	elif gt >= next_wave:
		next_wave = gt + maxf(13.0, 32.0 - wave * 1.8)
		_spawn_wave()
	_ship_talk()
	if gt >= next_reinf:
		next_reinf = gt + (45.0 if clashy() else 11.0)
		if game_mode == "swarm" or game_mode != "clash" or wave < CLASH_WAVES:
			_reinforce()
	if gt >= next_launch:
		next_launch = gt + 7.0
		_launch_fighters()
	if gt - last_alloc > 2.0:
		last_alloc = gt
		_allocate_targets()
	_alloc_step()
	var t0 := Time.get_ticks_usec()
	flak.tick(dt)
	_backdrop_fx(dt)
	if core == null and (tick_n % 2 == 0 or (grid[0] as Dictionary).is_empty()):   # Build 67：隔幀重建（艦艇一幀只移動幾公尺，格子邊界本來就有餘裕）
		_build_grid()
	_pf("grid", t0)
	t0 = Time.get_ticks_usec()
	if "--vls-demo" in OS.get_cmdline_user_args() and not vls_demo_done and gt > 0.3:   # 測試用：立刻從第一艘 IPC 巡洋艦齊射飛彈
		vls_demo_done = true
		for u in allies:
			if u.kind == "ipc" and not u.dead and not enemies.is_empty():
				_fire_ship_missiles(u, enemies[0], {"n": 6, "dmg": 900.0})
				break
	if _awacs_unit() == null and awacs_pending > 0.0 and gt >= awacs_pending and doom == 0:
		awacs_pending = 0.0
		var ns := mk_ship("awacs", Vector3(rr(-800, 800), 700.0, 3600.0), PI)
		say(ns.cs + " online — datalink restored, taking over target allocation", ns.cs + " 上線——資料鏈恢復，接管目標分配")
	# Build 51：遠處的艦分幀輪流思考（每 2～3 幀一次，時間累積），中間的幀只依速度前進；近處每幀都算
	tick_n += 1
	var cp_ := cam.global_position
	var tf := 0
	var tc := 0
	if core != null and list_spawn != spawn_n:
		_core_lists()
	_ai_mode(core != null and role == "pilot", dt)
	if ai_sched:   # Build 94：小艦照班表，這一幀只碰輪到的；沒輪到的由原生核心依速度推算位置
		var ta := Time.get_ticks_usec()
		var now_l: Array = due[tick_n % 4]
		due[tick_n % 4] = []
		for s: BShip in now_l:
			if s.dead:
				continue
			var ad := minf(gt - s.t_ai, 0.3)
			ai_fighter(s, ad)
			s.t_ai = gt
			var d2 := s.pos.distance_squared_to(cp_)
			var stride := 1 if d2 < 4.0e6 or s == pl["target"] else (2 if d2 < 1.6e7 else (3 if d2 < 6.4e7 else 4))
			if d2 < 4.0e4 or s.fly_prev < 140.0:
				_flyby(s, sqrt(d2))
			(due[(tick_n + stride) % 4] as Array).append(s)
			_core_put(s, true)
		tf = Time.get_ticks_usec() - ta
	for list in ([slow_l] if ai_sched else [allies, enemies]):
		for s in list:
			if s.dead or s.is_player:
				continue
			var d2: float = s.pos.distance_squared_to(cp_)
			var stride := 1 if d2 < 4.0e6 or s == gun_ship else (2 if d2 < 1.6e7 else (3 if d2 < 6.4e7 else 4))   # Build 67：2／4／8 公里
			if d2 < 4.0e4 or s.fly_prev < 140.0:   # 戰機高速掠過鏡頭附近：進入 140 公尺時播一次掠過音
				_flyby(s, sqrt(d2))
			s.acc += dt
			if stride > 1 and (tick_n + s.id) % stride != 0:
				s.pos += s.vel * dt
				if core != null:
					_core_put(s, false)
				continue
			var ad: float = s.acc
			s.acc = 0.0
			if ad > dt:
				s.pos -= s.vel * (ad - dt)   # 先退回補間的位移，再用完整時間算一次
			var ta := Time.get_ticks_usec() if prof_on else 0
			if s.d["cls"] == "fgt":
				ai_fighter(s, ad)
			elif s.kind == "awacs":
				ai_awacs(s, ad)
			elif launch != null and launch.req and s.kind == "hss" and launch.rel.length() < 1600.0:   # 有戰機要降落：空間站鎖住航向
				var h0 := Vector3(s.h, s.p, s.roll)
				ai_capital(s, ad)
				s.h = h0.x
				s.p = h0.y
				s.roll = h0.z
			else:
				ai_capital(s, ad)
			if prof_on:
				tc += Time.get_ticks_usec() - ta
			if core != null:
				_core_put(s, true)
	if prof_on:
		prof_d["ai.fighters"] = float(prof_d.get("ai.fighters", 0.0)) + tf
		prof_d["ai.capital"] = float(prof_d.get("ai.capital", 0.0)) + tc
	var tk := Time.get_ticks_usec()
	flak.go()
	_pd("ai.flakgo", tk)
	_pf("ai", t0)
	t0 = Time.get_ticks_usec()
	if core == null:   # 有原生核心時由 _core_sync 一併處理
		_separate_caps()
	_step_player(dt)
	_pf("caps+player", t0)
	t0 = Time.get_ticks_usec()
	if core != null:
		_core_sync(true)
		tk = _pd("shots.sync", t0)
		_core_step(dt)
		tk = _pd("shots.step", tk)
		if swarm != null:
			swarm.step(dt)
			_pd("swarm", tk)
	_step_shots(dt)
	_pf("shots", t0)
	t0 = Time.get_ticks_usec()
	_step_bubbles(dt)
	tk = _pd("fx.bubbles", t0)
	_step_beams(dt)
	tk = _pd("fx.beams", tk)
	_step_shields(dt)
	_step_flashes(dt)
	if mobius != null:
		mobius.update(gt)
	tk = _pd("fx.misc", tk)
	_step_damage_fx(dt)
	tk = _pd("fx.damage", tk)
	hst.step(dt)
	hdmg.skin_fx(dt)
	_pd("fx.struct", tk)
	_pf("beams+fx", t0)
	if tick_n % 3 == 0:   # 陣亡的艦各處都會略過，不必每幀清
		allies = allies.filter(func(s): return not s.dead)
		enemies = enemies.filter(func(s): return not s.dead)
	if not pl.is_empty() and pl["target"] != null and (pl["target"] as BShip).dead:
		pl["target"] = null
	hurt_k = maxf(0.0, hurt_k - dt * 1.5)
	stats_t += dt
	if stats_t >= 10.0 and "--stats" in OS.get_cmdline_user_args():
		stats_t = 0.0
		var kc := {}
		for a_ in allies:
			if not a_.dead:
				kc[a_.kind] = int(kc.get(a_.kind, 0)) + 1
		print("[stats] allies by kind: ", kc)
		print("[stats] vls=%d t=%.0f allies=%d enemies=%d kills=%d shots=%d beams=%d wave=%d player_hull=%.0f msl=%d" % [shots.filter(func(x): return x.vls).size(), gt, allies.size(), enemies.size(), kills, shot_count(), bbeams.size(), wave, pl["hull"], pl["missiles"]])
	t0 = Time.get_ticks_usec()
	fxe.begin_trails()
	_render_ships()
	tk = _pd("r.ships", t0)
	_render_shots()
	if swarm != null:
		swarm.draw()
	tk = _pd("r.shots", tk)
	_render_glows()
	tk = _pd("r.glows", tk)
	_update_dust()
	_audio_tick(delta)
	tk = _pd("r.audio+dust", tk)
	if muzzle != null and muzzle.light_energy > 0.0:
		muzzle.light_energy = maxf(0.0, muzzle.light_energy - delta * 40.0)
	if post_mat != null:   # 受擊色差脈衝（疊在設定的色差上）
		var ca0: float = float(opt["post_ca"])
		post_mat.set_shader_parameter("ca", ca0 + (hurt_k * 1.4 if ca0 > 0.0 else 0.0))
	fxc.update(dt)
	fxe.update(dt)
	_void_tick(dt)
	_pd("r.fx", tk)
	_pf("render", t0)
	t0 = Time.get_ticks_usec()
	_update_doom_visuals(dt)
	_update_cam(dt)
	death.wreck_step(dt)
	_pf("cam+cabin", t0)
	hud_tick += delta
	if hud_tick >= 0.033:   # HUD 以約 30 Hz 重繪（文字排版很耗 CPU），畫面保留上一幀內容
		hud_tick = 0.0
		bhud.queue_redraw()
	if prof_on:
		prof_n += 1
		prof_t += dt
		if prof_t >= 5.0 and not bench.on:
			var line := "[prof] frames=%d shots=%d ships=%d fps=%d |" % [prof_n, shot_count(), allies.size() + enemies.size(), Engine.get_frames_per_second()]
			for k in prof.keys():
				line += " %s=%.2fms" % [k, float(prof[k]) / 1000.0 / maxf(prof_n, 1)]
			print(line)
			prof = {}
			prof_t = 0.0
			prof_n = 0

var prof_d := {}   # build 94：細項（只供分析，不計入上面的總和）
func _pd(key: String, t0: int) -> int:
	var t := Time.get_ticks_usec()
	if prof_on:
		prof_d[key] = float(prof_d.get(key, 0.0)) + float(t - t0)
	return t

func _pf(key: String, t0: int) -> void:
	if prof_on:
		prof[key] = float(prof.get(key, 0.0)) + float(Time.get_ticks_usec() - t0)

# ───────────── 劇本：時間軸、字幕、配音、演出 ─────────────
func cues_now() -> Array:
	var vl := lang if voice_sel == "follow" else voice_sel
	return data["cuesBy"][vl]

func iron_frac() -> float:
	if game_mode != "script":
		return 1.0
	var drip := maxf(0.0, gt - float(data["T"]["REVEAL"])) * 9000.0
	return 0.8 + 0.2 * exp(-(iron_dmg + drip) / 1.4e6)

func _script_tick(_dt: float) -> void:
	var T: Dictionary = data["T"]
	if gt >= float(T["REVEAL"]) and not revealed:
		revealed = true
		ui.set_veil(Color.BLACK, 0.0, 1.6)
		hud_on = true
	var ticks: Array = data["TICKS"]
	while tick_idx < ticks.size() and gt >= float(ticks[tick_idx][0]) and gt < float(T["FLASH"]):
		say(str(ticks[tick_idx][2]), str(ticks[tick_idx][1]))
		tick_idx += 1
	_update_subs()
	if not obj_on:
		var cs := cues_now()
		for c in cs:
			if c["obj"] and gt >= float(c["t"]) + float(c["dur"]):
				obj_on = true

func _update_subs() -> void:
	var cs := cues_now()
	for box in ["center", "sub"]:
		var cur := -1
		for i in range(cs.size()):
			var c: Dictionary = cs[i]
			if c["box"] == box and gt >= float(c["t"]) and gt < float(c["t"]) + float(c["dur"]):
				cur = i
				break
		if cur != int(cue_cur[box]):
			cue_cur[box] = cur
			if cur < 0:
				ui.hide_cue(box)
			else:
				var c2: Dictionary = cs[cur]
				if str(c2["voice"]) != "" and voice_sel != "off":
					var st = load("res://assets/voice/" + str(c2["voice"]))
					if st != null:
						if vox_p != null and vox_p.playing:   # 劇情台詞優先（主題台詞不切，只壓低）
							vox_p.stop()
						voice_player.stream = st
						voice_player.play()
				var w: Dictionary = data["WHO"][c2["who"]]
				var nm: String = str(w["en"]) if lang == "en" else (str(w["zh"]) + " · " + str(w["en"]) if lang == "zh" else str(w[lang]) + " · " + str(w["en"]))
				var tx: Dictionary = data["text"][cur]
				ui.show_cue(box, nm, Color(str(w["c"])), str(tx.get(lang, tx["en"])), float(c2["type"]))

## 結局過場前（畫面全黑時）收掉第一人稱：座艙、發射軌道、走動、墜毀演出。玩家的戰機留在艦隊裡，之後一起被衝擊波炸毀
func _end_first_person() -> void:
	fp_done = true
	death.cancel()
	walk.end()
	if launch.on:
		launch.release(true)
	cabin_hide()
	pl["boost"] = false
	ui.set_veil(Color.BLACK, 1.0, 0.0)

func _doom_step(dt: float) -> void:
	var T: Dictionary = data["T"]
	if gt >= float(T["FLASH"]) + 1.3 and not fp_done and role == "pilot" and not pl.is_empty():
		_end_first_person()
	if gt >= float(T["FLASH"]) and not flashed:
		flashed = true
		control = false
		ui.flash_veil(Color.WHITE, 1.0, 0.35)
		get_tree().create_timer(0.38).timeout.connect(func():
			ui.set_veil(Color.BLACK, 1.0, 0.8)
			hud_on = false)
	if gt >= float(T["DOOM"]) and doom == 0:
		doom = 1
		hud_on = false
		ui.set_veil(Color.BLACK, 0.0, 1.6)
		sfx_play("lance", null, 0.0)
		if bgm != null:
			create_tween().tween_property(bgm, "volume_db", -11.0, 0.1)
	if gt >= float(T["IMPACT"]) and not impacted:
		impacted = true
		wave_r = 0.0
		cam_shake = 5.0
		sfx_play("explosion_big", null, 4.0)
		ui.flash_veil(Color(1.0, 0.82, 0.86), 0.9, 0.9)
		hurt_k = 0.8
	if impacted:
		wave_r += (2300.0 + (gt - float(T["IMPACT"])) * 140.0) * dt
		var big := 0
		var center := Vector3(TOMB_POS.x, SWORD_END_Y, WAVE_Z)
		for list in [allies, enemies]:
			for s in list:
				if s.dead:
					continue
				if s.pos.distance_to(center) <= wave_r:
					if float(s.d["boom"]) >= 3.0:
						big += 1
						if big > 5:
							continue
					if s.is_player:
						pl["dead"] = true
						pl["respawn"] = 999.0
					_kill(s, null)
	if gt >= float(T["WHITE"]) and not whiteout_done:
		whiteout_done = true
		ui.set_veil(Color.WHITE, 1.0, 4.5)
		ui.set_whiteout(true)
	if gt >= float(T["END"]) and not ended:
		ended = true
		ui.set_veil(Color.BLACK, 1.0, 2.2)
		if bgm != null:
			bgm.stop()
		ui.set_whiteout(false)
		ui.show_end()

func _smooth(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)

func _update_doom_visuals(dt: float) -> void:
	if game_mode != "script" or not started:
		return
	var T: Dictionary = data["T"]
	if gt < float(T["DOOM"]):
		return
	var p := clampf((gt - float(T["DOOM"])) / (float(T["IMPACT"]) - float(T["DOOM"])), 0.0, 1.0)
	var q := _doom_pose(p)
	var th: float = q["stab"]
	var wind: float = q["wind"]
	sword.visible = p > 0.11
	var hands := _pose_tomb_arms(q["raise"], q["pitch"], th, q["tilt"])
	sword.position = hands
	sword.rotation.x = -deg_to_rad(q["tilt"])
	sword_body.scale.y = maxf(0.02, q["grow"])
	var glow := 0.75 + 0.25 * sin(gt * 9.0) * wind * (1.0 - th) + wind * 0.35 + th * 0.5 + (0.5 if impacted else 0.0)
	for m in sword_mats:
		(m[0] as StandardMaterial3D).albedo_color.a = minf(1.0, float(m[1]) * glow)
	doom_light.global_position = hands + Vector3(0, -2500, 900)
	doom_light.light_energy = (2.0 + float(q["raise"]) * 2.0 + wind * 3.0 + th * 9.0) * 4.0
	if sky_mat != null:
		sky_doom = minf(1.0, sky_doom + dt * 0.12)
		sky_mat.set_shader_parameter("doom", sky_doom)
	if impacted:
		wave_shell.visible = true
		wave_ring.visible = true
		var c := Vector3(TOMB_POS.x, SWORD_END_Y, WAVE_Z)
		wave_shell.global_position = c
		wave_ring.global_position = c
		wave_shell.scale = Vector3.ONE * maxf(1.0, wave_r)
		wave_ring.scale = Vector3.ONE * maxf(1.0, wave_r)
		(wave_shell.material_override as ShaderMaterial).set_shader_parameter("alpha", clampf(1.0 - (gt - float(T["IMPACT"])) / 20.0, 0.0, 1.0) * 0.9 + 0.1)

func _render_ships() -> void:
	hdmg.flush()
	var by_kind := {}
	if core != null and list_spawn != spawn_n:
		_core_lists()
	for list in ([core_rest_l] if core != null else [allies, enemies]):
		for s in list:
			if s.dead or s.hidden or (s.is_player and (pl["dead"] or (cam_mode == 1 and not death.out and not cine.on and not cine.photo))):
				continue
			if not by_kind.has(s.kind):
				by_kind[s.kind] = []
			by_kind[s.kind].append(s)
			s.bas = basis_of(s)
	if core != null and vg.ok:
		if core_n == 0 or not started or cine.photo:   # 沒有跑模擬的幀（標題、拍照）：自己同步一次
			_core_sync()
		vg.take(core.pack_ships(EngineFx.ROWS, vg.MAXI), vg_kinds)
		hst.render(vg)
		vg.bg_t = gt
		vg.finish(cam, float(get_viewport().get_visible_rect().size.y) * get_viewport().scaling_3d_scale)
	elif vg.ok:
		vg.begin()
		for kind in vg_kinds:
			vg.start_kind(kind)
			var fv: Dictionary = fleets[kind]
			var csc: float = fv["sc"]
			var cen: Vector3 = fv["center"]
			for s in by_kind.get(kind, []):
				var bs2: Basis = s.bas * (csc * s.k)
				vg.push(kind, Transform3D(bs2, s.pos - bs2 * cen), csc * s.k, float(s.id % 97) / 97.0, hdmg.pack(s), clampf(s.thr + (0.5 if (s.is_player and pl["boost"]) else 0.0), 0.0, 1.5))
		hst.render(vg)
		vg.bg_t = gt
		vg.finish(cam, float(get_viewport().get_visible_rect().size.y) * get_viewport().scaling_3d_scale)
	for kind in fleets.keys():
		var f: Dictionary = fleets[kind]
		var arr: Array = by_kind.get(kind, [])
		var n := mini(arr.size(), int(f["cap"]))
		var sc: float = f["sc"]
		var center: Vector3 = f["center"]
		for part in f["parts"]:
			var mm: MultiMesh = part["mm"]
			var local: Transform3D = part["local"]
			var loc := Transform3D(local.basis, local.origin - center)
			for i in range(n):
				var s: BShip = arr[i]
				var bs := s.bas * (sc * s.k)
				mm.set_instance_transform(i, Transform3D(bs, s.pos) * loc)
			mm.visible_instance_count = n
		if f["guide"] != null:
			_render_guides(f, arr, n)

func _render_guides(f: Dictionary, arr: Array, n: int) -> void:
	while guides.size() < n:
		var g := GuideBeams.new()
		add_child(g)
		guides.append(g)
	for i in range(guides.size()):
		guides[i].visible = i < n
		if i < n:
			var s: BShip = arr[i]
			var bs := s.bas * (float(f["sc"]) * s.k)
			guides[i].transform = Transform3D(bs, s.pos + bs * ((f["guide"] as Vector3) - (f["center"] as Vector3)))

func _render_shots() -> void:
	if core != null:   # 砲彈、飛彈與飛彈尾跡整包交給 MultiMesh
		shot_mm.buffer = core.shot_buffer(shot_mm.instance_count)
		shot_mm.visible_instance_count = mini(core.count(), shot_mm.instance_count)
		if fxe.trail_n == 0:
			fxe.trail_mm.buffer = core.trail_buffer(fxe.trail_mm.instance_count)
			fxe.trail_n = mini(core.trail_count(), fxe.trail_mm.instance_count)
		return
	var n := mini(shots.size(), shot_mm.instance_count)
	for i in range(n):
		var b: BShot = shots[i]
		var dir := b.fwd if b.homing else b.vel.normalized()
		var up := Vector3.UP if absf(dir.y) < 0.99 else Vector3.RIGHT
		var bs := Basis.looking_at(dir, up)
		var bw := Basis(bs.x * b.w, bs.y * b.w, bs.z * b.len)
		shot_mm.set_instance_transform(i, Transform3D(bw, b.pos - dir * b.len * 0.5))
		shot_mm.set_instance_color(i, b.col)
		if b.vls and b.stage == 0:   # 冷發射：粗短的白色燃氣，沒有火焰
			fxe.add_trail(b.pos, dir, 30.0 + b.spd * 0.25, 7.0, Color(0.85, 0.87, 0.92))
		elif b.homing:
			fxe.add_trail(b.pos, dir, 50.0 + b.spd * 0.35, 1.6 if not b.big else 4.0, Color(1.0, 0.65, 0.3))
	shot_mm.visible_instance_count = n

func _update_cam(dt: float) -> void:
	if cine != null and (cine.photo or cine.on):
		if cine.camera(dt):
			cabin_hide()
			return
	if not started or (lookdev != null and lookdev.cam_locked):
		return
	if "--void-demo" in OS.get_cmdline_user_args():   # 測試用：立刻召喚一波，鏡頭看向鐵墓前方的黑洞閃現
		if not void_demo_done and gt > 0.4:
			void_demo_done = true
			_spawn_wave()
		cam.global_position = TOMB_POS + Vector3(0, 700, 6200)
		cam.look_at(TOMB_POS + Vector3(0, 0, 3700), Vector3.UP)
		cam.fov = 70.0
		return
	if "--tomb-demo" in OS.get_cmdline_user_args():   # 測試用：近看鐵墓上半身
		cam.global_position = TOMB_POS + Vector3(2600, 5200, 5200)
		cam.look_at(TOMB_POS + Vector3(0, 3800, 0), Vector3.UP)
		cam.fov = 55.0
		return
	if "--mobius-demo" in OS.get_cmdline_user_args():   # 測試用：從聯軍陣線望向莫比烏斯環
		cam.global_position = TOMB_POS + Vector3(0, -200, 9500)
		cam.look_at(TOMB_POS + Vector3(0, -370 - 1500, 1800), Vector3.UP)
		cam.fov = 70.0
		return
	for a_ in OS.get_cmdline_user_args():   # 測試用：--ship-demo=cruis 鏡頭貼近該艦種的第一艘
		if a_.begins_with("--ship-demo="):
			var k_ := a_.substr(12)
			for list in [allies, enemies]:
				for s in list:
					if s.kind == k_ and not s.dead and not s.is_player:
						var len_m: float = float(KMODEL[k_][1]) * s.k
						cam.global_position = s.pos + basis_of(s) * Vector3(0.45, 0.25, -0.6) * len_m
						cam.look_at(s.pos, Vector3.UP)
						cam.fov = 60.0
						return
	if cine_t >= 0.0:
		death.cancel()
		walk.end()
		if launch.on:
			launch.release(true)
		cine_t += dt
		if cine_t >= CINE_SEC:
			cine_t = -1.0
			hud_on = true
			ui.show_result(cine_text, result == "win")
		else:
			var az := cine_az + cine_t * 0.13
			var dist := cine_dist + cine_t * 240.0
			cam.global_position = cine_at + Vector3(dist * sin(az), 450.0 + cine_t * 110.0, dist * cos(az))
			cam.look_at(cine_at, Vector3.UP)
			cam.fov = 52.0
			cabin_hide()
			return
	if doom > 0:   # 過場：從艦隊後上方望向鐵墓；巨劍降下時鏡頭下移，衝擊後拉開看衝擊波掃來
		var T: Dictionary = data["T"]
		var pd := clampf((gt - float(T["DOOM"])) / (float(T["IMPACT"]) - float(T["DOOM"])), 0.0, 1.0)
		var pa := clampf((gt - float(T["IMPACT"])) / (float(T["WHITE"]) - float(T["IMPACT"])), 0.0, 1.0)
		var dq := _doom_pose(pd)   # 斜側面看舉劍、蓄力時緩緩推近；下捅時跟著往下，衝擊後拉開
		var dk: float = dq["stab"]
		var dw: float = dq["wind"]
		var o := _smooth(pd / 0.3)
		cam.global_position = Vector3(lerpf(lerpf(3400.0, 4300.0, o) - dw * 400.0, 2600.0, dk) - pa * 500.0, lerpf(lerpf(3400.0, 2500.0, o), 2600.0, dk) + pa * 500.0, TOMB_POS.z + lerpf(lerpf(10800.0, 7400.0, o) - dw * 600.0, 10800.0, dk) + pa * 600.0)
		cam.look_at(Vector3(0, lerpf(lerpf(4600.0, 4500.0, o), 2700.0, dk) + pa * 300.0, TOMB_POS.z + 800.0), Vector3.UP)
		cam.fov = 64.0
		cabin_hide()   # 座艙是另一層畫面，不關會疊在過場上
		return
	if role == "commander":
		var sp := sin(float(cc["pol"]))
		var cp := cos(float(cc["pol"]))
		var D := float(cc["dist"])
		var tgt := Vector3(cc["tx"], cc["ty"], cc["tz"])
		cam.global_position = tgt + Vector3(D * sp * sin(float(cc["az"])), D * cp, D * sp * cos(float(cc["az"])))
		cam.look_at(tgt, Vector3.UP)
		cam.fov = 50.0
		cam.near = 5.0
		cabin_hide()
		return
	if role == "gunner" and gun_ship != null:
		cam.global_transform = Transform3D(Basis.looking_at(gun_dir, Vector3.UP), gun_cam_p + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * cam_shake * 0.4)
		cam.fov = gun_fov
		cam.near = 2.0
		cabin_hide()
		return
	if pl.is_empty():
		return
	var s: BShip = pl["ship"]
	var bas := Basis(s.q)
	var target_pos: Vector3
	if cam_mode == 1:
		var fk: Dictionary = fleets["fgt"]
		target_pos = s.pos + bas * (((fk["cockpit"] as Vector3) - (fk["center"] as Vector3)) * float(fk["sc"]))
	else:
		target_pos = s.pos - bas.z * 34.0 + bas.y * 9.0
	cam_pos_s = cam_pos_s.lerp(target_pos, 1.0 - exp(-dt * 12.0)) if cam_mode == 0 else target_pos
	var sh := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * cam_shake * 0.4
	cam.global_transform = Transform3D(bas * Basis(Vector3.UP, PI), cam_pos_s + sh)
	fov_k = lerpf(fov_k, (1.0 if pl["boost"] else 0.0), 1.0 - exp(-dt * (5.0 if pl["boost"] else 2.5)))   # Build 30：加速視野平滑拉伸
	cam.fov = 70.0 + 11.0 * fov_k + 3.0 * float(pl["thr"])
	var in_cp: bool = cam_mode == 1 and not pl["dead"] and doom == 0 and not fp_done
	cam.near = 1.0   # 座艙有自己的相機，主相機不必再拉近（遠處深度更準）
	if cabin == null:
		return
	if in_cp != cabin.on:
		cabin.show_near(in_cp)
	nose_c = Vector2.ZERO
	if in_cp:
		var pdt := 0.0 if bpaused else dt
		var pv: Pov = cabin.pov
		if pdt > 0.0:
			var to := Vector3.ZERO
			if pl["target"] != null and not pl["target"].dead:
				to = s.q.inverse() * (pl["target"].pos - s.pos)
			pv.free = _mb(MOUSE_BUTTON_MIDDLE)
			if not death.on:
				pv.look_step(pdt, to)
			if not launch.on and not death.on:
				pv.rumble += ((1.0 if pl["boost"] else clampf((pl["vel"] as Vector3).length() / 300.0, 0.0, 1.0) * 0.15) - pv.rumble) * minf(1.0, pdt * 4.0)
			pv.update(pdt, s.q, pl["vel"], pl["w"], s, cam_shake)
		cam.global_transform = Transform3D(bas * pv.basis() * Pov.FLIP, target_pos + bas * pv.pos)
		cam.fov = 70.0 + (11.0 * fov_k + 3.0 * float(pl["thr"])) * pv.fov_k - pv.lean / 0.15 * 24.0
		launch.view(pdt)
		if launch.on and launch.ext:
			cam.global_transform = Transform3D(bas, s.pos + bas * cabin.anchor()) * launch.cam_near
		if death.on:
			death.camera(cam)
		walk.view(pdt)
		if walk.on:
			cam.global_transform = Transform3D(bas, s.pos + bas * cabin.anchor()) * walk.cam_t
		cabin.over = walk.cam_t if walk.on else (launch.cam_near if launch.on and launch.ext else null)
		cabin.update(pdt, cam)
		if launch.hg != null:
			launch.hg.draw(cabin.cam, float(cabin.vp.size.y))
		var np := cam.global_position + bas.z * 3000.0
		nose_c = Vector2(-9999, -9999) if cam.is_position_behind(np) else cam.unproject_position(np)

# ───────────── 輸入 ─────────────
func _input(e: InputEvent) -> void:
	if started and cine != null and cine.input(e):
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not bpaused:
		var mr := (e as InputEventMouseMotion).relative
		if cabin != null and cabin.on and _mb(MOUSE_BUTTON_MIDDLE):   # 按住中鍵＝轉頭，不轉機身
			cabin.pov.mx += mr.x
			cabin.pov.my += mr.y
		else:
			mouse_dx += mr.x
			mouse_dy += mr.y
	if e is InputEventMouseButton and role == "pilot" and cabin != null and cabin.on and (e as InputEventMouseButton).pressed:
		if (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_UP:
			cabin.pov.lean_t = 1.0
		elif (e as InputEventMouseButton).button_index == MOUSE_BUTTON_WHEEL_DOWN:
			cabin.pov.lean_t = 0.0
	if e is InputEventMouseButton and role == "gunner" and (e as InputEventMouseButton).pressed:
		var wb := e as InputEventMouseButton
		if wb.button_index == MOUSE_BUTTON_WHEEL_UP:
			gun_fov = clampf(gun_fov / 1.12, 14.0, 80.0)
		elif wb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			gun_fov = clampf(gun_fov * 1.12, 14.0, 80.0)
	if e is InputEventKey and (e as InputEventKey).keycode == KEY_F and not (e as InputEventKey).pressed and role == "pilot" and started and not bpaused and not walking() and not launch.on and Time.get_ticks_msec() - f_t < 220.0:
		walk.start()   # 飛行中輕點 F＝起身進後艙（按住 F 仍是向下平移）
		return
	if e is InputEventKey and (e as InputEventKey).pressed and not (e as InputEventKey).echo:
		if role == "pilot" and started and not bpaused:
			if walk.key((e as InputEventKey).keycode):
				return
			if (e as InputEventKey).keycode == KEY_F:
				f_t = Time.get_ticks_msec()
				if launch.on and launch.st == "parked" and walk.start():
					return
		match (e as InputEventKey).keycode:
			KEY_Q:
				if role == "gunner": gun_cycle(-1)
			KEY_E:
				if role == "gunner": gun_cycle(1)
			KEY_ESCAPE, KEY_P:
				if not started and ui.pause_menu.visible:   # 從標題畫面打開的設定
					ui._resume()
				elif started and not ended:
					bpaused = not bpaused
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if (bpaused or role == "commander") else Input.MOUSE_MODE_CAPTURED
					ui.show_pause(bpaused)
					if not bpaused:
						save_settings()
			KEY_T:
				if role == "commander":
					order_tomb()
				else:
					_cycle_target("reticle")
					sfx_play("lock_acquired" if pl["target"] != null else "lock_tick", null, -4.0)
			KEY_Y:
				if role == "pilot": _cycle_target("next")
			KEY_U:
				if role == "pilot": _cycle_target("awacs")
			KEY_C:
				if role == "commander":
					order_charge()
				else:
					_call_support("focus")
			KEY_G:
				if role == "pilot": _call_support("charge")
			KEY_TAB:
				if started and not ended and not bpaused:
					set_role({"pilot": "commander", "commander": "gunner", "gunner": "pilot"}.get(role, "pilot"))
					ui.refresh_role()
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9:
				if role == "commander":
					group_key(int((e as InputEventKey).keycode) - KEY_0, (e as InputEventKey).ctrl_pressed or (e as InputEventKey).meta_pressed)
			KEY_F:
				if role == "commander": focus_selection()
			KEY_HOME:
				if role == "commander": focus_flagship()
			KEY_X:
				if role == "commander": order_hold()
			KEY_V:
				if role == "pilot" and launch.on:
					launch.ext = not launch.ext
				elif role == "pilot":
					cam_mode = 1 - cam_mode
			KEY_L:
				if role == "pilot" and started and not bpaused:
					launch.toggle_land()
			KEY_SPACE:
				if death.on and death.t > 0.8 and not bpaused:
					death.finish()
					return
				if role == "pilot" and launch.on and not bpaused and not launch.st in ["arrest", "turn", "down", "parked"]:
					launch.release(true)
			KEY_Z:
				pl["assist"] = not pl["assist"]
			KEY_I:
				pl["invert"] = not pl["invert"]
				opt["invert_y"] = pl["invert"]
			KEY_N:
				opt["radar"] = not bool(opt["radar"])
				apply_settings()
			KEY_M:
				music_on = not music_on
				if bgm != null:
					bgm.stream_paused = not music_on
			KEY_K:
				_toggle_pom()
			KEY_F3:
				opt["dyn_res"] = not bool(opt["dyn_res"])
				opt["preset"] = 3
				apply_settings()
				note("DYNAMIC RESOLUTION: " + ("ON" if gov_on else "OFF"))
			KEY_F4:
				apply_quality((quality + 1) % 3)
			KEY_F8:
				if bench.lab.visible and not bench.on:
					bench.close()
				else:
					bench.run()
			KEY_F6:   # Build 51：以顏色顯示虛擬幾何的叢集
				vg_view = not vg_view
				vg.set_view(vg_view)
				note("VGEO clusters %s" % str(vg.stats()["clusters"]))
			KEY_F5:
				opt["lighting_v1"] = not bool(opt["lighting_v1"])
				opt["preset"] = 3
				apply_settings()
				note("LIGHTING: " + ("V1" if Lighting.enabled else "OLD"))

func _exit_tree() -> void:
	if flak != null:   # Build 96：背景還在算就離開（關遊戲、回主選單）會當機：先等它們結束
		flak.stop()
	if hst != null:
		hst.stop()

## 砲手模式的艦炮射程（HUD 的射擊解用同一個數字）
func gun_reach(sh: BShip, _t) -> float:
	return float(sh.d["range"]) * 1.25
