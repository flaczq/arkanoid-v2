# Stan Projektu — ARPGnoid v2 (Loop Hero × Arkanoid Autobattler)

Dokument przekazania kontekstu dla pracy nad prototypem w **Godot 4.7.2** (`1280×720`, główna scena `res://scenes/main/Main.tscn`).

---

## 1. Podsumowanie statusu i weryfikacji

- **Stan kompilacji:** Projekt uruchamia się czysto w Godocie (`res://scenes/main/Main.tscn`) z **0 błędów i 0 ostrzeżeń** w logach `game` i `editor`.
- **Zweryfikowano wizualnie na zrzutach ekranu:**
  - Autonomiczna pętla Okrążeń (`OKRĄŻENIE 1 → 2 → 3`), `CELOWANIE → SALWA → KONTRATAK → NOWE OKRĄŻENIE`.
  - Jednolity styl `v6_crayon` (kreskówkowa rysowanka kolorowana kredką, kreski wystające miejscami poza obrys): platforma z W1, klocki/wrogowie/boss z S1, tło i drewniana rama z pnączami z W5.
  - Siatka Loop Hero `7×5` mieszcząca się idealnie wewnątrz ramy (`64..796 × 60..535`), platforma w pełni widoczna nad dolną belką (`y ≈ 503`).
  - Dolny pasek kart `CardHandBar` (`max 6`) z tooltipami i auto-pauzą planowania.
  - Panel po prawej: `OKRĄŻENIE`, `BOSS: %`, 4 statystyki, 4 sloty bohatera (`WYRZUTNIA`, `OBUDOWA`, `TARCZA`, `AMULET`), `TORBA ŁUPU (8)` FIFO, `BONUSY Z PLANSZY` oraz `Auto⏸ / 1× / 2× / ⏸`.

---

## 2. Zasoby graficzne (`assets/prototypes/v6_crayon/`)

Wszystkie 11 ról zarejestrowane w `assets/prototypes/v6_crayon/manifest.json` (wycinane z białego tła przez `tools/crayon_pack.py` z zachowaniem białek oczu i wystających kresek):
- `paddle_v1.png` (W1 kredką), `ball_v1.png`
- `brick_normal_v1.png`, `brick_special_v1.png` (stalowo-niebieski z nitami), `brick_treasure_v1.png` (złoty z gwiazdką), `brick_explosive_v1.png` (czerwony z płomieniem)
- `enemy_basic_v1.png` (S1 czerwona kostka), `enemy_ranged_v1.png` (S1 turkusowa kostka), `enemy_heavy_v1.png` (S1 opancerzony boss)
- `bg_floor_v1.png` (W5 polana kredką), `room_frame_v1.png` (W5 drewniana rama z pnączami)

---

## 3. Najważniejsze pliki

- `scripts/core/tile_card_data.gd` — 7 kart kafelków Loop Hero (`Łąka`, `Kamieniołom`, `Gniazdo`, `Kuźnia`, `Beczka`, `Skarbiec`, `Latarnia`).
- `scripts/core/item_data.gd`, `scripts/core/hero_stats.gd`, `scripts/systems/loot_generator.gd`, `scripts/systems/inventory_system.gd`, `scripts/systems/save_manager.gd` (`SAVE_VERSION = 13`).
- `scripts/entities/arena.gd`, `scripts/entities/hero.gd`, `scripts/entities/ball.gd`, `scripts/entities/brick.gd`, `scripts/entities/enemy.gd`.
- `scripts/ui/card_hand_bar.gd`, `scripts/ui/inventory_panel.gd`, `scripts/ui/item_tooltip.gd`, `scripts/ui/main_controller.gd`, `scenes/main/Main.tscn`.
- `tools/crayon_pack.py` — pipeline wycinania BFS z białego tła dla grafik kredkowych.
