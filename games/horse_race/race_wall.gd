@tool
class_name RaceWall
extends Line2D
## A wall of a race map: draw its points in the editor. The horses bounce off exactly what is drawn,
## which is why its ends and corners are always round.


func _init() -> void:
	# In a saved scene these are set before the script is: only a new wall still has Line2D's own.
	if width == 10.0:
		width = 20.0
	if default_color == Color.WHITE:
		default_color = Color("#4a1d33")
	begin_cap_mode = LINE_CAP_ROUND
	end_cap_mode = LINE_CAP_ROUND
	joint_mode = LINE_JOINT_ROUND
	antialiased = true
