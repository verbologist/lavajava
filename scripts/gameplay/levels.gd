class_name Levels
extends RefCounted
## The five volcanic regions of LavaJava.

const SHIRTS_TROPICAL := [Color(0.95, 0.35, 0.4), Color(0.3, 0.75, 0.85), Color(0.98, 0.8, 0.3), Color(0.5, 0.85, 0.45), Color(0.95, 0.6, 0.85)]
const SHIRTS_NORDIC := [Color(0.25, 0.4, 0.7), Color(0.8, 0.2, 0.2), Color(0.9, 0.9, 0.88), Color(0.35, 0.5, 0.35), Color(0.55, 0.4, 0.6)]
const SHIRTS_ITALIAN := [Color(0.95, 0.95, 0.92), Color(0.2, 0.45, 0.8), Color(0.85, 0.3, 0.25), Color(0.4, 0.6, 0.35), Color(0.95, 0.75, 0.4)]
const SHIRTS_JAPAN := [Color(0.25, 0.3, 0.55), Color(0.85, 0.3, 0.35), Color(0.95, 0.92, 0.85), Color(0.3, 0.5, 0.45), Color(0.9, 0.65, 0.75)]


static func count() -> int:
	return all().size()


static func get_level(i: int) -> Dictionary:
	var list := all()
	return list[clampi(i, 0, list.size() - 1)]


static func all() -> Array:
	return [
		{
			"name": "Hawaii · Big Island",
			"blurb": "Palm beaches and sleepy villages. Your first eruption!",
			"size": 215.0, "seed": 7,
			"volcano_height": 28.0, "volcano_radius": 38.0,
			"lakes": 2, "lake_radius": Vector2(8.0, 11.0),
			"palette": {
				"sand": Color(0.94, 0.85, 0.62), "grass": Color(0.38, 0.74, 0.3), "grass_dark": Color(0.2, 0.52, 0.22),
				"rock": Color(0.32, 0.25, 0.23), "snow": Color(0.95, 0.97, 1.0), "snow_height": 999.0, "dirt": Color(0.76, 0.6, 0.42),
			},
			"water": [Color(0.25, 0.82, 0.85), Color(0.02, 0.32, 0.55)],
			"sky": [Color(0.22, 0.48, 0.9), Color(0.72, 0.84, 0.95)],
			"fog": Color(0.72, 0.82, 0.92), "fog_density": 0.0025,
			"props": [["palm", 170, 0.8, 7.0, 0.35], ["bush", 130, 1.0, 13.0, 0.45], ["grass", 240, 0.7, 17.0, 0.5]],
			"villages": 3, "houses": Vector2i(8, 11), "house_styles": ["hut", "cottage", "cottage"],
			"villagers": 7, "shirts": SHIRTS_TROPICAL,
			"animals": ["pig", "chicken"], "animal_count": 24,
			"trucks": 1, "helis": 1, "heli_delay": 40.0,
			"ice_blocks": 0, "vineyards": 0,
			"win": "Hawaii is yours!",
			"region": "hawaii", "leis": true, "rainbow": true,
			"coffee": "Kona Coffee", "machine": "drip", "par": 360.0,
			"landmarks": ["luau", "pineapple_field", "surf_shack", "canoes", "hula_stage", "shave_ice", "lei_stand"],
		},
		{
			"name": "Iceland · Highlands",
			"blurb": "Black sand, mossy hills and glaciers. Stay hot to melt the ice!",
			"size": 225.0, "seed": 21,
			"volcano_height": 32.0, "volcano_radius": 42.0,
			"lakes": 3, "lake_radius": Vector2(8.0, 12.0),
			"palette": {
				"sand": Color(0.22, 0.21, 0.22), "grass": Color(0.45, 0.6, 0.32), "grass_dark": Color(0.27, 0.42, 0.22),
				"rock": Color(0.24, 0.22, 0.22), "snow": Color(0.94, 0.96, 1.0), "snow_height": 15.0, "dirt": Color(0.5, 0.45, 0.4),
			},
			"water": [Color(0.3, 0.6, 0.7), Color(0.04, 0.2, 0.35)],
			"sky": [Color(0.12, 0.16, 0.38), Color(0.62, 0.66, 0.8)],
			"fog": Color(0.78, 0.82, 0.88), "fog_density": 0.004,
			"props": [["pine", 190, 0.8, 14.0, 0.45], ["bush", 50, 0.8, 12.0, 0.45], ["grass", 280, 0.7, 15.0, 0.5]],
			"villages": 3, "houses": Vector2i(8, 12), "house_styles": ["nordic"],
			"villagers": 6, "shirts": SHIRTS_NORDIC,
			"animals": ["sheep", "puffin", "horse"], "animal_count": 28,
			"trucks": 2, "helis": 1, "heli_delay": 30.0,
			"ice_blocks": 14, "vineyards": 0,
			"win": "Iceland is steaming!",
			"region": "iceland", "aurora": true, "sun_energy": 0.8,
			"coffee": "Iced Coffee (thawed!)", "machine": "iced", "par": 420.0,
			"landmarks": ["turf_houses", "geyser", "geyser", "longship", "fish_racks", "lighthouse"],
		},
		{
			"name": "Italy · Bay of Naples",
			"blurb": "Vineyards, pasta and the ruins of an ancient Roman city. History repeats!",
			"size": 235.0, "seed": 33,
			"volcano_height": 30.0, "volcano_radius": 40.0,
			"lakes": 1, "lake_radius": Vector2(9.0, 12.0),
			"palette": {
				"sand": Color(0.9, 0.82, 0.62), "grass": Color(0.56, 0.68, 0.3), "grass_dark": Color(0.38, 0.5, 0.22),
				"rock": Color(0.38, 0.3, 0.26), "snow": Color(0.95, 0.97, 1.0), "snow_height": 999.0, "dirt": Color(0.82, 0.68, 0.46),
			},
			"water": [Color(0.2, 0.75, 0.85), Color(0.02, 0.25, 0.5)],
			"sky": [Color(0.25, 0.5, 0.92), Color(0.85, 0.86, 0.9)],
			"fog": Color(0.85, 0.84, 0.86), "fog_density": 0.0025,
			"props": [["cypress", 100, 0.8, 15.0, 0.4], ["olive", 130, 0.8, 12.0, 0.4], ["bush", 60, 0.8, 13.0, 0.45], ["grass", 240, 0.7, 17.0, 0.5]],
			"villages": 4, "houses": Vector2i(9, 13), "house_styles": ["italian"],
			"villagers": 8, "shirts": SHIRTS_ITALIAN,
			"animals": ["goat", "sheep"], "animal_count": 28,
			"trucks": 2, "helis": 2, "heli_delay": 25.0,
			"ice_blocks": 0, "vineyards": 6,
			"ruins": ["amphitheater", "temple", "colonnade", "arch"], "pasta": true, "togas": 0.35,
			"win": "Bella! Italy is ablaze!",
			"region": "italy",
			"coffee": "Espresso", "machine": "moka", "par": 480.0,
			"landmarks": ["pizzeria", "leaning_tower", "lemon_grove"],
		},
		{
			"name": "Japan · Snow-Capped Cone",
			"blurb": "Cherry blossoms, pine forests and a tall snowy peak.",
			"size": 245.0, "seed": 47,
			"volcano_height": 40.0, "volcano_radius": 50.0,
			"lakes": 3, "lake_radius": Vector2(8.0, 11.0),
			"palette": {
				"sand": Color(0.86, 0.8, 0.66), "grass": Color(0.36, 0.66, 0.32), "grass_dark": Color(0.18, 0.45, 0.22),
				"rock": Color(0.3, 0.27, 0.28), "snow": Color(0.96, 0.97, 1.0), "snow_height": 24.0, "dirt": Color(0.62, 0.54, 0.44),
			},
			"water": [Color(0.25, 0.7, 0.8), Color(0.03, 0.25, 0.48)],
			"sky": [Color(0.3, 0.5, 0.88), Color(0.88, 0.85, 0.9)],
			"fog": Color(0.86, 0.84, 0.9), "fog_density": 0.0028,
			"props": [["cherry", 110, 0.8, 14.0, 0.4], ["pine", 150, 0.8, 22.0, 0.45], ["bush", 70, 0.8, 13.0, 0.45], ["grass", 240, 0.7, 20.0, 0.5]],
			"villages": 4, "houses": Vector2i(9, 13), "house_styles": ["japanese"],
			"villagers": 8, "shirts": SHIRTS_JAPAN,
			"animals": ["deer", "snowmonkey"], "animal_count": 28,
			"trucks": 3, "helis": 2, "heli_delay": 32.0,
			"ice_blocks": 6, "vineyards": 0,
			"win": "The cone is conquered!",
			"region": "japan",
			"coffee": "Hot Canned Coffee", "machine": "vending", "par": 540.0,
			"landmarks": ["castle", "sushi", "ramen_stand", "koi_pond", "onsen", "zen_garden", "vending"],
		},
		{
			"name": "Indonesia · Ring of Fire",
			"blurb": "Dense jungle, rice paddies and stilt villages. The final eruption!",
			"size": 255.0, "seed": 59,
			"volcano_height": 34.0, "volcano_radius": 44.0,
			"lakes": 8, "lake_radius": Vector2(4.5, 7.0),
			"palette": {
				"sand": Color(0.9, 0.82, 0.6), "grass": Color(0.3, 0.7, 0.25), "grass_dark": Color(0.12, 0.45, 0.15),
				"rock": Color(0.3, 0.25, 0.22), "snow": Color(0.95, 0.97, 1.0), "snow_height": 999.0, "dirt": Color(0.62, 0.46, 0.3),
			},
			"water": [Color(0.3, 0.8, 0.7), Color(0.02, 0.3, 0.45)],
			"sky": [Color(0.25, 0.45, 0.85), Color(0.8, 0.86, 0.88)],
			"fog": Color(0.78, 0.85, 0.86), "fog_density": 0.003,
			"props": [["jungle", 180, 0.8, 16.0, 0.45], ["palm", 90, 0.8, 7.0, 0.35], ["bush", 130, 0.8, 15.0, 0.5], ["grass", 240, 0.7, 18.0, 0.5]],
			"villages": 5, "houses": Vector2i(8, 11), "house_styles": ["stilt"],
			"villagers": 7, "shirts": SHIRTS_TROPICAL,
			"animals": ["monkey", "chicken", "komodo", "orangutan"], "animal_count": 30,
			"trucks": 5, "helis": 3, "heli_delay": 15.0,
			"ice_blocks": 0, "vineyards": 0,
			"win": "THE WHOLE WORLD IS BURNED!",
			"region": "indonesia",
			"coffee": "Kopi Tubruk from Java", "machine": "kopi", "par": 600.0,
			"landmarks": ["rice_terraces", "gamelan", "batik", "satay", "wayang", "rafflesia", "rafflesia"],
		},
	]
