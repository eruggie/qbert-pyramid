class_name ArcadePalette
extends RefCounted
## Display colours only: initial, intermediate, target, left, right.
const TABLE: Array = [
	["8059b5", "54afb0", "f5d66d", "729a96", "303d43"],
	["247b86", "e29275", "fff0bc", "85949c", "293d51"],
	["c28b45", "55b6cc", "fcdf98", "657489", "252b48"],
	["855879", "9db69b", "fff4d4", "6c8580", "34333e"]]

static func for_round(round_index: int) -> Array[Color]:
	var result: Array[Color] = []
	for value: String in TABLE[posmod(round_index, 4)]:
		result.append(Color(value))
	return result
