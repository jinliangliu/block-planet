extends Node3D
class_name DayNightCycle
## 简单昼夜循环：白天 10 分钟，夜晚 5 分钟，控制方向光角度/颜色/强度。
## 同时调制环境光与背景色：仅压暗方向光不足以"入夜变黑"（环境光恒定会
## 把场景整体抬亮），夜晚须同步把环境光与天幕压至近黑。
## time_changed 每秒发射一次，供 HUD 刷新时钟，避免每帧刷新文本。
##
## 区域色调：set_sky_tint 传入该区域的天空色调，乘到天幕与环境光上，
## 让沙漠偏暖黄、雨林偏绿、极地偏冷白——昼夜明暗规律不受影响。

const DAY_LENGTH := 600.0
const NIGHT_LENGTH := 300.0
const FULL_CYCLE := DAY_LENGTH + NIGHT_LENGTH

# 场景默认环境参数（main.tscn 的 Environment），白天按此恢复。
const DAY_AMBIENT_ENERGY := 0.6
const DAY_AMBIENT_COLOR := Color(0.75, 0.78, 0.85)
const DAY_BACKGROUND_COLOR := Color(0.47, 0.68, 0.94)
# 日落边缘（sun=0）过渡色：与夜晚起始值衔接，避免黄昏瞬间跳变。
const DUSK_AMBIENT_COLOR := Color(0.30, 0.32, 0.45)
const DUSK_BACKGROUND_COLOR := Color(0.08, 0.10, 0.18)
# 夜晚目标值：环境光近黑、天幕深蓝近黑。
const NIGHT_AMBIENT_ENERGY := 0.05
const NIGHT_AMBIENT_COLOR := Color(0.16, 0.18, 0.32)
const NIGHT_BACKGROUND_COLOR := Color(0.012, 0.018, 0.05)

# 雾色随昼夜联动：main.tscn 原本未设 fog_color，入夜后天空压黑而远景雾仍浅蓝。
# 硬闸理由（非审美偏好）：sky_weather_shot 正午 lum_clear 上限 0.75、余量仅 0.0061，
# 220m 水平相机下地平线远景约占天空带 17% 样本且仍吃雾（fog_sky_affect=0 只隔离天空背景），
# 故 FOG_DAY_COLOR 必须 ≤ DAY_BACKGROUND_COLOR，禁止抬亮，否则必然越界。
const FOG_DAY_COLOR := Color(0.44, 0.63, 0.88)
const FOG_DUSK_COLOR := Color(0.14, 0.15, 0.22)
const FOG_NIGHT_COLOR := Color(0.02, 0.03, 0.07)

# 入夜直射光起点：对齐白天末 maxf(lerpf(0.2,1.0,0)*sun_mul,0.2)=0.2，
# 避免夜里第一帧从 0.35 起导致「入夜反而变亮」的反向跳变。
const NIGHT_SUN_START := 0.2
# 黄昏暖色斜射光：sun 较低时把日光从冷白拉向暖橙，与低角度 rotation.x 叠加。
const GOLDEN_SUN_COLOR := Color(1.0, 0.55, 0.30)

# ── 天气（D-032 打磨 Phase 5-d）────────────────────────────────
# 只做低风险视觉向天气：晴/阴/雨 通过乘算压暗环境光与日光，并可叠加雨幕粒子。
# 按 D-032 backlog「雷暴天气首版不做」，不含雷电与天气—气动强耦合。
enum Weather { CLEAR, CLOUDY, RAIN }

const WEATHER_NAMES := {
	Weather.CLEAR: "晴",
	Weather.CLOUDY: "阴",
	Weather.RAIN: "雨",
}
## 环境光/日光乘算（阴天压暗环境，雨天再压并大幅削弱直射）。
const WEATHER_AMBIENT_MUL := {
	Weather.CLEAR: 1.0,
	Weather.CLOUDY: 0.75,
	Weather.RAIN: 0.55,
}
const WEATHER_SUN_MUL := {
	Weather.CLEAR: 1.0,
	Weather.CLOUDY: 0.6,
	Weather.RAIN: 0.35,
}
## 天气对距离雾密度的乘算（晴通透 / 阴略糊 / 雨更糊）。天气感只走密度，
## 不叠到 fog_color——避免抬亮远景越过 sky_weather_shot 的 lum_clear 上限。
const WEATHER_FOG_MUL := {
	Weather.CLEAR: 1.0,
	Weather.CLOUDY: 1.25,
	Weather.RAIN: 1.7,
}
## 自动轮换：每 WEATHER_SLOT 秒（真实时间）切一种天气，固定序列保证可复现。
const WEATHER_SLOT := 150.0
const WEATHER_CYCLE := [
	Weather.CLEAR, Weather.CLEAR, Weather.CLOUDY, Weather.RAIN, Weather.CLOUDY, Weather.CLEAR,
]

# ── 天空（D-093）：BG_SKY + ProceduralSkyMaterial 四色驱动昼夜 ──────────
# 白天照抄 race_scene.gd:76-79 已验证值。
const SKY_DAY_TOP := Color(0.30, 0.55, 0.92)
const SKY_DAY_HORIZON := Color(0.80, 0.88, 0.96)
const GROUND_DAY_BOTTOM := Color(0.26, 0.32, 0.24)
const GROUND_DAY_HORIZON := Color(0.72, 0.78, 0.66)
# 黄昏（sun=0）：与 DUSK_AMBIENT_COLOR / DUSK_BACKGROUND_COLOR 同语义衔接。
const SKY_DUSK_TOP := Color(0.09, 0.11, 0.22)
const SKY_DUSK_HORIZON := Color(0.40, 0.28, 0.30)
const GROUND_DUSK_BOTTOM := Color(0.06, 0.07, 0.10)
const GROUND_DUSK_HORIZON := Color(0.22, 0.19, 0.21)
# 夜晚：与 NIGHT_BACKGROUND_COLOR(0.012,0.018,0.05) 同量级，保证月亮星星有对比。
const SKY_NIGHT_TOP := Color(0.012, 0.018, 0.05)
const SKY_NIGHT_HORIZON := Color(0.035, 0.045, 0.10)
const GROUND_NIGHT_BOTTOM := Color(0.008, 0.010, 0.022)
const GROUND_NIGHT_HORIZON := Color(0.020, 0.025, 0.055)
# 天气对天幕的压暗乘算（与 WEATHER_AMBIENT_MUL 呼应但独立，三档必须可辨识）。
const WEATHER_SKY_MUL := {
	Weather.CLEAR: 1.0, Weather.CLOUDY: 0.78, Weather.RAIN: 0.55,
}
# 云色：实测默认 (1,1,1,1) 会把天空洗白（R 均值 +82），按天气用暗调制压住。
# 阶段 B 精修（阶段 A 引擎标定）：正午 CLEAR 由 C2 选定 Color(0.55,0.62,0.75,1)，
# 天空带亮度 0.7439 落在 0.55~0.75 防过曝区、(640,80) b=0.9216 > r+0.15、
# distinct_rgba32=2595 比无云 C4(724) 多 1871，云纹团块 + 蓝天间隙成立。
# 晴(0.75) > 阴(0.70) > 雨(0.50) 的 .v 序保持。
const WEATHER_CLOUD_MODULATE := {
	Weather.CLEAR: Color(0.55, 0.62, 0.75, 1.0),
	Weather.CLOUDY: Color(0.58, 0.62, 0.70),
	Weather.RAIN: Color(0.38, 0.42, 0.50),
}
# 云层昼夜系数（阶段 A 引擎实测）：正午 scale=1.0 对应 C2 标定；午夜 N1 标定
# scale=0.35 时 sky_band_lum=0.1317<0.25、星星反向对照 fx_diff_pixels=273>100。
# 白天从夜间亮度随 sun 线性升到全亮；夜间整段锁定 0.35，避免入夜亮云亮度地板。
# 黄昏/夜深两端点阶段 A 未分别标定，同取 0.35 以免引入未实测数值（故夜间
# lerp(黄昏,夜深,night_fade) 化简为常数 CLOUD_NIGHT_SCALE）。
const CLOUD_DAY_SCALE := 1.0
const CLOUD_NIGHT_SCALE := 0.35
# 雨幕：原 RAIN_HEIGHT=14 让雨全落在相机上方出画（用户「气象没渲染」成因之一）。
const RAIN_AHEAD := 9.0

# 雨幕粒子（纯视觉，无物理）：跟随相机前方一团下落的雨滴。
const RAIN_AMOUNT := 240
const RAIN_BOX := Vector3(18.0, 0.5, 18.0)
const RAIN_HEIGHT := 6.0

# 夜空特效：月亮与星星挂在 _sky_root（每帧贴到相机位置 = 无穷远天幕）。
const SKY_FX_DISTANCE := 115.0
const STAR_LAYER_COUNT := 3
const STARS_PER_LAYER := 60

# 昼夜/天气属性写回节流间隔（秒）：_apply_lighting 只写 DirectionalLight3D /
# Environment / ProceduralSkyMaterial 属性（10 余次赋值），一整天 900 s 里肉眼
# 分辨不出 0.1 s 的推迟，却能把每帧一次降到 10 Hz。直接调用方（setup_environment /
# set_sky_tint / set_weather / sleep_to_morning）仍即时生效。
const LIGHTING_INTERVAL := 0.1

signal time_changed(day_percent: float, is_day: bool)
## 跨过一整个昼夜循环时发射（第 2 天为 2）。生物生长以「游戏天数」为节拍。
signal day_changed(day: int)

var _light: DirectionalLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial = null
var _time := 0.0
## 距上次 _apply_lighting 的累计帧时间（见 LIGHTING_INTERVAL 节流）。
var _lighting_acc := 0.0
var _last_emitted_second := -1
## 累计经过的真实秒数，用于换算游戏天数（1 天 = FULL_CYCLE）。
var _elapsed := 0.0
var _day := 1
## 区域天空色调：默认中性白（不改变原配色）。
var _sky_tint := Color(1.0, 1.0, 1.0)
## 夜空特效节点与当前可见度（0=隐形，1=全亮）。
var _sky_root: Node3D
var _moon_material: StandardMaterial3D
var _star_materials: Array[StandardMaterial3D] = []
var _fx_alpha := 0.0
## 当前天气；-1 表示「跟随自动轮换」。
var _weather := -1
var _rain: CPUParticles3D


func _ready() -> void:
	_build_sky_fx()
	_build_rain()


func setup(light: DirectionalLight3D) -> void:
	_light = light


func setup_environment(env: Environment) -> void:
	_env = env
	if _env == null:
		return
	if _env.sky == null:
		var sky := Sky.new()
		var mat := ProceduralSkyMaterial.new()
		mat.sky_top_color = SKY_DAY_TOP
		mat.sky_horizon_color = SKY_DAY_HORIZON
		mat.ground_bottom_color = GROUND_DAY_BOTTOM
		mat.ground_horizon_color = GROUND_DAY_HORIZON
		mat.sky_cover = _make_cloud_texture()
		mat.sky_cover_modulate = WEATHER_CLOUD_MODULATE[Weather.CLEAR]
		sky.sky_material = mat
		_sky_mat = mat
		_env.sky = sky
	else:
		_sky_mat = _env.sky.sky_material as ProceduralSkyMaterial
		if _sky_mat != null and _sky_mat.sky_cover == null:
			_sky_mat.sky_cover = _make_cloud_texture()
	_env.background_mode = Environment.BG_SKY
	_env.fog_sky_affect = 0.0
	_apply_lighting()
	# 首帧兜底（方案 B）：_apply_lighting() 首行有 _light==null 守卫会提前 return，
	# 天空色可能停留在初始 DAY 四色；这里按当前时刻直接刷一次，保证 BG_SKY 首帧即正确。
	var weather := get_weather()
	var sun := 0.0
	var night_fade := 0.0
	if is_day():
		sun = sin(PI * (_time / DAY_LENGTH))
	else:
		var t := (_time - DAY_LENGTH) / NIGHT_LENGTH
		night_fade = minf(1.0, t / 0.4)
	_apply_sky(sun, weather, night_fade)


## 纯代码云纹：零外部资产（D-020），Mobile 渲染器下可见斑驳。
func _make_cloud_texture() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = 1337
	noise.frequency = 0.015
	noise.fractal_octaves = 5
	var tex := NoiseTexture2D.new()
	tex.width = 512
	tex.height = 256
	tex.seamless = true
	tex.noise = noise
	# 阈值化 color_ramp（阶段 A 实测 4.6.3 支持：get_property_list 命中、set 可读回
	# Gradient、points=4）：噪声低值透明露出蓝天、高值白云团、0.46~0.58 窄软过渡，
	# 中点仍为 0.52（与原 0.42~0.62 同），平均覆盖率近似不变而云团轮廓更利落。
	# 解决 frequency=0.015 全屏均匀薄雾无团块的问题。保留 Gradient 默认两点
	# (0,黑)/(1,白)，只 add_point 插软边。用 get/set 动态写且带属性存在守卫，
	# 避免属性名不确定导致 Parse Error（T1 首轮 reflection_source 教训）。
	var has_ramp := false
	for p in tex.get_property_list():
		if String(p.get("name", "")) == "color_ramp":
			has_ramp = true
			break
	if has_ramp:
		var ramp := Gradient.new()
		ramp.add_point(0.46, Color(0.0, 0.0, 0.0, 0.0))
		ramp.add_point(0.58, Color(1.0, 1.0, 1.0, 1.0))
		tex.set("color_ramp", ramp)
	return tex


## 天空四色：白天 DUSK→DAY 随 sun，夜晚 DUSK→NIGHT 随 night_fade；
## 区域色调只乘白天（与 background_color 的 tint 策略一致）。
func _apply_sky(sun: float, weather: int, night_fade: float) -> void:
	if _sky_mat == null:
		return
	var mul: float = WEATHER_SKY_MUL[weather]
	var top: Color
	var horizon: Color
	var ground_bottom: Color
	var ground_horizon: Color
	if is_day():
		top = SKY_DUSK_TOP.lerp(SKY_DAY_TOP, sun)
		horizon = SKY_DUSK_HORIZON.lerp(SKY_DAY_HORIZON, sun)
		ground_bottom = GROUND_DUSK_BOTTOM.lerp(GROUND_DAY_BOTTOM, sun)
		ground_horizon = GROUND_DUSK_HORIZON.lerp(GROUND_DAY_HORIZON, sun)
	else:
		top = SKY_DUSK_TOP.lerp(SKY_NIGHT_TOP, night_fade)
		horizon = SKY_DUSK_HORIZON.lerp(SKY_NIGHT_HORIZON, night_fade)
		ground_bottom = GROUND_DUSK_BOTTOM.lerp(GROUND_NIGHT_BOTTOM, night_fade)
		ground_horizon = GROUND_DUSK_HORIZON.lerp(GROUND_NIGHT_HORIZON, night_fade)
	var tint: Color = _sky_tint if is_day() else Color(1.0, 1.0, 1.0)
	_sky_mat.sky_top_color = top * tint * mul
	_sky_mat.sky_horizon_color = horizon * tint * mul
	_sky_mat.ground_bottom_color = ground_bottom * tint * mul
	_sky_mat.ground_horizon_color = ground_horizon * tint * mul
	# 云调制 = 天气表 × 昼夜系数（阶段 B 根因修复）：旧版只查天气表、不分昼夜，
	# 夜晚仍以晴天亮色铺满全屏形成亮度地板。显式构造 Color，alpha 不参与缩放。
	var cloud: Color = WEATHER_CLOUD_MODULATE[weather]
	var cloud_scale: float
	if is_day():
		cloud_scale = lerpf(CLOUD_NIGHT_SCALE, CLOUD_DAY_SCALE, sun)
	else:
		cloud_scale = lerpf(CLOUD_NIGHT_SCALE, CLOUD_NIGHT_SCALE, night_fade)
	_sky_mat.sky_cover_modulate = Color(
		cloud.r * cloud_scale, cloud.g * cloud_scale, cloud.b * cloud_scale, cloud.a)


## 设置区域天空色调（乘算），立即刷新一帧配色。
func set_sky_tint(tint: Color) -> void:
	_sky_tint = tint
	_apply_lighting()


func get_sky_tint() -> Color:
	return _sky_tint


func _process(delta: float) -> void:
	_time = fmod(_time + delta, FULL_CYCLE)
	_elapsed += delta
	_track_day()
	# 属性写回按 LIGHTING_INTERVAL 节流（10 Hz）；昼夜推进与 time_changed 仍逐帧。
	_lighting_acc += delta
	if _lighting_acc >= LIGHTING_INTERVAL:
		_lighting_acc = 0.0
		_apply_lighting()
	_update_sky_fx(delta)
	_update_rain()
	var second := int(_time)
	if second != _last_emitted_second:
		_last_emitted_second = second
		time_changed.emit(_time / FULL_CYCLE, is_day())


## ── 天气 ────────────────────────────────────────────────────

## 手动设定天气（钉住，不再自动轮换）。
func set_weather(w: int) -> void:
	_weather = clampi(w, Weather.CLEAR, Weather.RAIN)
	_apply_lighting()


## 交回自动轮换。
func clear_weather_override() -> void:
	_weather = -1


## 当前天气（_weather 为 -1 时按自动序列取值）。
func get_weather() -> int:
	if _weather >= 0:
		return _weather
	var slot := int(_elapsed / WEATHER_SLOT)
	return WEATHER_CYCLE[slot % WEATHER_CYCLE.size()]


func weather_name() -> String:
	return WEATHER_NAMES.get(get_weather(), "晴")


## 睡觉：把时间直接拨到次日清晨（只在夜晚有效）。
## elapsed 同步补足跨过的时长，保证 day_changed / 生物成长节拍正确。
func sleep_to_morning() -> bool:
	if is_day():
		return false
	_elapsed += FULL_CYCLE - _time
	_time = 0.0
	_track_day()
	_apply_lighting()
	return true


## 当前游戏天数（开局为第 1 天，每过一整个昼夜循环 +1）。
func day_count() -> int:
	return _day


## 累计经过的秒数（探针可用它把天数推进到指定值）。
func elapsed_seconds() -> float:
	return _elapsed


## 直接推进天数（生物生长以天为节拍，探针据此跨过等待）。
func advance_days(amount: int) -> void:
	if amount <= 0:
		return
	_elapsed += float(amount) * FULL_CYCLE
	_track_day()


func _track_day() -> void:
	var day := int(_elapsed / FULL_CYCLE) + 1
	if day != _day:
		_day = day
		day_changed.emit(_day)


func is_day() -> bool:
	return _time < DAY_LENGTH


func get_clock() -> String:
	var minutes := 0.0
	if _time < DAY_LENGTH:
		minutes = 360.0 + (_time / DAY_LENGTH) * 720.0
	else:
		minutes = 1080.0 + ((_time - DAY_LENGTH) / NIGHT_LENGTH) * 720.0
	minutes = fmod(minutes, 1440.0)

	var h := int(minutes / 60.0)
	var m := int(minutes) % 60
	return "%02d:%02d" % [h, m]


func _apply_lighting() -> void:
	if _light == null:
		return
	var weather := get_weather()
	var ambient_mul: float = WEATHER_AMBIENT_MUL[weather]
	var sun_mul: float = WEATHER_SUN_MUL[weather]

	if is_day():
		var t := _time / DAY_LENGTH
		var sun := sin(PI * t)
		_light.rotation_degrees.x = lerpf(-10.0, -85.0, sun)
		_light.rotation_degrees.y = lerpf(-70.0, 70.0, t)
		_light.light_energy = maxf(lerpf(0.2, 1.0, sun) * sun_mul, 0.2)
		var warm := 1.0 - clampf(sun / 0.25, 0.0, 1.0)
		_light.light_color = Color(1.0, 0.98, 0.92).lerp(GOLDEN_SUN_COLOR, warm * 0.75) * _sky_tint
		if _env != null:
			# 环境光随日落渐暗并向暮色过渡，与夜晚起始值衔接不跳变。
			_env.ambient_light_energy = lerpf(0.35, DAY_AMBIENT_ENERGY, sun) * ambient_mul
			_env.ambient_light_color = DAY_AMBIENT_COLOR.lerp(DUSK_AMBIENT_COLOR, 1.0 - sun) * _sky_tint
			_env.background_color = DAY_BACKGROUND_COLOR.lerp(DUSK_BACKGROUND_COLOR, 1.0 - sun) * _sky_tint
			# 雾色跟昼夜与区域色调；天气感只走密度，不叠到雾色上（防越 lum_clear 上限）。
			_env.fog_light_color = FOG_DUSK_COLOR.lerp(FOG_DAY_COLOR, sun) * _sky_tint
			_env.fog_density = 0.004 * WEATHER_FOG_MUL[weather]
			_apply_sky(sun, weather, 0.0)
	else:
		var t := (_time - DAY_LENGTH) / NIGHT_LENGTH
		_light.rotation_degrees.x = -85.0
		_light.light_energy = lerpf(NIGHT_SUN_START, 0.04, t) * sun_mul
		_light.light_color = Color(0.55, 0.60, 0.85)
		if _env != null:
			# 夜晚：环境光与天幕压至近黑，保证"晚上天是黑的"可感知。
			# 渐暗在入夜前 40% 内完成，其余时间保持近黑，避免整夜缓慢变暗。
			var fade := minf(1.0, t / 0.4)
			_env.ambient_light_energy = lerpf(0.30, NIGHT_AMBIENT_ENERGY, fade) * ambient_mul
			_env.ambient_light_color = DUSK_AMBIENT_COLOR.lerp(NIGHT_AMBIENT_COLOR, fade)
			_env.background_color = DUSK_BACKGROUND_COLOR.lerp(NIGHT_BACKGROUND_COLOR, fade)
			# 夜晚雾色压近黑（与天幕同色系）；密度同样只跟天气。
			_env.fog_light_color = FOG_DUSK_COLOR.lerp(FOG_NIGHT_COLOR, fade)
			_env.fog_density = 0.004 * WEATHER_FOG_MUL[weather]
			_apply_sky(0.0, weather, fade)


## 雨幕：纯视觉粒子团，跟随相机上方；仅雨天开启。
func _build_rain() -> void:
	_rain = CPUParticles3D.new()
	_rain.amount = RAIN_AMOUNT
	_rain.lifetime = 1.2
	_rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_rain.emission_box_extents = RAIN_BOX
	_rain.direction = Vector3(0.0, -1.0, 0.0)
	_rain.initial_velocity_min = 16.0
	_rain.initial_velocity_max = 20.0
	_rain.gravity = Vector3(0.0, -14.0, 0.0)
	_rain.emitting = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.06, 0.5)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.82, 0.92, 0.55)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	quad.material = mat
	_rain.mesh = quad
	add_child(_rain)


func _update_rain() -> void:
	if _rain == null:
		return
	var raining := get_weather() == Weather.RAIN
	_rain.emitting = raining
	if not raining:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var ahead: Vector3 = -cam.global_transform.basis.z * RAIN_AHEAD
		_rain.global_position = cam.global_position + ahead + Vector3(0.0, RAIN_HEIGHT, 0.0)


## ── 夜空特效：卡通月亮 + 三层闪烁星星 ─────────────────────────
## 全部程序化贴图，跟随相机位置（等效无穷远），夜晚随夜色淡入、黎明淡出。

func _build_sky_fx() -> void:
	_sky_root = Node3D.new()
	_sky_root.top_level = true
	add_child(_sky_root)

	# 月亮：32×32 像素画——奶黄圆脸 + 陨石坑 + 卡通眯眼笑，挂在西北高空。
	# 仰角刻意压在 30° 左右：默认视角（水平）抬头也能看到，藏太高等于没有。
	var moon := MeshInstance3D.new()
	var moon_quad := QuadMesh.new()
	moon_quad.size = Vector2(16.0, 16.0)
	moon_quad.material = _make_sky_material(_make_moon_texture())
	_moon_material = moon_quad.material
	moon.mesh = moon_quad
	moon.position = Vector3(-58.0, 56.0, -62.0)
	_sky_root.add_child(moon)

	# 星星：三层各 60 颗，不同相位错开闪烁，看起来是一点一点各自眨眼。
	# 三层共用同一张星贴图（各自材质独立，错相位闪烁依赖各自 albedo_color.a）。
	var star_tex := _make_star_texture()
	for layer in range(STAR_LAYER_COUNT):
		var mat := _make_sky_material(star_tex)
		_star_materials.append(mat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var quad := QuadMesh.new()
		quad.size = Vector2(1.8, 1.8)
		quad.material = mat
		mm.mesh = quad
		mm.instance_count = STARS_PER_LAYER
		var rng := RandomNumberGenerator.new()
		rng.seed = 20260924 + layer
		for i in range(STARS_PER_LAYER):
			var dir := Vector3(
				rng.randf_range(-1.0, 1.0),
				rng.randf_range(0.15, 1.0),
				rng.randf_range(-1.0, 1.0)
			).normalized()
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, dir * SKY_FX_DISTANCE))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		_sky_root.add_child(mi)

	_set_fx_visible(false)


## 未着色 + 公告板 + alpha 混合 + 像素滤波：夜空贴图的通用材质。
func _make_sky_material(tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return mat


## 卡通月亮贴图：奶黄圆脸 + 三枚陨石坑 + 眯眼微笑——完整圆形，远看也认得出。
func _make_moon_texture() -> ImageTexture:
	var size := 32
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var center := Vector2(15.5, 15.5)
	var radius := 13.5
	for y in range(size):
		for x in range(size):
			if Vector2(x, y).distance_to(center) > radius:
				continue
			var c := Color(0.99, 0.94, 0.72)
			# 圆环边缘一圈稍暗，像素游戏常见的描边手法。
			if Vector2(x, y).distance_to(center) > radius - 1.5:
				c = Color(0.90, 0.82, 0.58)
			# 陨石坑：三个暗色小圆。
			for crater: Vector2 in [Vector2(9.0, 10.0), Vector2(20.0, 15.0), Vector2(12.0, 22.0)]:
				if Vector2(x, y).distance_to(crater) < 2.2:
					c = Color(0.86, 0.78, 0.55)
			# 卡通眯眼（两道短横）、腮红与微笑（下缘两行点，保留像素断点）。
			if (x in range(10, 13) and y == 14) or (x in range(18, 21) and y == 14):
				c = Color(0.45, 0.38, 0.22)
			elif ((x in range(10, 12) or x in range(20, 22)) and y in range(18, 20)):
				c = Color(0.95, 0.72, 0.62)
			elif (y == 19 or y == 20) and x in range(12, 20) and (x + y) % 3 != 0:
				c = Color(0.45, 0.38, 0.22)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


## 星星贴图：8×8 十字星点（中心亮、四臂渐隐）。
func _make_star_texture() -> ImageTexture:
	var img := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	for y in range(8):
		for x in range(8):
			var d := absi(x - 3) + absi(y - 3)
			if x in [3, 4] and y in [3, 4]:
				img.set_pixel(x, y, Color(1, 1, 1, 1))
			elif d <= 2:
				img.set_pixel(x, y, Color(1, 1, 1, 0.75 - 0.2 * d))
	return ImageTexture.create_from_image(img)


## 每帧：天幕贴着相机（等效无穷远），按夜色淡入淡出，星星错相位闪烁。
func _update_sky_fx(delta: float) -> void:
	if _sky_root == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		_sky_root.global_position = cam.global_position

	var target := 0.0
	if not is_day():
		var t := (_time - DAY_LENGTH) / NIGHT_LENGTH
		target = minf(1.0, t / 0.15) * minf(1.0, (1.0 - t) / 0.1)
	_fx_alpha = lerpf(_fx_alpha, target, minf(1.0, delta * 3.0))
	_set_fx_visible(_fx_alpha > 0.01)
	if _fx_alpha <= 0.01:
		return

	if _moon_material != null:
		_moon_material.albedo_color.a = _fx_alpha
	var now := Time.get_ticks_msec() * 0.001
	for i in range(_star_materials.size()):
		var twinkle := 0.45 + 0.55 * (0.5 + 0.5 * sin(now * (1.6 + 0.7 * i) + i * 2.1))
		_star_materials[i].albedo_color.a = _fx_alpha * twinkle


func _set_fx_visible(visible: bool) -> void:
	if _sky_root != null:
		_sky_root.visible = visible
