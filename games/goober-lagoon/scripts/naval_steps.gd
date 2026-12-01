extends RefCounted
## Checks for the Naval Yard (naval_yard.gd), ship upgrades (ship_upgrades.gd),
## world bombs (world_bombs.gd) and the currency name. Driven by side_steps.gd:
##   await preload("res://scripts/naval_steps.gd").run(T)

const Ship = preload("res://scripts/ship_upgrades.gd")
const BombScript = preload("res://scripts/bomb.gd")
const PropsScript = preload("res://scripts/props.gd")


static func run(T) -> void:
	var world = T.world
	# --- currency text
	T.check("currency: {cur} reads as the currency name", Game.fmt("5 {cur}") == "5 " + Game.CURRENCY_NAME and Game.cur(1) == "1 " + Game.CURRENCY_ONE, Game.fmt("5 {cur}"))
	# --- Naval Yard: buy the bow cannon, the part appears on the boat
	var wm = world.windmere
	var yard = wm.get("naval_yard") if wm else null
	T.check("naval yard: built at Windmere with Bo the shipwright", yard != null and yard.bo != null and is_instance_valid(yard.bo))
	if yard == null:
		return
	var had_cannon: bool = Game.flag("ship_cannon")
	Game.flags.erase("ship_cannon")
	Ship.refresh()
	Game.glass = 200
	T.near(yard.bo, Vector3(-1.6, 0.3, 0))
	await T.frames(2)
	# Weapons -> Bow Cannon -> Buy it!
	var ok: bool = await T.talk(yard.bo, [0, 0, 0])
	var su: Node = T.boat.get_node_or_null("ShipUpgrades")
	var part: Node = su.get_node_or_null("../Ship_cannon") if su else null
	T.check("naval yard: bought the Bow Cannon (40 rubies)", ok and Game.flag("ship_cannon") and Game.glass == 200 - Ship.price("cannon"), "glass %d" % Game.glass)
	T.check("naval yard: cannon part appears on Old Rudder", part != null and is_instance_valid(part) and part.get_child_count() > 0)
	T.check("naval yard: SHIP section in the Items tab", "ship_cannon" in Ship.menu_entries() and Game.ITEMS.has("ship_cannon"))
	if su:
		var before: int = T.collect(T.main, func(x): return x is Ship.Cannonball).size()
		su.fire_cannon()
		await T.frames(2)
		T.check("ship: the bow cannon fires a cannonball", T.collect(T.main, func(x): return x is Ship.Cannonball).size() > before)
	if not had_cannon:
		pass   # keep it: the purchase is part of the run
	# --- world bombs: a bomb flower works without the Bomb Bag
	var wb = world.get_node_or_null("WorldBombs")
	T.check("world bombs: bomb flowers planted on the islands", wb != null and wb.flowers.size() >= 10, str(wb.flowers.size() if wb else -1))
	if wb == null or wb.flowers.is_empty():
		return
	var had_bag: bool = Game.has("bombs")
	Game.items.erase("bombs")
	var f = null
	for c in wb.flowers:
		if is_instance_valid(c) and c.grown:
			f = c
			break
	if f:
		T.near(f, Vector3(0, 0.3, 1.6))
		await T.frames(2)
		f.interact()
		await T.frames(2)
		var h = BombScript.held()
		T.check("world bombs: pick a bomb flower with no Bomb Bag", h != null)
		if h:
			h.throw()
		await T.wait(3.2)
	if wb.kegs.size() > 0:
		var k = wb.kegs[0]
		T.tp(k.global_position + Vector3(0, 0.5, 6.0))
		k.on_hit(1, k.global_position + Vector3(0, 0, 2), "sword")
		await T.wait(2.4)
		T.check("world bombs: a whacked powder keg goes off", k.gone > 0.0)
	if had_bag:
		Game.items.append("bombs")
	await T.idle()
