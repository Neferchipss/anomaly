class_name BossPartDamageable
extends Damageable
## Health of one boss part (a valve or the iris). While `locked` it takes no damage at all, so the
## iris is invulnerable until `BossCore.open_iris()`.

var locked: bool = false


func damage_for(amount: float, is_weakpoint := false) -> float:
	if locked:
		return 0.0
	return super.damage_for(amount, is_weakpoint)
