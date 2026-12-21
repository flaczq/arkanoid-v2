class_name TileCardData
extends RefCounted

enum TileKind { MEADOW, QUARRY, NEST, FORGE, POWDER, TREASURY, BEACON }

var id: String = ""
var kind: TileKind = TileKind.MEADOW
var title: String = "Łąka"
var category: String = "TEREN" # "TEREN" | "KLOCEK"
var short_effect: String = ""
var full_desc: String = ""
var synergy_hint: String = ""
var accent_color: Color = Color(0.29, 0.66, 0.32, 1.0)
var boss_fill: float = 8.0
var cooldown_loops: int = 0

static var _next_id: int = 1


static func create(p_kind: TileKind) -> TileCardData:
	var c := TileCardData.new()
	c.id = "card_%d_%d" % [int(p_kind), _next_id]
	_next_id += 1
	c.kind = p_kind

	match p_kind:
		TileKind.MEADOW:
			c.title = "Łąka"
			c.category = "TEREN"
			c.short_effect = "+1 HP/okr."
			c.full_desc = "Co okrążenie leczy +1 HP platformy."
			c.synergy_hint = "Obok Kamieniołomu lub Kuźni = Kwitnąca Łąka (+2 HP/okr.)."
			c.accent_color = Color(0.29, 0.66, 0.32, 1.0) # #4AA851
			c.boss_fill = 8.0
			c.cooldown_loops = 0
		TileKind.QUARRY:
			c.title = "Kamieniołom"
			c.category = "KLOCEK"
			c.short_effect = "+2 Max HP"
			c.full_desc = "Stawia pancerny klocek S1 i daje +2 Max HP na stałe. Odnawia klocek co 3 okrążenia."
			c.synergy_hint = "Wzmacnia sąsiednią Łąkę do Kwitnącej (+2 HP/okr.)."
			c.accent_color = Color(0.37, 0.50, 0.64, 1.0) # #5E7FA3
			c.boss_fill = 8.0
			c.cooldown_loops = 3
		TileKind.NEST:
			c.title = "Gniazdo"
			c.category = "TEREN"
			c.short_effect = "Wróg co 2 okr."
			c.full_desc = "Co 2 okrążenia przywołuje wroga S1 na sąsiednim wolnym polu (źródło łupu i kart!)."
			c.synergy_hint = "Postaw blisko Kuźni lub Beczek Prochu dla szybkiego łupu."
			c.accent_color = Color(0.86, 0.27, 0.27, 1.0) # #DB4446
			c.boss_fill = 8.0
			c.cooldown_loops = 2
		TileKind.FORGE:
			c.title = "Kuźnia"
			c.category = "TEREN"
			c.short_effect = "+1 Atak kulek"
			c.full_desc = "Pasywnie dodaje +1 Atak wszystkim kulkom. Kulka przelatująca nad Kuźnią rozbłyska (+25% obr.)."
			c.synergy_hint = "Wzmacnia sąsiednią Łąkę do Kwitnącej (+2 HP/okr.)."
			c.accent_color = Color(0.91, 0.48, 0.14, 1.0) # #E87A24
			c.boss_fill = 8.0
			c.cooldown_loops = 0
		TileKind.POWDER:
			c.title = "Beczka"
			c.category = "KLOCEK"
			c.short_effect = "Wybuch co 2"
			c.full_desc = "Stawia wybuchowy klocek S1, który rani sąsiadów. Odnawia się co 2 okrążenia."
			c.synergy_hint = "Świetna obok Gniazda Kostek i Skarbca."
			c.accent_color = Color(0.83, 0.22, 0.22, 1.0) # #D43838
			c.boss_fill = 8.0
			c.cooldown_loops = 2
		TileKind.TREASURY:
			c.title = "Skarbiec"
			c.category = "KLOCEK"
			c.short_effect = "Złoty łup"
			c.full_desc = "Stawia złoty klocek z gwarantowanym łupem."
			c.synergy_hint = "Otocz 4 kafelkami (góra/dół/lewo/prawo), aby wybuchnął Rzadkim/Unikalnym przedmiotem + 2 kartami!"
			c.accent_color = Color(0.92, 0.64, 0.13, 1.0) # #EBA420
			c.boss_fill = 10.0
			c.cooldown_loops = 0
		TileKind.BEACON:
			c.title = "Latarnia"
			c.category = "TEREN"
			c.short_effect = "+1 Odb. / +12%"
			c.full_desc = "Daje +1 odbicie każdej kulki i +12% szybkości lotu salwy."
			c.synergy_hint = "Kumuluje się — świetna z wieloma kulkami!"
			c.accent_color = Color(0.56, 0.35, 0.84, 1.0) # #8E5AD6
			c.boss_fill = 8.0
			c.cooldown_loops = 0
	return c


static func roll_card(loop_num: int = 1) -> TileCardData:
	var pool: Array[TileKind] = [
		TileKind.MEADOW,
		TileKind.MEADOW,
		TileKind.QUARRY,
		TileKind.QUARRY,
		TileKind.FORGE,
		TileKind.POWDER,
		TileKind.POWDER,
		TileKind.NEST,
		TileKind.BEACON,
	]
	if loop_num >= 2:
		pool.append(TileKind.TREASURY)
		pool.append(TileKind.FORGE)
		pool.append(TileKind.NEST)
	var picked: TileKind = pool[randi() % pool.size()]
	return create(picked)


static func create_starter_hand() -> Array[TileCardData]:
	return [
		create(TileKind.MEADOW),
		create(TileKind.QUARRY),
		create(TileKind.POWDER),
	]


func to_dict() -> Dictionary:
	return {
		"id": id,
		"kind": int(kind),
	}


static func from_dict(d: Dictionary) -> TileCardData:
	var k_int: int = clampi(int(d.get("kind", 0)), 0, 6)
	var c: TileCardData = create(k_int as TileKind)
	var saved_id: String = str(d.get("id", ""))
	if not saved_id.is_empty():
		c.id = saved_id
	return c
