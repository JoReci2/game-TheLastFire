class_name CloseUp
extends Control
## Bande en biais avec le visage du personnage, son attaque et des lignes de vitesse.

var deck := CardDB.ALLIANCE
var texture: Texture2D
var progress := 0.0:
	set(value):
		progress = value
		queue_redraw()
var _face: TextureRect


func play(title: String, japanese: String, seconds: float) -> void:
	z_index = 5
	var clip := Polygon2D.new()
	clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	clip.polygon = band(1.0)
	add_child(clip)
	_face = TextureRect.new()
	_face.texture = texture
	_face.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_face.size = Vector2(940, 1253)
	_face.position = Vector2(860, -210)
	clip.add_child(_face)
	var words := Control.new()
	words.position = Vector2(-760, 262)
	add_child(words)
	var top := Fx.outlined(japanese, 58, Style.SUN, Style.INK, Style.JAPANESE)
	words.add_child(top)
	var bottom := Fx.outlined(title, 92, Color.WHITE, Style.INK, Style.TITLE)
	bottom.position = Vector2(0, 58)
	words.add_child(bottom)
	var t := create_tween()
	t.tween_property(self, "progress", 1.0, seconds)
	t.parallel().tween_property(_face, "position:x", 440.0, seconds * 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	t.parallel().tween_property(words, "position:x", 70.0, seconds * 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUART)
	t.parallel().tween_property(_face, "position:x", 400.0, seconds * 0.78).set_delay(seconds * 0.22)
	t.parallel().tween_property(words, "position:x", 96.0, seconds * 0.78).set_delay(seconds * 0.22)
	t.tween_callback(queue_free)


func band(open: float) -> PackedVector2Array:
	return [Vector2(-60, 346 - 100 * open), Vector2(1340, 300 - 150 * open), Vector2(1340, 300 + 154 * open), Vector2(-60, 346 + 204 * open)]


func _draw() -> void:
	draw_rect(Rect2(0, 0, 1280, 720), Color("0b1440", 0.72 * minf(1, progress * 8)))
	var open := 1 - pow(1 - minf(1, progress * 5), 3)
	if open < 0.02:
		return
	var shape := band(open)
	var good := deck != CardDB.SHADOW
	draw_polyline(PackedVector2Array([shape[0], shape[1]]), Color.WHITE, 6, true)
	draw_polyline(PackedVector2Array([shape[3], shape[2]]), Color.WHITE, 6, true)
	draw_polygon(shape, [Color("0f6fe0"), Color("c9f4ff"), Color("c9f4ff"), Color("0f6fe0")] if good
		else [Color("5a0f4a"), Color("ff8fae"), Color("ff8fae"), Color("5a0f4a")])
	for i in 46:
		var x := fposmod(i * 211.0 - progress * 1700.0, 2000.0) - 400
		var width := 200.0 + (i * 71) % 620
		var left := maxf(-60, x)
		var right := minf(1340, x + width)
		if right <= left:
			continue
		var slope := lerpf(0, 1, (i * 97 % 100) / 100.0)
		var y1 := lerpf(shape[0].y, shape[3].y, slope) + (lerpf(shape[1].y, shape[2].y, slope) - lerpf(shape[0].y, shape[3].y, slope)) * (left + 60) / 1400
		var y2 := lerpf(shape[0].y, shape[3].y, slope) + (lerpf(shape[1].y, shape[2].y, slope) - lerpf(shape[0].y, shape[3].y, slope)) * (right + 60) / 1400
		draw_line(Vector2(left, y1), Vector2(right, y2), Color(1, 1, 1, 0.2 + (i % 4) * 0.12), 2 + i % 4, true)
