# Stan Projektu — ARPGnoid v2 (Arkanoid Auto-Battler)

Dokument przekazania kontekstu dla pracy nad prototypem w **Godot 4.7.2** (`1280×720`, główna scena `res://scenes/main/Main.tscn`).

---

## 1. Podsumowanie statusu i weryfikacji

- **Stan kompilacji:** Projekt uruchamia się czysto w Godocie (`res://scenes/main/Main.tscn`) z **0 błędami** w logach `game` i `editor`.
- **Zweryfikowano wizualnie na zrzutach ekranu (`tools/dashboard/screenshots/`):**
  - 4-ścienna arena Arkanoid z odbiciem kulki od wszystkich ścian, fazowanymi klockami z mapą normalnych, strzelającymi wrogami i spadającym łupem.
  - Autonomiczna paletka AI odbijająca kulkę i unikająca pocisków.
  - Prostokątny plecak `6×5` (`PLECAK (16/30)`) z pasywnymi statystykami (`HP`, `ATAK`, `SZYBKOŚĆ`), aktywną synergią `★ Ostra Ostroga` i schowkiem `0/7`.
  - Przełącznik 3 stylów prototypowych (`S1` / `S2` / `S3`) działający na żywo w lewym dolnym rogu areny.

---

## 2. Prototypy 2D (`assets/prototypes/`)

Każdy model ma wersję diffuse (`*.png`), mapę normalnych (`*_n.png`) i mapę specular (`*_s.png`) wygenerowane przez `tools/gen_normals.py` i zarejestrowane w `manifest.json`:
- **Styl 1 (`s1_plank`):** `S1-PADDLE-V1/V2`, `S1-ENEMY-BASIC-V1/V2`, `S1-ENEMY-HEAVY-V1`
- **Styl 2 (`s2_dark_sword`):** `S2-PADDLE-V1/V2`, `S2-ENEMY-BASIC-V1/V2`, `S2-ENEMY-HEAVY-V1/V2`
- **Styl 3 (`s3_robot`):** `S3-PADDLE-V1/V2`, `S3-ENEMY-BASIC-V1/V2`, `S3-ENEMY-HEAVY-V1/V2`

---

## 3. Najważniejsze pliki

- `scripts/entities/arena.gd`, `scripts/systems/map_builder.gd` — pętla `READY / COMBAT / INTERMISSION / GAME_OVER`, 4-ścienna fizyka, ładowanie stylów `apply_style_pack()`.
- `scripts/entities/hero.gd`, `scripts/entities/ball.gd`, `scripts/entities/enemy.gd`, `scripts/entities/brick.gd` — AI paletki (`step_ai_paddle`), odbicia od 4 ścian + `PointLight2D`, strzelający wrogowie (`step_arkanoid`), `CanvasTexture`.
- `scripts/vfx/arena_lighting.gd`, `shaders/sprite_rim_normal.gdshader`, `shaders/arena_post_process.gdshader` — warstwowe oświetlenie 2D, `WorldEnvironment` (ACES + HDR Glow) i post-processing.
- `scripts/systems/inventory_system.gd`, `scripts/core/hero_stats.gd`, `scripts/ui/backpack_grid.gd`, `scripts/ui/inventory_panel.gd`, `scripts/systems/save_manager.gd` — siatka `6×5`, `SAVE_VERSION = 12`.
- `tools/dashboard/server.py`, `tools/dashboard/index.html`, `tools/dashboard/state.json`, `tools/gen_normals.py` — dashboard projektu na `http://127.0.0.1:8765` i pipeline map normalnych.
