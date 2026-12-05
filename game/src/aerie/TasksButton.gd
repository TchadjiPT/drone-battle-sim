extends Button

const CYAN := Color("68dce7")
const ORANGE := Color("ffab62")

func _draw() -> void:
	var c := size * 0.5
	var board := Rect2(c + Vector2(-17, -22), Vector2(34, 44))
	var outline := StyleBoxFlat.new()
	outline.bg_color = Color(0, 0, 0, 0)
	outline.border_color = CYAN
	outline.set_border_width_all(2)
	outline.set_corner_radius_all(6)
	draw_style_box(outline, board)
	draw_line(board.position + Vector2(9, -4), board.position + Vector2(25, -4), CYAN, 3.0)
	for i in 3:
		var y := board.position.y + 10.0 + float(i) * 12.0
		var tick := PackedVector2Array([
			Vector2(board.position.x + 6, y + 2),
			Vector2(board.position.x + 9, y + 5),
			Vector2(board.position.x + 14, y - 3)])
		draw_polyline(tick, ORANGE, 2.0)
		draw_line(Vector2(board.position.x + 18, y + 1), Vector2(board.position.x + 28, y + 1), Color(CYAN, 0.75), 2.0)