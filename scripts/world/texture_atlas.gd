class_name TextureAtlas
## 在运行时生成像素风方块纹理图集，避免依赖外部美术资源。
## 每个瓦片为 16x16 像素，图集为 ATLAS_TILES x ATLAS_TILES。

const TILE_SIZE := 16
const ATLAS_TILES := 8


static func build_atlas_texture() -> ImageTexture:
	var width := TILE_SIZE * ATLAS_TILES
	var height := TILE_SIZE * ATLAS_TILES
	var image := Image.create_empty(width, height, false, Image.FORMAT_RGBA8)

	for tile in range(ATLAS_TILES * ATLAS_TILES):
		_paint_tile(image, tile)

	return ImageTexture.create_from_image(image)


static func tile_color(tile: int) -> Color:
	return _tile_color(tile)


static func _paint_tile(image: Image, tile: int) -> void:
	var color := _tile_color(tile)
	var ox := (tile % ATLAS_TILES) * TILE_SIZE
	var oy := (tile / ATLAS_TILES) * TILE_SIZE

	# 玻璃（瓦片 9）：不透明浅蓝边框 + 全透明中心 + 局部斜向高光，
	# 配合图集材质的 alpha scissor 渲染成「有框的透明窗」。
	# 中心像素 RGB 保留玻璃色（alpha=0），万一在不支持透明的材质上
	# 兜底显示为浅蓝而不是黑色。
	if tile == 9:
		for y in range(TILE_SIZE):
			for x in range(TILE_SIZE):
				var edge := x == 0 or x == TILE_SIZE - 1 or y == 0 or y == TILE_SIZE - 1
				var inner := x == 1 or x == TILE_SIZE - 2 or y == 1 or y == TILE_SIZE - 2
				var c := color
				if edge:
					if _hash2(x, y) % 7 == 0:
						c = c.darkened(0.12)
					c.a = 1.0
				elif (x - y == 4 or x - y == 5) and x in range(3, 11):
					c = Color(1.0, 1.0, 1.0, 0.9)
				elif inner:
					# 框内缘压暗做厚度；内缘属可见边框（alpha=1），透明中心仍为 x/y 2..13。
					c = c.darkened(0.08)
					c.a = 1.0
				else:
					c.a = 0.0
				image.set_pixel(ox + x, oy + y, c)
		return

	# 冰（瓦片 31）：冰蓝底 + 两道斜向白色裂纹高光，一眼读出「滑溜溜」。
	if tile == 31:
		for y in range(TILE_SIZE):
			for x in range(TILE_SIZE):
				var c := color
				var h := _hash2(x, y)
				if h % 9 == 0:
					c = c.darkened(0.10)
				# 左上缘 1 px 霜边：仅 x+y<=4 的小角，避免大面积抬亮冰面。
				if x + y <= 4:
					c = c.lightened(0.08)
				if x - y == 3 or x - y == 4 or x + y == 22 or x + y == 23:
					c = Color(0.94, 0.98, 1.0)
				image.set_pixel(ox + x, oy + y, c)
		return

	# 裸岩（瓦片 35，D-055）：深灰基岩 + 两道斜向节理缝 + 零星亮点，
	# 与石头（瓦片 3）的均匀噪点区分开——山脊上一眼读出「这是硬岩」。
	if tile == 35:
		for y in range(TILE_SIZE):
			for x in range(TILE_SIZE):
				var c := color
				var h := _hash2(x, y)
				if h % 7 == 0:
					c = c.darkened(0.18)
				elif h % 11 == 0:
					c = c.lightened(0.12)
				# 斜向节理：两条平行裂缝，缝缘压暗。
				if x - y == 2 or x - y == 3:
					c = c.darkened(0.30)
				if x + y == 12 or x + y == 13:
					c = c.lightened(0.18)
				image.set_pixel(ox + x, oy + y, c)
		return

	# 砾石（瓦片 36，D-055）：暖灰底 + 一颗颗圆石子（3~5 像素一簇），
	# 比沙（瓦片 4）颗粒感强得多，用于河床与山麓冲积滩。
	if tile == 36:
		for y in range(TILE_SIZE):
			for x in range(TILE_SIZE):
				var c := color
				var h := _hash2(x, y)
				if h % 5 == 0:
					c = c.darkened(0.16)
				elif h % 9 == 0:
					c = c.lightened(0.14)
				# 圆石子：以 4×4 为周期取簇心，簇内提亮、簇缘压暗。
				var cx := x % 4
				var cy := y % 4
				if cx == 1 and cy == 1:
					c = c.lightened(0.20)
				elif (cx == 0 or cy == 0) and _hash2(x, y) % 3 == 0:
					c = c.darkened(0.10)
				image.set_pixel(ox + x, oy + y, c)
		return

	# 草方块侧面（瓦片 1）：上沿草皮垂坠，下半保留泥土噪点。
	if tile == 1:
		var grass := _tile_color(0)
		var soil := color
		for y in range(TILE_SIZE):
			for x in range(TILE_SIZE):
				var c := soil
				var h := _hash2(x, y)
				if h % 7 == 0:
					c = c.darkened(0.12)
				elif h % 11 == 0:
					c = c.lightened(0.10)
				var lip := 3 + _hash2(x, 99) % 2
				if y < lip or (y == lip and _hash2(x, 7) % 5 == 0):
					c = grass.darkened(0.06) if y == lip else grass
				image.set_pixel(ox + x, oy + y, c)
		return

	# 矿石（瓦片 15/16/25/26）：灰岩底 + 招牌色矿簇 + 结晶闪点。
	# 只改像素；_tile_color() 返回值不动（物品图标/小地图/掉落物依赖它）。
	if tile == 15 or tile == 16 or tile == 25 or tile == 26:
		var stone := Color(0.50, 0.50, 0.53)
		var spots: Array[Vector2i] = [Vector2i(3, 4), Vector2i(11, 3),
			Vector2i(12, 12), Vector2i(5, 11)]
		for y in range(TILE_SIZE):
			for x in range(TILE_SIZE):
				var c := stone
				var h := _hash2(x, y)
				if h % 7 == 0:
					c = c.darkened(0.12)
				elif h % 11 == 0:
					c = c.lightened(0.08)
				for s: Vector2i in spots:
					if Vector2(float(s.x), float(s.y)).distance_to(
							Vector2(float(x), float(y))) <= 2.4:
						c = color
						if (x + y) % 4 == 0:
							c = color.lightened(0.35)
				image.set_pixel(ox + x, oy + y, c)
		return

	# 水（瓦片 8）：低对比横向波纹，行内按 x/4 轻微错相。
	if tile == 8:
		for y in range(TILE_SIZE):
			for x in range(TILE_SIZE):
				var c := color
				var h := _hash2(x, y)
				if h % 7 == 0:
					c = c.darkened(0.12)
				elif h % 11 == 0:
					c = c.lightened(0.10)
				var ripple := (y + _hash2(x / 4, 0) % 2) % 5
				if ripple == 0:
					c = c.lightened(0.22)
				elif ripple == 1:
					c = c.darkened(0.10)
				image.set_pixel(ox + x, oy + y, c)
		return

	# 木头（瓦片 6 顶/底端面年轮，瓦片 5 侧面竖纹/树皮碎斑）。
	if tile == 5 or tile == 6:
		for y in range(TILE_SIZE):
			for x in range(TILE_SIZE):
				var c := color
				var h := _hash2(x, y)
				if h % 7 == 0:
					c = c.darkened(0.12)
				elif h % 11 == 0:
					c = c.lightened(0.10)
				if tile == 6:
					var d := Vector2(float(x) - 7.5, float(y) - 7.5).length()
					if int(d) % 3 == 0:
						c = c.darkened(0.14)
					if d < 2.0:
						c = c.lightened(0.08)
				else:
					if x % 4 == 0:
						c = c.darkened(0.16)
					if x % 4 == 1 and _hash2(x, y) % 5 == 0:
						c = c.lightened(0.08)
				image.set_pixel(ox + x, oy + y, c)
		return

	for y in range(TILE_SIZE):
		for x in range(TILE_SIZE):
			var c := color
			var h := _hash2(x, y)
			if h % 7 == 0:
				c = c.darkened(0.12)
			elif h % 11 == 0:
				c = c.lightened(0.10)
			image.set_pixel(ox + x, oy + y, c)


static func _tile_color(tile: int) -> Color:
	match tile:
		0:
			return Color(0.36, 0.75, 0.32)
		1:
			return Color(0.49, 0.42, 0.24)
		2:
			return Color(0.55, 0.40, 0.26)
		3:
			return Color(0.50, 0.50, 0.53)
		4:
			return Color(0.84, 0.77, 0.51)
		5:
			return Color(0.40, 0.28, 0.16)
		6:
			return Color(0.62, 0.49, 0.29)
		7:
			return Color(0.22, 0.55, 0.25)
		8:
			return Color(0.20, 0.42, 0.82)
		9:
			return Color(0.68, 0.86, 0.93)
		10:
			return Color(0.44, 0.44, 0.47)
		11:
			return Color(0.94, 0.94, 0.94)
		12:
			return Color(0.62, 0.38, 0.72)
		13:
			return Color(0.58, 0.40, 0.20)
		14:
			return Color(0.40, 0.28, 0.16)
		15:
			return Color(0.78, 0.72, 0.28)
		16:
			return Color(0.62, 0.44, 0.30)
		17:
			return Color(0.72, 0.72, 0.75)
		18:
			return Color(0.32, 0.32, 0.35)
		19:
			return Color(0.22, 0.52, 0.30)
		20:
			return Color(0.30, 0.48, 0.20)
		21:
			return Color(0.44, 0.74, 0.34)
		22:
			return Color(0.26, 0.58, 0.26)
		23:
			return Color(0.95, 0.62, 0.78)
		24:
			return Color(0.94, 0.96, 0.99)
		25:
			return Color(0.70, 0.60, 0.50)
		26:
			return Color(0.76, 0.68, 0.36)
		27:
			# 床：红毯色（底面瓦片用木头 5）。
			return Color(0.78, 0.22, 0.24)
		28:
			# 胡萝卜作物：绿叶间的橙色萝卜头。
			return Color(0.86, 0.52, 0.18)
		29:
			# 土豆作物：土黄叶丛。
			return Color(0.74, 0.62, 0.30)
		30:
			# 白萝卜作物：绿叶与露白的萝卜身。
			return Color(0.88, 0.90, 0.80)
		31:
			# 冰：清透的冰蓝。
			return Color(0.62, 0.80, 0.94)
		35:
			# D-055 裸岩：深灰基岩（比石头瓦片 3 的 0.50 灰更暗更冷）。
			return Color(0.38, 0.39, 0.43)
		36:
			# D-055 砾石：暖灰，介于沙（0.84,0.77,0.51）与石（0.50）之间。
			return Color(0.66, 0.62, 0.55)
		_:
			return Color(1.0, 0.0, 1.0)


static func _hash2(x: int, y: int) -> int:
	var h := x * 374761393 + y * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return (h ^ (h >> 16)) & 0x7FFFFFFF
