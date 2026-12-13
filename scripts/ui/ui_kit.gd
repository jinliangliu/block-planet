class_name UiKit
extends RefCounted

## 全代码 UI 的共用样式工具集。
##
## 为什么要有它：本工程所有面板（说明书 / 任务 / 图鉴 / 背包 / 合成台 / 储物箱 /
## 地图）都在 GDScript 里现场搭节点，之前每处各写一份关闭按钮配色与底图，
## 改一处就要记得改动另外六处（已经发生过两次「只有预览弹窗透明」的错位）。
## 这里把样式收成单一来源，改一次全局生效。
##
## 只放「跨面板复用」的样式；单个面板自己的调色板仍留在各自脚本里。


## 关闭字形 ✕ 的三态颜色：常规偏暗红、悬停提亮、按下压暗。
const CLOSE_COLOR := Color(0.85, 0.22, 0.20)
const CLOSE_HOVER_COLOR := Color(1.0, 0.35, 0.32)
const CLOSE_PRESSED_COLOR := Color(0.70, 0.15, 0.14)

## 关闭按钮默认字号。
const DEFAULT_CLOSE_SIZE := 22


## 造一枚 ✕ 关闭按钮：底色四态全透明，只留字形，视觉上像直接贴在窗面上。
##
## 调用方按需接线 pressed、再用 set_anchors_and_offsets_preset 或放进容器摆位。
## 想让 ✕ 跟随窗体的文字色（而非红色）时，用 add_theme_color_override 覆盖
## "font_color" 即可，底图仍是透明的。
static func make_close(font_size: int = DEFAULT_CLOSE_SIZE) -> Button:
	var btn := Button.new()
	btn.text = "✕"
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", CLOSE_COLOR)
	btn.add_theme_color_override("font_hover_color", CLOSE_HOVER_COLOR)
	btn.add_theme_color_override("font_pressed_color", CLOSE_PRESSED_COLOR)
	apply_transparent(btn)
	return btn


## 把按钮底图换成空 StyleBox：normal / hover / pressed / disabled / focus 全覆盖。
##
## focus 必须一并清——Godot 默认给聚焦态描一圈内边框，只改 normal~pressed 的话
## 键盘聚焦时仍会冒出一圈与窗体不同色的线。
static func apply_transparent(button: Button) -> void:
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 8.0
	empty.content_margin_right = 8.0
	empty.content_margin_top = 2.0
	empty.content_margin_bottom = 2.0
	button.add_theme_stylebox_override("normal", empty)
	button.add_theme_stylebox_override("hover", empty)
	button.add_theme_stylebox_override("pressed", empty)
	button.add_theme_stylebox_override("disabled", empty)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## 暖金色动作按钮（合成台的「合成」、交易行的「交换」）：与米色窗体同色系，
## 悬停提亮、禁用变灰。字形与底图三态一起定义，避免两处配色各自漂移。
static func apply_warm_style(button: Button) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.87, 0.72, 0.42)
	normal.set_corner_radius_all(8)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.93, 0.80, 0.52)
	# 按下态单独深一档：触屏无 hover 前置态，按下的瞬间必须有明确的「按到了」反馈。
	var pressed := normal.duplicate()
	pressed.bg_color = Color(0.80, 0.64, 0.34)
	var disabled := normal.duplicate()
	disabled.bg_color = Color(0.78, 0.74, 0.66)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", disabled)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", Color(0.30, 0.20, 0.08))
	button.add_theme_color_override("font_disabled_color", Color(0.52, 0.48, 0.42))


## ── 通用米色面板 token ──
## 全工程模态面板共用的底/描边/文字色与几何量。此前九个面板各写一份
## 0.95/0.92/0.84 等字面量，改一处要同步九处；现收成单一来源。
## 各面板保留本地同名常量作 UiKit 别名，以最小化 diff。
const PANEL_BG := Color(0.95, 0.92, 0.84)
const PANEL_BORDER := Color(0.62, 0.47, 0.27)
const TITLE_COLOR := Color(0.36, 0.26, 0.13)
const BODY_COLOR := Color(0.42, 0.32, 0.18)
const MUTED_COLOR := Color(0.48, 0.40, 0.28)
## 边框宽度/圆角半径：对应 set_border_width_all / set_corner_radius_all 的 int 形参，
## 故用整数字面量，避免 float→int 的 narrowing_conversion 警告在「警告即错误」下报错。
const BORDER_WIDTH := 3
const CORNER_RADIUS := 12
const DIM_COLOR := Color(0.0, 0.0, 0.0, 0.55)


## 标准米色面板底：bg/border/宽 3/圆角 12/内边距 16。
## 各面板的 _panel_style() 直接 return 本函数；需自定义 margin 的面板
## （背包 22/22/16/16）在调用后单独覆写。
static func make_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = PANEL_BORDER
	style.set_border_width_all(BORDER_WIDTH)
	style.set_corner_radius_all(CORNER_RADIUS)
	style.set_content_margin_all(16.0)
	return style
