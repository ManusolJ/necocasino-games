class_name RacePace
extends RefCounted
## How far the horses have gone at each moment of a race. They all go equally fast, steadily at first,
## and past some point faster and faster, so that every race comes to an end.
##
## The pace never changes who wins: a race is worked out in distance, and this only says when each
## part of it is seen. The API has the same sums (HorseRacePace).

## In map units per second.
var speed: float
## When they start to speed up, and how long they take to go twice as fast from then on.
var hurry_after: float
var doubling_seconds: float


func _init(steady_speed: float, hurry_seconds: float, seconds_to_double: float) -> void:
	speed = steady_speed
	hurry_after = hurry_seconds
	doubling_seconds = seconds_to_double


func get_distance_at(seconds: float) -> float:
	var hurried: float = maxf(seconds - hurry_after, 0.0)
	var steady: float = seconds - hurried

	return speed * steady + _get_reach() * (pow(2.0, hurried / doubling_seconds) - 1.0)


func get_seconds_at(distance: float) -> float:
	var hurried: float = maxf(distance - speed * hurry_after, 0.0)
	var steady: float = distance - hurried

	return steady / speed + doubling_seconds * log(1.0 + hurried / _get_reach()) / log(2.0)


## What they cover while they go from steady to twice as fast.
func _get_reach() -> float:
	return speed * doubling_seconds / log(2.0)
