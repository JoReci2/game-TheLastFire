class_name RewardArt
extends RefCounted
## Dessins des récompenses de niveau : cadres de portrait, dos de cartes et plaque de titre.

const GOLD := Color("f5b82e")
const GOLD_DARK := Color("a8660f")


static func _corners(r: Rect2) -> PackedVector2Array:
	return [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]


## Une forme coupée aux bords de la zone.
static func _fill(on: CanvasItem, shape: PackedVector2Array, area: Rect2, color: Color) -> void:
	for part in Geometry2D.intersect_polygons(shape, _corners(area)):
		if part.size() >= 3:
			Style.smooth(on, part, color)


static func _disc(on: CanvasItem, at: Vector2, radius: float, area: Rect2, color: Color) -> void:
	var shape := PackedVector2Array()
	for i in 32:
		shape.append(at + Vector2.from_angle(i * TAU / 32) * radius)
	_fill(on, shape, area, color)


static func _rays(on: CanvasItem, at: Vector2, area: Rect2, color: Color, count := 12) -> void:
	var far := area.size.length()
	for i in count:
		var a := i * TAU / count + 0.13
		_fill(on, [at, at + Vector2.from_angle(a) * far, at + Vector2.from_angle(a + PI / count) * far], area, color)


static func _diamond(on: CanvasItem, at: Vector2, radius: float, color: Color) -> void:
	Style.smooth(on, [at - Vector2(0, radius), at + Vector2(radius, 0), at + Vector2(0, radius), at - Vector2(radius, 0)], color)


# --- Dos de cartes -----------------------------------------------------------

## Le motif d'un dos de carte. Sans récompense choisie, c'est l'étoile de départ.
static func draw_back(on: CanvasItem, id: String, r: Rect2) -> void:
	var c := r.get_center()
	var unit := minf(r.size.x, r.size.y)
	match id:
		"ciel":
			Style.gradient(on, _corners(r), Color("1c8df0"), Color("bfeaff"))
			_rays(on, c, r, Color(1, 1, 1, 0.2))
			_disc(on, c, unit * 0.27, r, Color.WHITE)
			_disc(on, c, unit * 0.22, r, Style.SUN)
			for cloud: Array in [[0.12, 0.86, 0.24], [0.4, 0.95, 0.2], [0.68, 0.9, 0.22], [0.95, 0.84, 0.25]]:
				_disc(on, r.position + r.size * Vector2(cloud[0], cloud[1]), unit * cloud[2], r, Color.WHITE)
		"lune":
			Style.gradient(on, _corners(r), Color("260b30"), Color("a81c5a"))
			var moon := c - Vector2(0, r.size.y * 0.1)
			_disc(on, moon, unit * 0.36, r, Color("ffb3c6", 0.3))
			_disc(on, moon, unit * 0.3, r, Color("ffd9e2"))
			_disc(on, moon + Vector2(unit * 0.13, -unit * 0.06), unit * 0.26, r, Color("5b1448"))
			for i in 7:
				var high: float = [0.2, 0.3, 0.16, 0.24, 0.34, 0.18, 0.27][i] * r.size.y
				on.draw_rect(Rect2(r.position.x + i * r.size.x / 7, r.end.y - high, r.size.x / 7, high), Style.NIGHT)
		"vagues":
			on.draw_rect(r, Color("0f5fc4"))
			var big := unit * 0.2
			var y := r.position.y + big * 0.2
			var line := 0
			while y < r.end.y + big:
				for i in ceili(r.size.x / big / 2) + 2:
					var at := Vector2(r.position.x + (i * 2 - line % 2) * big, y)
					for ring in 4:
						_disc(on, at, big * (1 - ring * 0.25), r, Color("0f5fc4") if ring % 2 else Color("bfeaff"))
				y += big * 0.5
				line += 1
		"toile":
			on.draw_rect(r, Style.NIGHT)
			var rings := ceili(r.size.length() / unit / 0.32)
			for ring in range(rings, 0, -1):
				var web := PackedVector2Array()
				for i in 20:
					web.append(c + Vector2.from_angle(i * TAU / 20) * unit * 0.16 * ring * (1.0 if i % 2 == 0 else 0.87))
				_fill(on, web, r, Style.ROSE)
				for i in web.size():
					web[i] = c + (web[i] - c) * (1 - 0.13 / ring)
				_fill(on, web, r, Color("4a1244") if ring % 2 else Style.NIGHT)
			for i in 10:
				var way := Vector2.from_angle(i * TAU / 10)
				var side := way.orthogonal() * unit * 0.008
				_fill(on, [c - side, c + way * r.size.length() - side, c + way * r.size.length() + side, c + side], r, Style.ROSE)
			_diamond(on, c, unit * 0.13, Style.PAPER)
			_diamond(on, c, unit * 0.09, Style.ROSE)
		"blason":
			on.draw_rect(r, Style.SKY)
			_rays(on, c, r, Color("1379e6"), 10)
			for layer: Array in [[0.4, Color.WHITE], [0.35, Style.INK], [0.31, Style.SKY]]:
				var s: float = unit * layer[0]
				Style.smooth(on, [c + Vector2(-0.82, -0.9) * s, c + Vector2(0, -1.08) * s, c + Vector2(0.82, -0.9) * s, c + Vector2(0.8, 0.15) * s,
					c + Vector2(0.5, 0.68) * s, c + Vector2(0, 1.08) * s, c + Vector2(-0.5, 0.68) * s, c + Vector2(-0.8, 0.15) * s], layer[1])
			_crown(on, c + Vector2(0, unit * 0.1), unit * 0.18)
		"flamme":
			Style.gradient(on, _corners(r), Style.INK, Color("8c1c62"))
			_rays(on, c, r, Color(Style.SUN, 0.16), 14)
			_disc(on, c, unit * 0.4, r, GOLD)
			_disc(on, c, unit * 0.37, r, Style.INK)
			CardView.draw_ember(on, c, unit * 0.29)
			for way: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				Style.star(on, c + way * (r.size / 2 - Vector2.ONE * unit * 0.12), unit * 0.09, Style.SUN)
		_:
			on.draw_rect(r, Style.NIGHT)
			Style.star(on, c, unit * 0.45, Color(Style.ROSE, 0.55), 0.3, 8)
	on.draw_rect(r.grow(-unit * 0.035), Color(1, 1, 1, 0.8), false, maxf(1, unit * 0.018))


# --- Cadres de portrait --------------------------------------------------------

## Le cadre borde la zone : il reste entre `r` et une douzaine de points autour.
static func draw_frame(on: CanvasItem, id: String, r: Rect2, scale := 1.0) -> void:
	match id:
		"encre":
			_line(on, r, Style.INK, 7 * scale)
			_line(on, r, Style.PAPER, 2 * scale)
		"ruban":
			_line(on, r, Style.INK, 11 * scale)
			_line(on, r, Style.PAPER, 7 * scale)
			for i in 4:
				var at := _corners(r)[i]
				var to_x := Vector2(1 if i in [0, 3] else -1, 0)
				var to_y := Vector2(0, 1 if i < 2 else -1)
				var long := minf(46 * scale, r.size.x * 0.25)
				var thick := minf(17 * scale, r.size.x * 0.12)
				Style.smooth(on, [at + to_x * long, at + to_y * long, at + to_y * (long + thick), at + to_x * (long + thick)], Style.INK)
				Style.smooth(on, [at + to_x * (long + 3 * scale), at + to_y * (long + 3 * scale), at + to_y * (long + thick - 3 * scale),
					at + to_x * (long + thick - 3 * scale)], Style.ROSE)
		"rempart":
			for color: Color in [Style.INK, Color("dfe6f5")]:
				var more := 3 * scale if color == Style.INK else 0.0
				_line(on, r, color, 8 * scale + more * 2)
				_along(r, 26 * scale, func(at: Vector2, out: Vector2) -> void:
					on.draw_rect(Rect2(at + out * 6 * scale, Vector2.ZERO).grow(6 * scale + more), color))
			_line(on, r, Style.SKY, 2 * scale)
		"etoiles":
			_line(on, r, Style.INK, 12 * scale)
			_line(on, r, Color("7f6bff"), 5 * scale)
			_along(r, 44 * scale, func(at: Vector2, _out: Vector2) -> void:
				Style.star(on, at, 11 * scale, Style.INK)
				Style.star(on, at, 8 * scale, Style.PAPER))
			for at in _corners(r):
				Style.star(on, at, 27 * scale, Style.INK)
				Style.star(on, at, 21 * scale, Style.SUN)
		"couronne":
			_gold(on, r, scale)
			for at in _corners(r):
				_diamond(on, at, 17 * scale, Style.INK)
				_diamond(on, at, 14 * scale, GOLD)
				_diamond(on, at, 8 * scale, Style.ROSE)
			var top := Vector2(r.get_center().x, r.position.y)
			_crown(on, top + Vector2(0, 9 * scale), 25 * scale, Style.INK)
			_crown(on, top + Vector2(0, 6 * scale), 20 * scale)
		"brasier":
			_along(r, 24 * scale, func(at: Vector2, out: Vector2) -> void:
				if out.y <= 0:
					CardView.draw_ember(on, at + out * 7 * scale - Vector2(0, 4 * scale), 13 * scale))
			_gold(on, r, scale)
			for at in _corners(r):
				on.draw_circle(at, 19 * scale, Style.INK, true, -1.0, true)
				on.draw_circle(at, 16 * scale, GOLD, true, -1.0, true)
				on.draw_circle(at, 12 * scale, Style.INK, true, -1.0, true)
				CardView.draw_ember(on, at, 9 * scale)


static func _line(on: CanvasItem, r: Rect2, color: Color, width: float) -> void:
	on.draw_rect(r, color, false, width)


static func _gold(on: CanvasItem, r: Rect2, scale: float) -> void:
	_line(on, r, Style.INK, 14 * scale)
	_line(on, r, GOLD, 10 * scale)
	_line(on, r, GOLD_DARK, 4 * scale)
	_line(on, r, Color("fff3a0"), 1.5 * scale)


## Répète un motif sur les quatre côtés, à intervalles réguliers, sans toucher les coins.
static func _along(r: Rect2, step: float, draw: Callable) -> void:
	var corners := _corners(r)
	for i in 4:
		var from := corners[i]
		var to := corners[(i + 1) % 4]
		var count := maxi(2, roundi(from.distance_to(to) / step))
		for j in range(1, count):
			draw.call(from.lerp(to, float(j) / count), [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT][i])


static func _crown(on: CanvasItem, base: Vector2, s: float, color := Style.SUN) -> void:
	Style.smooth(on, [base + Vector2(-1, 0) * s, base + Vector2(-1.1, -1) * s, base + Vector2(-0.5, -0.55) * s, base + Vector2(0, -1.3) * s,
		base + Vector2(0.5, -0.55) * s, base + Vector2(1.1, -1) * s, base + Vector2(1, 0) * s], color)


# --- Couleurs de logo ----------------------------------------------------------

const LOGO_COLORS := {
	"givre": [Color("58c4ea")], "braise": [Color("ff8a2b")], "emeraude": [Color("1fae74")], "amethyste": [Color("a57bff")],
	"sable": [Color("d1a050")], "minuit": [Color("3a4688")], "or": [Color("e0a800")],
	"aurore": [Color("35b8ff"), Color("a57bff"), Color("ff5a8a")],
}


## Le logo d'un joueur ou d'un héros sur sa pastille. Sans couleur choisie, elle prend celle du camp.
static func draw_badge(on: CanvasItem, logo: Texture2D, color: String, deck: String, middle: Vector2, radius: float) -> void:
	on.draw_circle(middle, radius, Style.PAPER, true, -1.0, true)
	var inner := radius * 0.95
	var tints: Array = LOGO_COLORS.get(color, [Style.accent(deck)])
	if tints.size() == 1:
		on.draw_circle(middle, inner, tints[0], true, -1.0, true)
	else:  # dégradé en diagonale
		var ring := PackedVector2Array()
		var colors := PackedColorArray()
		for i in 64:
			var way := Vector2.from_angle(i * TAU / 64)
			var along := (way.dot(Vector2.ONE.normalized()) + 1) / 2 * (tints.size() - 1)
			var step := mini(int(along), tints.size() - 2)
			ring.append(middle + way * inner)
			colors.append(tints[step].lerp(tints[step + 1], along - step))
		on.draw_polygon(ring, colors)
	on.draw_texture_rect(logo, Rect2(middle - Vector2.ONE * radius * 0.6, Vector2.ONE * radius * 1.2), false)
