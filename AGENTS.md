# ARPGnoid v2 — Zasady Projektu i Pamięć Kontekstu

Ten plik jest automatycznie ładowany na początku każdego nowego czatu w tym repozytorium. Szanuj poniższe ustalenia projektowe i **nie pytaj ponownie o rzeczy już rozstrzygnięte**.

Pełna dokumentacja techniczna, mapa plików i szczegóły mechanik znajdują się w: `docs/PROJECT_STATE.md`.

## 1. Język i styl pracy
- **Język komunikacji i UI:** Polski (wszystkie teksty w grze, opisy przedmiotów, komunikaty walki).
- **Tryb pracy:** Szybki, iteracyjny prototyp w **Godot 4.7.2** (`1280×720`, główna scena `res://scenes/main/Main.tscn`).
- **Weryfikacja zmian:** Po zmianach uruchamiaj projekt przez serwer MCP `godot-ai` (`project_run(mode="main")`), sprawdzaj `logs_read(source="game")` i `logs_read(source="editor")` (0 błędów) oraz wykonuj zrzuty ekranu (`editor_screenshot(source="game")`) do wizualnej weryfikacji, po czym zatrzymuj grę (`project_manage(op="stop")`).

## 2. Ustalona tożsamość gry (Stan obecny)
- **Gatunek i pętla (Opcja C — Autobonker, *BALL x PIT* × *Backpack Battles*):** zamknięty pokój z klockami i wrogami po lewej, ekwipunek `6×5` po prawej, a po oczyszczeniu pokoju wybór drzwi do kolejnego pokoju.
- **Faza walki i sterowanie platformą:** platforma-wyrzutnia na dole; gracz celuje myszą i puszcza salwę kulek (metodyczne, wolniejsze tempo turowe; odbicia od wszystkich 4 ścian, kolory kulek zależne od liczby odbić, brak straty życia za dół — obrażenia wyłącznie z ataków/pocisków wrogów). Spadające przedmioty są fizycznie łapane platformą. Ruch platformy `A/D` / `←/→` we wszystkich aktywnych fazach oraz przytrzymanie LPM przy łapaniu i unikach.
- **Faza plecaka (odblokowana przed strzałem i między pokojami):** spokojne układanie siatki `6×5` (`30` pól; `16` startowych, `+2` po pokoju) i synergii sąsiedztwa przed strzałem (`AIMING`) oraz między pokojami (`INTERMISSION`). Brak górnego paska HUD i paska bossa — żywe HP i tarcza wyświetlane są w panelu ekwipunku po prawej; tooltipy w stylu PoE2 po najechaniu.
- **Style prototypowe:** główny styl to `v5_paper` (**W5 — Gwasz**, skorygowany kontrast + polubiona platforma/golem z W1). Zachowane wzorce: `W1` (`V1-PADDLE-V1`, `V1-ENEMY-HEAVY-V1`, `V1-BRICK-NORMAL-V1`) i `S1` (`S1-PADDLE-V2`, `S1-ENEMY-HEAVY-V1`). Odrzucone i usunięte: `W6`, reszta `W1`, `W2`, `W3`, `W4`, `S2`, `S3`.
- **Renderowanie:** czyste, jasne **Unlit 2D** (`Sprite2D`, bez map normalnych, bez `PointLight2D`, bez shaderów post-processingu), drzewa 2.5D rzucające cień na wrogów, czytelne w niskiej rozdzielczości; szczegóły przedmiotów po najechaniu (tooltipy PoE2). Bez dolnego paska podpowiedzi sterowania.

## 3. Kierunki ODRZUCONE
- **NIE** wracaj do turowej walki z `PokemonBattleView` ani do eksploracji z chodzącą Kurą i sylwetką kury w plecaku.
- **NIE** dodawaj utraty życia przy dotknięciu dolnej ściany przez kulkę.

## 4. Kluczowe kontrakty techniczne
- **Plecak (`InventorySystem`):** Siatka `6×5` (`30` pól), `16` pól startowych (`x=1..4, y=1..4`). Start po resecie: miecz/ostroga `(2, 2)` i kamyk `(3, 2)`.
- **Zapis gry (`SaveManager`):** `SAVE_VERSION = 12` (zapis w `user://arpgnoid_v2_save.json`).
- **Dashboard projektu:** serwer dashboardu jest domyślnie **wyłączony** (kod zachowany w `tools/dashboard/server.py`, uruchamiany ręcznie na `http://127.0.0.1:8765`, łączy `tools/dashboard/agents/*.json` i `assets/prototypes/*/manifest.json`, z narzędziem do zakreślania Paint zapisującym uwagi w `tools/dashboard/feedback/`).
