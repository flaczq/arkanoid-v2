# ARPGnoid v2 — Zasady Projektu i Pamięć Kontekstu

Ten plik jest automatycznie ładowany na początku każdego nowego czatu w tym repozytorium. Szanuj poniższe ustalenia projektowe i **nie pytaj ponownie o rzeczy już rozstrzygnięte**.

Pełna dokumentacja techniczna, mapa plików i szczegóły mechanik znajdują się w: `docs/PROJECT_STATE.md`.

## 1. Język i styl pracy
- **Język komunikacji i UI:** Polski (wszystkie teksty w grze, opisy przedmiotów, umiejętności, komunikaty walki).
- **Tryb pracy:** Szybki, iteracyjny prototyp w **Godot 4.7.2** (`1280×720`, główna scena `res://scenes/main/Main.tscn`, grafika proceduralna `_draw()` w GDScript). Unikaj nadmiernego rozbudowywania architektury ponad bieżącą potrzebę testową.
- **Weryfikacja zmian:** Po zmianach uruchamiaj projekt przez serwer MCP `godot-ai` (`project_run(mode="main")`), sprawdzaj `logs_read(source="game")` i `logs_read(source="editor")` (0 błędów) oraz wykonuj zrzuty ekranu (`editor_screenshot(source="game")`) do wizualnej weryfikacji, po czym zatrzymuj grę (`project_manage(op="stop")`).

## 2. Ustalona tożsamość gry (Stan obecny)
- **Gatunek:** Jasny, kreskówkowy **auto-battler z plecakiem (turowa walka taktyczna)** i spokojną eksploracją polany.
- **Bohaterka:** **Bojowa Kura** (przerysowana, wielkooka, kreskówkowa).
- **Przeciwnicy:** Dzikie zwierzęta leśne — **Dziki Lis** (`FOX`), **Leśny Borsuk** (`BADGER`) i **Boss: Dziki Knur** (`BOAR_BOSS`), również w wielkookim stylu kreskówkowym.
- **Styl wizualny:** **Jasny, ciepły styl bajkowy / kreskówkowy** (*Bright Cozy Cartoon*) — słoneczna zielona łąka, pastelowe niebo, kremowo-drewniane panele (`#F7ECD4` / `#FDF7E9`), ciepłe czekoladowe kontury (`#2C1E16`) i nasycone akcenty.

## 3. Kierunki ODRZUCONE (Nie wracaj do nich bez wyraźnej prośby)
- **NIE** wracaj do ciemnego / mrocznego / „robotycznego” stylu ani do motywu rycerza / katedry.
- **NIE** wracaj do ręcznego sterowania w stylu *Bionic Commando* (WASD + hak + ręczne ataki).
- **NIE** rób szybkiej walki w czasie rzeczywistym bez czasu na zastanowienie i konfigurację plecaka.
- **NIE** kopiuj układu 1:1 z gier Pokémon (ukośne platformy + narożne boxy + okno dialogowe na dole). Obecny ekran walki (`PokemonBattleView`) to **boczna scena bajkowej potyczki** naprzeciw siebie na łące.

## 4. Ustalona pętla rozgrywki
1. **Eksploracja (`EXPLORE`):** Kura spokojnym tempem sama chodzi po słonecznej polanie (z dymkiem celu nad głową), zbiera leżące przedmioty (krótka pauza `0.50s` przy podniesieniu) i kieruje się do zwierząt. Kliknięcie na polanie pozwala opcjonalnie wskazać jej cel.
2. **Wejście w walkę (`BATTLE_INTRO` -> `BATTLE_PREP`):** Wejście w okrąg terytorium wroga otwiera boczną scenę potyczki.
3. **Przygotowanie przed turą (`BATTLE_PREP`):**
   - Przed **każdą** turą Kury walka czeka na gracza.
   - Plecak Kury po prawej jest **odblokowany** (`UKŁADANIE`) — gracz może spokojnie czytać opisy i przestawiać konfigurację przedmiotów.
   - Nad przeciwnikiem widnieje dymek z jego zaplanowanym ruchem na tę turę (np. `Szybkie Ugryzienie: 2 obr.`).
   - Gracz rozpoczyna turę klikając zielony przycisk **`▶ WALCZ! [Spacja]`** (lub wciskając `Spację`).
4. **Tura Kury (`BATTLE_PLAYER_TURN`):** Plecak blokuje się (`TURA WALKI 🔒`). Ustawione przedmioty aktywują się po kolei **od lewej do prawej** z podświetleniem kolumny i czytelnym dolnym banerem akcji, a na koniec Kura wykonuje podstawowe dziobnięcie.
5. **Tura Wroga (`BATTLE_ENEMY_TURN`):** Przeciwnik wykonuje zapowiedzianą wcześniej akcję (ew. blok + obrażenia z uwzględnieniem tarczy / uniku / postawy), po czym gra wraca do `BATTLE_PREP` kolejnej tury.
6. **Zwycięstwo (`BATTLE_VICTORY`) i Poziom (`INTERMISSION`):** Po pokonaniu wroga Kura leczy się i dostaje przedmiot do schowka. Po pokonaniu wszystkich 3 wrogów na polanie pojawia się wybór 1 z 3 nagród (umiejętność zwierzęca lub ulepszenie przedmiotu) i odblokowują się 2 nowe pola w plecaku Kury.

## 5. Kluczowe kontrakty techniczne
- **Plecak Kury (`InventorySystem`):** Siatka `7×6` (`42` pola fizyczne, w tym `28` pól w sylwetce kury: `20` startowych + `8` do odblokowania w `UNLOCK_ORDER`). Pola startowe po resecie zawierają `Kogucia Ostroga` `(3, 2)` i `Kamyk do Dzioba` `(4, 2)` (kombo `★ Ostra Ostroga`).
- **Zapis gry (`SaveManager`):** `SAVE_VERSION = 11` (zapis w `user://arpgnoid_v2_save.json`).
- **Nazwa klasy widoku walki:** Plik wciąż nazywa się `scripts/entities/pokemon_battle_view.gd` (`class_name PokemonBattleView`), mimo że wizualnie jest już autorską sceną bocznej potyczki.
