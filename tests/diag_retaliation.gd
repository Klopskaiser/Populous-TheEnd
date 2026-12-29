extends SceneTree

## godot --headless -s res://tests/diag_retaliation.gd
## No other enemies, AI orders or follow-up shots to mask a lost response.

var failures: int = 0


func _initialize() -> void:
	for vehicle in [SiegeEngine.new(), CrossbowFlak.new(), FireRam.new()]:
		_check_crew(vehicle)
	# Both the Dampfpanzer and the Bolzenwerfer Ausf. B have a damageable hull.
	for tank in [SteamTankCannon.new(), SteamTankCrossbow.new()]:
		var defender := Warrior.new()
		tank.tribe_id = 1
		tank.position.x = 12.0
		defender.take_damage(1, tank)
		_check(defender.attack_target == tank, "target the hull of %s" % tank.unit_kind())
		defender.start_roll(Vector3.LEFT)
		_recover(defender)
		_check(defender.attack_target == tank, "resume against %s after knockdown" % tank.unit_kind())
		var hp: int = tank.health
		for i in range(160):
			defender.tick(0.05)
			if tank.health < hp:
				break
		_check(tank.health < hp, "damage the hull of %s" % tank.unit_kind())
		defender.free()
		tank.free()
	_check_recovery()
	_check_orders()
	_check_airship()
	print("Retaliation failures: ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)


func _crew(vehicle: CrewedVehicle, x: float) -> Brave:
	var member := Brave.new()
	member.tribe_id = vehicle.tribe_id
	member.position.x = x
	member.order_crew(vehicle)
	member.siege_boarded = true
	return member


func _recover(unit: Unit) -> void:
	for i in range(160):
		if unit.state not in [Unit.State.ROLL, Unit.State.THROWN, Unit.State.PANIC]:
			return
		unit.tick(0.05)
	_check(false, "recovery did not finish")


func _check_crew(vehicle: CrewedVehicle) -> void:
	vehicle.tribe_id = 1
	vehicle.position.x = 12.0
	var far := _crew(vehicle, 13.0)
	var near := _crew(vehicle, 11.0)
	var defender := Warrior.new()
	defender.take_damage(1, vehicle)
	_check(defender.attack_target == near, "nearest hostile crew member outside aggro")
	defender.start_roll(Vector3.LEFT)
	_check(defender.attack_target == null, "release the melee slot while down")
	near.leave_crew()
	near.free()
	_recover(defender)
	_check(defender.attack_target == far, "choose remaining crew after a knockdown")
	defender.start_panic(vehicle.position, 0.3)
	_recover(defender)
	_check(defender.attack_target == far, "keep the response through burn panic")
	var hp := far.health
	for i in range(160):
		defender.tick(0.05)
		if far.health < hp:
			break
	_check(far.health < hp, "reach and damage the crew without a second shot")
	defender.free()
	far.leave_crew()
	far.free()
	var other := Warrior.new()
	other.take_damage(1, vehicle)
	_check(other.attack_target == null, "ignore empty vehicle")
	other.free()
	vehicle.free()


func _check_recovery() -> void:
	var shooter := Firewarrior.new()
	shooter.tribe_id = 1
	shooter.position.x = 8.5
	var defender := Warrior.new()
	defender.take_damage(1, shooter)
	defender.throw_airborne(Vector3(-2, 4, 0))
	_recover(defender)
	_check(defender.attack_target == shooter, "resume after a throw and landing roll")
	defender.free()
	defender = Warrior.new()
	defender.start_roll(Vector3.LEFT)
	defender.take_damage(1, shooter)
	_recover(defender)
	_check(defender.attack_target == shooter, "remember a first hit while down")
	defender.start_roll(Vector3.LEFT)
	shooter.free()
	_recover(defender)
	_check(defender.state == Unit.State.IDLE, "forget a vanished shooter")
	defender.free()


func _check_orders() -> void:
	var defender := Warrior.new()
	var shooter := Firewarrior.new()
	shooter.tribe_id = 1
	shooter.position.x = 8.5
	defender.take_damage(1, shooter)
	defender.order_move(Vector3.LEFT * 20.0)
	defender.take_damage(1, shooter)
	_check(defender.state == Unit.State.MOVE, "a ranged hit does not cancel a retreat")
	defender.start_roll(Vector3.LEFT)
	_recover(defender)
	_check(defender.attack_target == null, "a retreat clears the previous counterattack")
	defender.order_move(Vector3.LEFT * 20.0, false, true)
	defender.take_damage(1, shooter)
	_check(defender.attack_target == shooter, "a ranged hit interrupts an attack-move")
	defender.start_roll(Vector3.LEFT)
	shooter.tribe_id = defender.tribe_id
	_recover(defender)
	_check(defender.attack_target == null, "do not chase a converted shooter")
	defender.free()
	shooter.free()


func _check_airship() -> void:
	var ship := Airship.new()
	ship.tribe_id = 1
	var passenger := _crew(ship, 14.0)
	var melee := Warrior.new()
	var ranged := Firewarrior.new()
	melee.take_damage(1, ship)
	ranged.take_damage(1, ship)
	_check(melee.attack_target == null, "no melee against deck crew")
	_check(ranged.attack_target == passenger, "ranged response against deck crew")
	melee.free()
	ranged.free()
	passenger.leave_crew()
	passenger.free()
	ship.free()
