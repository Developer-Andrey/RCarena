class_name Data
## Все характеристики машин, карт и режимов. Новую машину добавляют одной строкой в CARS.

# speed/accel/turn/grip — ходовые; mass — масса; ram — сила тарана; stab — устойчивость к волне;
# push — сила волны; nitro — эффективность нитро. body — тип кузова (см. car_model.gd)
const CARS := [
	{"name": "Гоночный багги", "body": "buggy", "color": Color(1.0, 0.5, 0.05), "speed": 16.0, "accel": 25.0, "turn": 3.1, "grip": 6.5, "mass": 0.85, "ram": 0.8, "stab": 0.88, "push": 1.0, "nitro": 1.0},
	{"name": "Монстр-трак", "body": "monster", "color": Color(0.2, 0.7, 0.25), "speed": 12.5, "accel": 19.0, "turn": 2.4, "grip": 7.5, "mass": 1.5, "ram": 1.4, "stab": 1.3, "push": 0.9, "nitro": 0.85},
	{"name": "Спорткар", "body": "sport", "color": Color(0.9, 0.08, 0.1), "speed": 18.0, "accel": 23.0, "turn": 2.8, "grip": 8.0, "mass": 0.9, "ram": 0.9, "stab": 0.9, "push": 0.95, "nitro": 1.0},
	{"name": "Раллийная", "body": "rally", "color": Color(0.1, 0.35, 0.9), "speed": 15.0, "accel": 22.0, "turn": 2.9, "grip": 9.0, "mass": 1.05, "ram": 1.0, "stab": 1.0, "push": 1.0, "nitro": 1.0},
	{"name": "Дрифт-кар", "body": "drift", "color": Color(0.6, 0.15, 0.85), "speed": 16.0, "accel": 23.0, "turn": 3.4, "grip": 4.0, "mass": 0.95, "ram": 0.95, "stab": 0.95, "push": 1.05, "nitro": 1.15},
	{"name": "Внедорожник", "body": "offroad", "color": Color(0.85, 0.7, 0.1), "speed": 13.5, "accel": 21.0, "turn": 2.6, "grip": 8.5, "mass": 1.3, "ram": 1.2, "stab": 1.15, "push": 0.95, "nitro": 0.95},
	{"name": "Классика", "body": "classic", "color": Color(0.1, 0.7, 0.7), "speed": 15.0, "accel": 22.0, "turn": 2.8, "grip": 7.0, "mass": 1.0, "ram": 1.0, "stab": 1.0, "push": 1.1, "nitro": 1.0},
	{"name": "Футуристичная", "body": "future", "color": Color(0.85, 0.9, 0.95), "speed": 16.0, "accel": 22.0, "turn": 2.9, "grip": 7.0, "mass": 0.95, "ram": 0.85, "stab": 0.92, "push": 1.2, "nitro": 1.1},
	{"name": "Тяжеловес", "body": "heavy", "color": Color(0.35, 0.4, 0.3), "speed": 11.5, "accel": 18.0, "turn": 2.3, "grip": 8.0, "mass": 1.65, "ram": 1.5, "stab": 1.4, "push": 0.85, "nitro": 0.8},
	{"name": "Спидстер", "body": "speedster", "color": Color(0.95, 0.95, 0.1), "speed": 19.0, "accel": 24.0, "turn": 2.6, "grip": 6.5, "mass": 0.8, "ram": 0.75, "stab": 0.82, "push": 0.95, "nitro": 1.2},
]
const MODES := {"arena": "Битва на арене", "team": "Командная битва", "race": "Гонки"}
const MODE_HINTS := {"arena": "Каждый сам за себя. Останься последним на платформе.",
	"team": "Две команды. Вытолкните всех соперников.",
	"race": "Три круга по трассе с контрольными точками."}
const MAPS := {
	"sky": {"name": "Небесная", "race": false, "text": "Зелёный остров в облаках"},
	"industrial": {"name": "Заводская", "race": false, "text": "Ящики, бочки и трамплины"},
	"neon": {"name": "Неоновая", "race": false, "text": "Яркие огни ночного города"},
	"desert": {"name": "Пустынная", "race": false, "text": "Песок и перекати-поле"},
	"rainy": {"name": "Дождливая", "race": false, "text": "Дождь: скользко!"},
	"circuit": {"name": "Лесная трасса", "race": true, "text": "Плавные повороты в лесу"},
	"sunset": {"name": "Закатная трасса", "race": true, "text": "Быстрая трасса на закате"},
}
const TEAM_COLORS := [Color(0.2, 0.55, 1.0), Color(1.0, 0.3, 0.25)]
const MAX_PLAYERS := 5        # людей в комнате
const MAX_CARS := 6           # машин в матче (3 на 3)
const AVATARS := 8
const LEVELS := ["Лёгкий", "Средний", "Сложный"]

static func maps_for(mode: String) -> Array:
	return MAPS.keys().filter(func(k): return MAPS[k]["race"] == (mode == "race"))
