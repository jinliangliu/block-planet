class_name EntryCard
extends Button
## 图鉴条目卡：网格里的一格。左侧是 3D 渲染出来的微缩图，右侧中文名 + 学名两行，
## 描边取所属界的主色，游戏里真能遇见的物种额外标一行「游戏内可遇见」。
##
## 卡片自带子控件（而不是只用 Button.text），是因为 Button 只有一个字号：
## 中文名要 16px、学名要 11px 才读得出层次。子标签全部 mouse_filter = IGNORE，
## 点击仍然落在 Button 自己身上，pressed 信号照常可用。
##
## 微缩图还没渲染好时显示一层界色底（占位），图到了直接盖上去——不留白、
## 也不会出现「先黑一下」的闪烁。

const CARD_SIZE := Vector2(192.0, 96.0)
const THUMB_SIZE := 56.0

const BG_COLOR := Color(0.90, 0.86, 0.76)
const BG_HOVER := Color(0.95, 0.92, 0.84)
const BG_SELECTED := Color(0.98, 0.90, 0.70)
const NAME_COLOR := Color(0.28, 0.19, 0.08)
const LATIN_COLOR := Color(0.44, 0.36, 0.24)
const GAME_TAG_COLOR := Color(0.30, 0.52, 0.20)
## D-099：钓获标记色（暖金），与绿色「游戏内可遇见」区分开。
const CAUGHT_TAG_COLOR := Color(0.72, 0.48, 0.08)

var entry_id: String = ""

var _thumb: TextureRect
var _thumb_bg: ColorRect
var _name_label: Label
var _latin_label: Label
var _game_label: Label
## D-099：钓获角标，未钓时隐藏；只写标量文本，不持有 FishingSystem 的子字典引用。
var _caught_label: Label
var _tint := Color(0.62, 0.47, 0.27)
var _selected := false


func _init() -> void:
	custom_minimum_size = CARD_SIZE
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	clip_text = true
	focus_mode = Control.FOCUS_NONE
	tooltip_text = ""

	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 8.0
	row.offset_right = -8.0
	row.offset_top = 8.0
	row.offset_bottom = -8.0
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	add_child(row)

	# 左：微缩图。底色永远是界色淡版，贴图到位后盖住它。
	var thumb_holder := Control.new()
	thumb_holder.custom_minimum_size = Vector2(THUMB_SIZE, THUMB_SIZE)
	thumb_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(thumb_holder)

	_thumb_bg = ColorRect.new()
	_thumb_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_thumb_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb_holder.add_child(_thumb_bg)

	_thumb = TextureRect.new()
	_thumb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 不忽略原尺寸的话，128px 的贴图会按原大绘制、溢出 56px 的槽位盖住文字。
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	thumb_holder.add_child(_thumb)

	# 右：文字列。
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 1)
	row.add_child(column)

	_name_label = Label.new()
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_name_label.add_theme_font_size_override("font_size", 16)
	_name_label.add_theme_color_override("font_color", NAME_COLOR)
	_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_name_label)

	_latin_label = Label.new()
	_latin_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_latin_label.add_theme_font_size_override("font_size", 11)
	_latin_label.add_theme_color_override("font_color", LATIN_COLOR)
	_latin_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_latin_label.clip_text = true
	_latin_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_latin_label)

	_game_label = Label.new()
	_game_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_label.text = "● 游戏内可遇见"
	_game_label.add_theme_font_size_override("font_size", 11)
	_game_label.add_theme_color_override("font_color", GAME_TAG_COLOR)
	_game_label.visible = false
	column.add_child(_game_label)

	# D-099：钓获角标。与游戏标记同在右列，默认隐藏；卡片高 96px（上/下各 8px
	# 内边距 → 内容约 80px），现有 3 行 16+11+11=38px，加第 4 行 10px 仍宽裕。
	_caught_label = Label.new()
	_caught_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_caught_label.text = "🎣 已钓"
	_caught_label.add_theme_font_size_override("font_size", 10)
	_caught_label.add_theme_color_override("font_color", CAUGHT_TAG_COLOR)
	_caught_label.visible = false
	column.add_child(_caught_label)

	_refresh_style()


## 3D 微缩图到位后由 BestiaryUI 调进来；传 null 表示回落到占位底色。
func set_thumbnail(texture: Texture2D) -> void:
	_thumb.texture = texture
	_thumb_bg.visible = texture == null


## 填充一条图鉴条目。`tint` 取界或类的主色，`in_game` 表示游戏世界里真有这物种。
func set_entry(entry: Dictionary, tint: Color, in_game: bool) -> void:
	entry_id = String(entry.get("id", ""))
	_tint = tint
	# 占位底色取界/类主色的淡版：微缩图没渲染好时也不至于是一片灰。
	_thumb_bg.color = Color(tint.r, tint.g, tint.b, 0.28)
	var name_zh := String(entry.get("name_zh", ""))
	_name_label.text = name_zh
	var latin := String(entry.get("scientific", ""))
	if latin.is_empty():
		latin = String(entry.get("name_en", ""))
	_latin_label.text = latin
	_game_label.visible = in_game
	tooltip_text = "%s / %s\n%s\n%s" % [
		name_zh,
		String(entry.get("name_en", "")),
		BestiaryData.category_name(String(entry.get("category", ""))),
		String(entry.get("region_name_zh", "")),
	]
	_refresh_style()


## D-099：设置钓获角标。caught=false 时隐藏（非钓鱼条目 / 未钓到的鱼都不挂空标）。
## 只接收 int 标量 count，绝不接收 FishingSystem.record_of() 的子字典引用。
func set_caught(caught: bool, count: int) -> void:
	_caught_label.visible = caught
	if caught:
		_caught_label.text = "🎣 已钓 %d 次" % count


func caught_text() -> String:
	return _caught_label.text


func is_caught_visible() -> bool:
	return _caught_label.visible


func set_selected(selected: bool) -> void:
	_selected = selected
	_refresh_style()


func is_selected() -> bool:
	return _selected


func _refresh_style() -> void:
	var bg := BG_SELECTED if _selected else BG_COLOR
	add_theme_stylebox_override("normal", _style(bg))
	add_theme_stylebox_override("hover", _style(BG_HOVER))
	add_theme_stylebox_override("pressed", _style(BG_SELECTED))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())


## 卡片底色 + 主色描边。描边宽度随选中态变化：选中时更厚，一眼看出当前条目。
func _style(bg: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = _tint
	style.set_border_width_all(3 if _selected else 1)
	style.set_corner_radius_all(8)
	return style
