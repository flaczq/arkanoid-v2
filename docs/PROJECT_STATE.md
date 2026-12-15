# Stan Projektu — ARPGnoid v2 (Bojowa Kura)

Dokument przekazania kontekstu dla kolejnych sesji pracy nad prototypem w **Godot 4.7.2** (`1280×720`, główna scena `res://scenes/main/Main.tscn`).

---

## 1. Podsumowanie statusu i weryfikacji

- **Stan kompilacji:** Projekt uruchamia się czysto w Godocie (`res://scenes/main/Main.tscn`) z **0 błędami** w logach `game` i `editor`.
- **Zweryfikowano wizualnie na zrzutach ekranu:**
  - Jasna, słoneczna polana (`EXPLORE`) z wielkooką Bojową Kurą, dymkiem celu, drzewkami/pniakami, stokrotkami i 3 dzikimi zwierzętami (`LIS`, `BORSUK`, `KNUR BOSS`) w okręgach terytorium.
  - Jasny, kremowo-drewniany panel po prawej z plecakiem w kształcie Kury (`KURA (20/28) • UKŁADANIE`), czerwonym grzebieniem, dziobem, ogonem, nóżkami i schowkiem (`SCHOWEK (0/7)` + kosz).
  - Ekran przygotowania do tury (`TURA 1 • PRZYGOTOWANIE`) z bocznym widokiem Kury i Lisa na łące, dymkiem intencji wroga (`Szybkie Ugryzienie: 2 obr.`) oraz przyciskiem `▶ WALCZ! [Spacja]`.
- **Uwaga do dalszego testu:** Podczas ostatniej weryfikacji w stanie `BATTLE_PREP` wciśnięto `launch_ball` przez `game_manage`, ale nie odczekano kolejnego kroku lub przycisku myszy na `▶ WALCZ!`, więc pełne przejście przez `BATTLE_PLAYER_TURN` -> `BATTLE_ENEMY_TURN` -> `BATTLE_VICTORY` warto jeszcze raz przeklikać w nowej sesji.

---

## 2. Historia decyzji projektowych (dlaczego jest tak, jak jest)

1. **Odrzucono:** Dark Gothic, styl „robotyczny”, motyw rycerza/katedry, ręczne sterowanie *Bionic Commando* (WASD + hak), chaotyczną walkę w czasie rzeczywistym oraz 1:1 kopię układu Pokémon.
2. **Przyjęto:**
   - **Jasny styl bajkowy / kreskówkowy** z grubymi konturami (`#2C1E16`) i wielkimi błyszczącymi oczami u bohaterki i przeciwników.
   - **Spokojną eksplorację** z czytelną intencją Kury (`Idę po: ...` / `Idę do: ...`).
   - **Turową walkę taktyczną** — przed każdą turą gracz widzi ruch wroga i ma nieograniczony czas na konfigurację przedmiotów w plecaku Kury przed kliknięciem `▶ WALCZ!`.

---

## 3. Maszyna stanów i pętla walki (`Arena`)

Zdefiniowana w `scripts/entities/arena.gd`:
`enum Phase { EXPLORE, BATTLE_INTRO, BATTLE_PREP, BATTLE_PLAYER_TURN, BATTLE_ENEMY_TURN, BATTLE_VICTORY, INTERMISSION, GAME_OVER }`

- **`EXPLORE`:** `Hero.step_explore_chicken()` prowadzi Kurę spokojnym tempem (`64 + bonus` px/s) kolejno do: wskazanego kliknięciem punktu -> najbliższego `LootDrop` (pauza `0.50s` na podniesienie) -> najbliższego wroga (najpierw `FOX`/`BADGER`, na końcu `BOAR_BOSS`).
- **`BATTLE_INTRO` (`0.35s`) -> `BATTLE_PREP`:**
  - `InventorySystem.set_turn_lock(false)` odblokowuje plecak.
  - `Enemy.get_intent_for_turn(_turn_num)` wylicza deklarowaną akcję wroga (label, damage, block) i wyświetla ją w dymku nad wrogiem.
  - `MainController` pokazuje przycisk `▶ WALCZ! [Spacja]` (`battle_prep_changed(true, turn_num)`).
- **`BATTLE_PLAYER_TURN` (start przez `arena.start_player_turn()`):**
  - `InventorySystem.set_turn_lock(true, ...)` blokuje plecak.
  - Kolejka `_turn_action_queue` zbiera wszystkie przedmioty z `InventorySystem.get_ordered_placed_entries()` (sortowanie `pos.x` rosnąco, potem `pos.y` rosnąco), a na końcu dodaje podstawowe dziobnięcie Kury (`"peck"`).
  - Każdy przedmiot uruchamia się co `0.72s` (z podświetleniem kolumny i dolnym banerem akcji), a dziobnięcie co `0.78s`.
- **`BATTLE_ENEMY_TURN`:** `0.50s` zapowiedzi -> wykonanie intencji wroga (`block_hp` + obrażenia po sprawdzeniu Tarczy, Uniku `has_dodge_roll` i postawy Defensywnej) -> `0.78s` -> powrót do `BATTLE_PREP` dla `_turn_num + 1`.
- **`BATTLE_VICTORY` (`1.15s`):** Leczenie Kury (`2.0 + life_leech_per_kill`), losowy łup do schowka, odblokowanie plecaka, powrót do `EXPLORE` (lub `_enter_intermission()` po wyczyszczeniu polany).

---

## 4. Plecak Kury, przedmioty i przeciwnicy

### Siatka plecaka (`InventorySystem`)
- Siatka `7×6` (`42` komórki), z czego **`28` komórek należy do sylwetki Kury** (`is_cell_in_shape(cell)`):
  - `20` startowych (`CHICKEN_STARTER_CELLS`): głowa `(4, 0)`, ogon/szyja `(0, 1), (3, 1), (4, 1)`, korpus/brzuch `(0..5, 2)`, `(1..5, 3)`, `(2..4, 4)`, łapki `(2, 5), (4, 5)`.
  - `8` do odblokowania (`UNLOCK_ORDER`): `(5, 1), (1, 1), (6, 2), (0, 3), (6, 3), (1, 4), (5, 4), (3, 0)`.
- Startowy zestaw: `Kogucia Ostroga` w `(3, 2)` + `Kamyk do Dzioba` w `(4, 2)` (aktywne kombo `★ Ostra Ostroga`).

### Przedmioty zwierzęce (`ItemData`, `LootGenerator`, `ItemGlyphs`)
Enum `SlotType` zachował oryginalne klucze dla stabilności zapisu/kompatybilności, ale wszystkie nazwy, ikony wektorowe i efekty są zwierzęce:
- `WEAPON` -> **Kogucia Ostroga** (`OSTROGA`)
- `HELM` -> **Skorupka** (`SKORUPKA`)
- `ARMOR` -> **Gęste Pióra** (`PUCHOWA ZBROJA`)
- `OFFHAND` -> **Tarcza Skrzydła** (`SKRZYDŁO`)
- `BOOTS` -> **Kurze Łapki** (`ŁAPKI`)
- `CARROT` -> **Marchewka** (`MARCHEWKA`)
- `ROPE` -> **Dżdżownica** (`DŻDŻOWNICA`)
- `WHETSTONE` -> **Kamyk** (`KAMYK`)
- `BUCKLER` -> **Gniazdo** (`GNIAZDO`)
- `DAGGER` -> **Bojowe Jajko** (`JAJKO`)
- `HERB` -> **Złote Ziarno** (`ZIARNO`)
- `FLINT` -> **Ostra Papryczka** (`PAPRYCZKA`)
- `RING` -> **Złoty Dzwonek** (`DZWONEK`)

### Przeciwnicy (`Enemy`)
- `FOX` (**DZIKI LIS**): `Szybkie Ugryzienie` / co 3. turę `Skok Lisa`.
- `BADGER` (**LEŚNY BORSUK**): naprzemiennie `Twardy Cios` oraz `Obrona + Pazur` (z `block_hp`).
- `BOAR_BOSS` (**BOSS: DZIKI KNUR**): `Taran` (z `block_hp`) / co 2. turę `Szarża Knura!`.

---

## 5. Jednolita paleta kolorów (*Bright Cozy Cartoon*)

- Kontury i główny tekst (`OUTLINE_INK` / `TEXT_DARK`): `#2C1E16` (`Color(0.173, 0.118, 0.086, 1.0)`)
- Trawa polany (`MEADOW_GRASS`): `#7DBE60` (`Color(0.490, 0.745, 0.376, 1.0)`)
- Żywopłot / obramowanie łąki (`MEADOW_BORDER`): `#549146` (`Color(0.329, 0.569, 0.275, 1.0)`)
- Ścieżka (`DIRT_PATH`): `#D8BC8A` (`Color(0.847, 0.737, 0.541, 1.0)`)
- Panel główny (`PANEL_BG`): `#F7ECD4` (`Color(0.969, 0.925, 0.831, 1.0)`)
- Wgłębienia panelu (`PANEL_INSET`): `#E6D5B4` (`Color(0.902, 0.835, 0.706, 1.0)`)
- Jasna karta / odblokowane pole (`CARD_SURFACE`): `#FDF7E9` (`Color(0.992, 0.969, 0.914, 1.0)`)
- Zablokowane pole (`CELL_LOCKED`): `#D2C09F` (`Color(0.824, 0.753, 0.624, 1.0)`)
- Ciepła ramka drewniana (`BORDER_WARM`): `#8E6D4C` (`Color(0.557, 0.427, 0.298, 1.0)`)
- Akcenty: `SUNNY_GOLD` `#EBA420`, `BERRY_RED` `#DB4446`, `SKY_BLUE` `#3F96DE`, `LEAF_GREEN` `#3DA85B`.

---

## 6. Mapa najważniejszych plików

- `scenes/main/Main.tscn` — główny układ (`ArenaHost` 860×720 + `InventoryPanel` 420×720, `TopHud`, `ControlsBar`, nakładki pauzy/nagrody/przegranej).
- `scripts/ui/main_controller.gd` — kontroler UI, przycisk `▶ WALCZ! [Spacja]`, podpowiedzi, tooltipy, zapis/odczyt, wybór nagród po polanie.
- `scripts/entities/arena.gd` — maszyna stanów eksploracji i turowej walki, efekty `apply_relic_trigger()`, rysowanie słonecznej polany.
- `scripts/entities/pokemon_battle_view.gd` — boczna scena kreskówkowej walki (niebo, chmurki, wzgórza, stodoła, Kura vs wróg, dymek intencji, wstęga tury, baner akcji, latające pociski i popupy).
- `scripts/entities/hero.gd` — `draw_chicken_sprite()` (wielkooka Bojowa Kura) i `step_explore_chicken()`.
- `scripts/entities/enemy.gd` — `draw_animal_sprite()` (Lis, Borsuk, Knur Boss), `get_intent_for_turn()`, `block_hp`, rysowanie stref na mapie.
- `scripts/entities/brick.gd` & `scripts/entities/loot_drop.gd` — kreskówkowe krzewy/pniaki z grzybami oraz karty przedmiotów na łące.
- `scripts/systems/inventory_system.gd` — siatka Kury `7×6`, `get_ordered_placed_entries()`, `set_turn_lock()`, `trigger_single_entry()`.
- `scripts/systems/map_builder.gd` — `build_meadow_map()` (przeszkody, 3 przedmioty startowe, 3 zwierzęta).
- `scripts/systems/loot_generator.gd`, `scripts/core/item_data.gd`, `scripts/core/hero_stats.gd`, `scripts/systems/skill_pool.gd` — zwierzęce przedmioty, kombosy, serie, statystyki i umiejętności.
- `scripts/ui/backpack_grid.gd`, `scripts/ui/inventory_panel.gd`, `scripts/ui/item_slot.gd`, `scripts/ui/item_tooltip.gd`, `scripts/ui/item_glyphs.gd`, `scripts/ui/theme_factory.gd` — rysowanie sylwetki Kury i cały jasny interfejs.
- `scripts/systems/save_manager.gd` — `SAVE_VERSION = 11`.

---

## 7. Sugerowane następne kroki dla kolejnej sesji

1. **Test pełnej tury walki na żywo:** Uruchomić grę przez `godot-ai`, wejść w `BATTLE_PREP`, kliknąć przycisk `▶ WALCZ!` (lub sprawdzić dlaczego `Spacja` w `game_manage` nie uruchomiła tury, jeśli fokus/akcja wymagała kliknięcia) i zweryfikować wizualnie `BATTLE_PLAYER_TURN`, `BATTLE_ENEMY_TURN` oraz `BATTLE_VICTORY`.
2. **Czytelność przedmiotów podczas konfiguracji:** Sprawdzić, czy na tooltipach i podglądach kombo gracz od razu rozumie kolejność aktywacji (od lewej do prawej, z góry na dół) oraz dokładny wpływ przedmiotów na nadchodzącą turę.
3. **Dalsze szlifowanie prototypu wg odczuć z gry:** Balans HP/obrażeń, tempo animacji tury (`0.72s`), różnorodność zachowań Lisa/Borsuka/Knura oraz ewentualne usunięcie nieużywanych starszych funkcji w `map_builder.gd` / `hero.gd`.
