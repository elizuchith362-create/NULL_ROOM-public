extends RefCounted



const SIGHT_CELL: = 27.0
const LENGTHS = [0, 18, 23, 28]
const FIRST = [0, 5, 7, 9]
const DAMAGE = [0.0, 0.5, 1.0, 2.0]
const REACHES = [[], [22.0, 28.0, 30.0, 28.0, 25.0], [25.0, 32.0, 36.0, 36.0, 31.0], [27.0, 35.0, 42.0, 46.0, 42.0, 34.0]]


const POINT_DRIVE_START: = 6
const POINT_DRIVE: = [0.25, 0.65, 1.35, 2.45, 2.65, 1.9, 1.1, 0.65]
static func point_drive(age: int) -> float:
	var i: = age - POINT_DRIVE_START
	return float(POINT_DRIVE[i]) if i >= 0 and i < POINT_DRIVE.size() else 0.0
static func length(which: int) -> int:
	return LENGTHS[clampi(which, 0, 3)]
static func first(which: int) -> int:
	return FIRST[clampi(which, 0, 3)]
static func damage(which: int) -> float:
	return float(DAMAGE[which]) if which > 0 and which < DAMAGE.size() else 0.0
static func reach(which: int, age: int) -> float:
	if which < 1 or which > 3: return 0.0
	var i: = age - first(which)
	return float(REACHES[which][i]) if i >= 0 and i < REACHES[which].size() else 0.0
static func overlaps(foot: float, top: float, bottom: float, target_foot: float, target_top: float, target_bottom: float) -> bool:

	return foot - top < target_foot - target_bottom and foot - bottom > target_foot - target_top
