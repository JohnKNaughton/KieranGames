extends RefCounted
## BIOSLOP weapon table (CORE). Read-only data.
##   const W = preload("res://scripts/bs_weapons.gd")
##   W.get_w("heavy") -> Dictionary (falls back to pistol)
## Fields: letter, name, ammo (-1 = infinite), rate (seconds between shots),
## dmg, bullet (bs_bullets kind), speed (m/s), color, auto (hold to fire),
## spread (deg, random), count (bullets per shot), fan (deg between them),
## sfx (bs_sfx id), kick (screen shake per shot).
## slow (DUNEFOES): true = a SLOW hit that gets through desert shield bubbles
##   (heavy, flame, rocket, goo grenade, melee bonk). Rows without it are fast and bounce off.
## Bullet kinds (bs_bullets.KINDS) carry the look: pea, slug, flame, laser,
## rocket, spread, goo (grenade), enemy, enemy_big, enemy_laser.

const ORDER := ["pistol", "heavy", "flame", "laser", "rocket", "spread"]

const WEAPONS := {
	"pistol": {"letter": "", "name": "Pea Shooter", "ammo": -1, "rate": 0.15, "dmg": 1.0,
		"bullet": "pea", "speed": 30.0, "color": Color("fff27a"), "auto": true, "spread": 0.0,
		"count": 1, "fan": 0.0, "sfx": "shot_pistol", "kick": 0.0},
	"heavy": {"letter": "H", "name": "Heavy Slopper", "ammo": 200, "rate": 0.07, "dmg": 1.0,
		"bullet": "slug", "speed": 36.0, "color": Color("ffb03a"), "auto": true, "spread": 4.0,
		"count": 1, "fan": 0.0, "sfx": "shot_heavy", "kick": 0.05, "slow": true},
	"flame": {"letter": "F", "name": "Flame Squirter", "ammo": 30, "rate": 0.32, "dmg": 1.2,
		"bullet": "flame", "speed": 15.0, "color": Color("ff6a2a"), "auto": true, "spread": 6.0,
		"count": 4, "fan": 5.0, "sfx": "shot_flame", "kick": 0.06, "slow": true},
	"laser": {"letter": "L", "name": "Laser Noodle", "ammo": 150, "rate": 0.09, "dmg": 0.8,
		"bullet": "laser", "speed": 55.0, "color": Color("5af0ff"), "auto": true, "spread": 0.0,
		"count": 1, "fan": 0.0, "sfx": "shot_laser", "kick": 0.0},
	"rocket": {"letter": "R", "name": "Rocket Pals", "ammo": 30, "rate": 0.45, "dmg": 5.0,
		"bullet": "rocket", "speed": 17.0, "color": Color("ff4fb0"), "auto": true, "spread": 0.0,
		"count": 1, "fan": 0.0, "sfx": "shot_rocket", "kick": 0.15, "slow": true},
	"spread": {"letter": "S", "name": "Scatter Blaster", "ammo": 30, "rate": 0.30, "dmg": 1.0,
		"bullet": "spread", "speed": 28.0, "color": Color("ff5a5a"), "auto": true, "spread": 0.0,
		"count": 5, "fan": 11.0, "sfx": "shot_spread", "kick": 0.08},
}

## Goo grenade (the bomb button).
const GOO := {"letter": "G", "name": "Goo Grenade", "start": 10, "max": 20, "dmg": 8.0,
	"radius": 3.2, "bullet": "goo", "speed": 13.0, "color": Color("7dff4f"), "slow": true}

## Close-range bonk when a foe is touching you and you press fire.
const MELEE := {"dmg": 4.0, "reach": 1.1, "rate": 0.28, "slow": true}


static func get_w(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS["pistol"])


static func is_weapon(id: String) -> bool:
	return WEAPONS.has(id)
