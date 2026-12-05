extends "res://Enemy.gd"
## ТОЛСТЯК — моб-танк: медленный, жирный, почти не отлетает от камней.
##
## ЧЕМ ОТЛИЧАЕТСЯ: 4 HP вместо 2, скорость почти вдвое ниже, откат от попадания режется вчетверо.
## Его не получается «отпихнуть» и расстрелять в упор — приходится реально убивать.
## Зато он самый медленный: от него всегда можно уйти.

## Какая доля отката от попадания до него доходит (0.25 = почти стоит на месте).
@export_range(0.0, 1.0, 0.05) var knockback_resist: float = 0.25


func _apply_level_scaling() -> void:
	super._apply_level_scaling()
	max_hp *= 2.0     # 4 HP: два камня мало
	speed *= 0.55
	contact_damage *= 1.0


## Откат режем, но урон получаем полностью: он тяжёлый, а не неуязвимый.
func take_hit(damage: float, direction: Vector2, force_burst: bool = false) -> void:
	var saved := knockback
	knockback = saved * knockback_resist
	super.take_hit(damage, direction, force_burst)
	knockback = saved
