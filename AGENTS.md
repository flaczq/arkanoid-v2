# ARPGnoid v2 — Zasady Projektu i Pamięć Kontekstu

Ten plik jest automatycznie ładowany na początku każdego nowego czatu w tym repozytorium. Szanuj poniższe ustalenia projektowe i **nie pytaj ponownie o rzeczy już rozstrzygnięte**.

Pełna dokumentacja techniczna, mapa plików i szczegóły mechanik znajdują się w: `docs/PROJECT_STATE.md`.

## 1. Język i styl pracy
- **Język komunikacji i UI:** Polski (wszystkie teksty w grze, opisy przedmiotów, komunikaty walki).
- **Tryb pracy:** Szybki, iteracyjny prototyp w **Godot 4.7.2** (`1280×720`, główna scena `res://scenes/main/Main.tscn`).
- **Weryfikacja zmian:** Po zmianach uruchamiaj projekt przez serwer MCP `godot-ai` (`project_run(mode="main")`), sprawdzaj `logs_read(source="game")` i `logs_read(source="editor")` (0 błędów) oraz wykonuj zrzuty ekranu (`editor_screenshot(source="game")`) do wizualnej weryfikacji, po czym zatrzymuj grę (`project_manage(op="stop")`).

## 2. Ustalona tożsamość gry (Stan obecny — Loop Hero × Arkanoid)
- **Gatunek i pętla:** **Autobattler w stylu Loop Hero × Arkanoid** — **1 Okrążenie = 1 autonomiczny strzał platformy** kulką/salwą + kontratak wrogów + tick efektów kafelków na siatce `7×5`.
- **Auto-platforma:** W 100% autonomiczna (sama celuje, strzela, łapie spadające dropy, odbija kulki i unika pocisków wrogów). Brak utraty życia za dotknięcie dolnej ściany przez kulkę.
- **Rozbudowa planszy (karty):** Dolny pasek `CardHandBar` (max 6 kart, FIFO). Gracz wybiera kartę (auto-pauza planowania) i stawia ją na wolnym polu siatki `7×5` areny (`Łąka`, `Kamieniołom`, `Gniazdo`, `Kuźnia`, `Beczka`, `Skarbiec`, `Latarnia`). Po napełnieniu **Paska Bossa (100%)** pojawia się **Opancerzony Boss**.
- **Ekwipunek Loop Hero:** Panel po prawej bez tetrisowego plecaka `6×5` — **4 sloty bohatera** (`WYRZUTNIA`, `OBUDOWA`, `TARCZA`, `AMULET`) oraz **Torba Łupu `8` slotów FIFO** (LPM załóż, PPM zamień na `+1 HP`).
- **Styl graficzny (`v6_crayon`):** Kreskówkowa rysowanka kolorowana dziecięcą kredką (widoczne pojedyncze pociągnięcia kredki, część wychodzi poza kontur). Połączenie motywów: **platforma z W1**, **klocki i przeciwnicy z S1**, **tło i rama z W5**. Pipeline wycinania białego tła: `tools/crayon_pack.py`.
- **Renderowanie:** Czyste, jasne **Unlit 2D** (`Sprite2D`, bez map normalnych, bez `PointLight2D`, bez shaderów post-processingu).

## 3. Kierunki ODRZUCONE
- **NIE** wracaj do tetrisowego plecaka `6×5`, pokoi 1/3 z wyborem 3 drzwi, `PokemonBattleView` ani chodzącej Kury.
- **NIE** dodawaj utraty życia przy dotknięciu dolnej ściany przez kulkę.

## 4. Kluczowe kontrakty techniczne
- **Zapis gry (`SaveManager`):** `SAVE_VERSION = 13` (zapis w `user://arpgnoid_v2_save.json`).
