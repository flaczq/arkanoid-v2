# ARPGnoid v2 — Plan projektu i organizacji pracy

> Żywy dokument projektu **ARPGnoid v2** — **2D Auto-Battler Rycerza** z pokojami w stylu **Binding of Isaac**, nieregularnym plecakiem Tetrisowym `7×5` z 2-fazową linią aktywacji **Bazaar** oraz ręcznie rysowaną oprawą **Szkicownika (Postarzany Pergamin + Ciemniejsze Kredki)**.

---

## 1. Środowisko techniczne i zasady pracy

- **Silnik:** Godot `4.7.2-stable` (`C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe`, Forward Plus, D3D12)
- **Rozdzielczość bazowa:** `1280×720` (16:9, `canvas_items` / `expand`)
- **Repozytorium Git:** Zainicjalizowane w katalogu projektu (`d:\Programming\AI\Antigravity\Godot\arpgnoid-v2`)
- **Integracja AI i testy:** Zawsze testować przez `godot-ai` MCP (`project_run`, `logs_read`, `game_manage`, `project_manage`), nigdy przez uruchamianie `Godot.exe` w shellu.
- **Zasada równoległości (`C:\Users\flacz\.gemini\GEMINI.md`):** Prace wieloplikowe dzielić na 3–6 małych, zrównoważonych podagentów po 1–3 rozłączne pliki każdy, z zachowaniem ścisłej rozłączności plików.
- **Typografia UI:** Czysty bezszeryfowy `SystemFont` (`Segoe UI`, `Arial`, `sans-serif`) bez ciężkich konturów.
- **Zapis gry:** `SaveManager` v9 (`user://arpgnoid_v2_save.json`).

---

## 2. Wizja gry (GDD — Stan po Fazie 16)

### Styl wizualny — Szkicownik (Postarzany Pergamin + Ciemniejsze Kredki)
- **Paleta papieru i tuszu:**
  - Podłoga areny: `#D4C3A3`, marginesy ścian: `#A69270`
  - Panel prawy (`InventoryPanel`) i okna modalne: `#CFC0A2` / zagłębienia `#C0AF8E`
  - Karty, przyciski, tooltipy i odblokowane pola plecaka: `#DDD0B6`, zablokowane pola: `#B4A384`
  - Tusz grafitowy i tekst: `#1D1814` / `#1E1915`, wyciszona sepia: `#4A3F35`
- **Ciemniejsze kredki i kolory rzadkości:**
  - Stal `#5D738E` / `#36465C` (highlight `#B8C5D4`), szkarłat `#8E2228`, ochra `#A6751A`, pruski błękit `#25466E`, drewno orzechowe `#7D5632`, zieleń `#226636`, terakota `#C45318`.
  - Rzadkość: `Normal #3A332C`, `Magic #1D4F8E`, `Rare #9E680D`, `Unique #9E3416`.
- **Technika rysowania:** Deterministyczne podwójne linie ołówka (bez `randf()` w `_draw()`), ukośne kreskowanie kredkami, jednolite wielopolowe płytki przedmiotów (bez kreski dzielącej ikonę przez środek).

### Skala pokoju i postaci
- **Kameralny pokój Isaac (`arena.gd`):** `WALL_LEFT = 58`, `WALL_RIGHT = 802`, `WALL_TOP = 84`, `WALL_BOTTOM = 674`.
- **Powiększone encje:** Rycerz `body_radius = 46` (`BASE_ATTACK_RANGE = 68`), skrzynie `72×72`, wrogowie `38`, Boss `66`, pociski `11.5`, karty łupu na podłodze `58×58`, drzwi `110×42` (góra) / `42×110` (prawo).

### Główna pętla rozgrywki (Core Loop)
1. **Lewa strona (`860×720`) — Pokoje w stylu Binding of Isaac:**
   - **Stała komnata w walce:** zero przesuwania kamery podczas starcia (`Pokój 1/3` → `Pokój 2/3` → `BOSS` na końcu każdego poziomu).
   - **Klikalny łup i drzwi:** przedmioty na ziemi nie są podnoszone automatycznie przez Rycerza — gracz zbiera je kliknięciem myszy w trakcie walki lub po wyczyszczeniu pokoju (`ROOM_CLEARED`). Limit losowych dropów: max `2` na mapę.
   - **Przejście między pokojami:** po pokonaniu wszystkich celów otwierają się drzwi (`WALKA`, `SKARB`, a przed ostatnią komnatą `BOSS`); kliknięcie drzwi uruchamia płynne przejście `TRANSITION` do kolejnej komnaty.
   - **3 tryby Rycerza i tempo (`ControlsBar` w prawym dolnym rogu):** `⚔ Agresywny` (`+20%` ataku, brak odskoków), `⚖ Zbalansowany`, `🛡 Defensywny` (`-20%` ataku, `35%` blok, priorytet uników) + `1×` / `2×` / `⏸`. Pełnoekranowa pauza (`1280×720`) blokuje też ekwipunek.
2. **Prawa strona (`420×720`) — Nieregularny Plecak `7×5` z 2-fazową linią Bazaar:**
   - **Proste małe statystyki:** start `10 HP`, `1 Atak`, `3 Szybkość` (`14 px/s` na punkt).
   - **Zunifikowany plecak `7×5` (`35` pól, start `17/35` w wyciętym kształcie, `+2` pola po poziomie):** brak górnego Paper-Dolla — wszystkie 13 typów przedmiotów (`Miecz`, `Hełm`, `Zbroja`, `Tarcza`, `Buty`, `Marchewka`, `Sznurek`, `Osełka`, `Puklerz`, `Sztylet`, `Zioło`, `Krzesiwo`, `Pierścień`) trafiają bezpośrednio do plecaka.
   - **2-fazowy cykl:** `UKŁADANIE` (`4.2s`, swobodne przestawianie, obrót `R`/`PPM` i zamiana 1-za-1) → `AKTYWACJA` (`2.6s`, przelot linii z lewej do prawej, blokada plecaka i schowka oraz automatyczne cofnięcie trzymanego przedmiotu).
   - **Odkrywane kombosy i czytelne popupy:** konkretne opisy liczbowe na przedmiotach bez spoilerów kombosów; kombosy odkrywają się wizualnie przy układaniu (karta `★ ODKRYTE KOMBO` podczas trzymania + podświetlenie krawędzi i opis po najechaniu na pigułki pod plecakiem; brak żółtych linii).
   - **Schowek:** `7` slotów + ikona Kosza.
3. **Nagrody po pokonaniu Bossa (`IntermissionOverlay`):**
   - Wybór 1 z 3 kart: **2 Umiejętności** (`SkillPool`) + **Ulepszenie losowego przedmiotu** (`upgrade_random_placed_item`).

---

## 3. Kluczowe pliki i kierunki na przyszłość

- **Rdzeń danych:** `scripts/core/item_data.gd`, `scripts/core/hero_stats.gd`, `scripts/core/art_style.gd`
- **Systemy:** `scripts/systems/inventory_system.gd`, `scripts/systems/loot_generator.gd`, `scripts/systems/map_builder.gd`, `scripts/systems/skill_pool.gd`, `scripts/systems/save_manager.gd`, `scripts/systems/sfx_synth.gd`
- **Encje areny:** `scripts/entities/arena.gd`, `scripts/entities/hero.gd`, `scripts/entities/hero_shot.gd`, `scripts/entities/brick.gd`, `scripts/entities/enemy.gd`, `scripts/entities/enemy_projectile.gd`, `scripts/entities/loot_drop.gd`, `scripts/entities/arena_vfx.gd`
- **UI:** `scripts/ui/main_controller.gd`, `scripts/ui/inventory_panel.gd`, `scripts/ui/backpack_grid.gd`, `scripts/ui/item_slot.gd`, `scripts/ui/item_glyphs.gd`, `scripts/ui/item_tooltip.gd`, `scripts/ui/theme_factory.gd`, `scenes/main/Main.tscn`
- **Kierunki na przyszłość:** 3 grywalne postacie o różnych kształtach startowych plecaka (`character_id` w `InventorySystem`: Rycerz gotowy, Łucznik/Mag później), posprzątanie nieużywanego legacy `Ball` oraz commit aktualnych zmian w git.

---

## 4. Mapa drogowa (Etapy prac)

| Etap | Nazwa | Zakres i kryteria | Status |
| :--- | :--- | :--- | :--- |
| **Faza 0–7** | Pierwotna wersja ARPGnoid | Fundament 4-ścienny, system PoE, pakiety graficzne, audio `SfxSynth`, Zestawy Runiczne (zastąpione w Fazach 8–9). | Ukończono |
| **Faza 8** | Auto-Battler Plecakowy | Przebudowa prawej strony na siatkę Tetrisową `6×5` z rotacją (`R`/`PPM`), gwiazdkami synergii, Sklepem Runicznym i zapisem. | Ukończono |
| **Faza 9** | 2D Rycerz AI + Tactical Minimal Dark | Przejście z paletki Arkanoid na chodzącego 2D Rycerza AI strzelającego do klocków (`HeroShot`), minimalistyczne 3 statystyki (`+Zdrowie`, `+Atak`, `+Szybkość`), rzadkie moce (`Przewrót`, `Podwójny strzał`, `Tarcza`, `Rykoszet`), czyste piktogramy (`ItemGlyphs`), podświetlanie sąsiadów, 5-slotowy schowek, pusty start i zapis v4. | Ukończono |
| **Faza 10** | Rycerz Walki Wręcz, Korytarz i Draft Umiejętności | Prawdziwy wektorowy Rycerz (hełm z wizjerem, tarcza, miecz/pięści, łuk zamachu), wolny start (`48 px/s`) i walka wręcz na Poziomie 1 (tutorial: Miecz na ziemi → pierwszy klocek dropi Buty → łagodni wrogowie), pionowo przewijany korytarz w górę z rozproszonymi blokami, czyste ikony wektorowe bez rozmytych PNG, prawdziwe wielokomórkowe kształty Tetrisowe (`DragGhost` + mini-kształty w schowku i tooltipie), usunięcie zbędnych tekstów z HUD, draft 3 umiejętności (Hades/VS) między poziomami, `SaveManager` v5 oraz fundament pod przyszłe kształty siatki dla 3 postaci (Rycerz teraz, Łucznik/Mag w przyszłości). | Ukończono |
| **Faza 11** | Pełna Pauza, Ścisły Ekwipunek, Kombosy, Rozkazy Rycerza i Oprawa Lochu | Pełnoekranowa pauza (`1280×720`) blokująca też ekwipunek, zakaz nakładania przedmiotów oraz podmiana duplikatu tego samego typu wyłącznie przez upuszczenie na niego, natychmiastowe ortogonalne kombosy od 1. poziomu (`Szarża`, `Bastion`, `Moc Ostrza`, `Natarcie`, `Zwinność`, `Ochrona`, `Wzmocnienie`) z wyraźnymi złotymi połączeniami i etykietami, duże czytelne kafelki statystyk (`HP`, `ATAK`, `SZYBKOŚĆ`) i pigułki umiejętności bez przycisków `↻ [R]`/`SFX` na dole, hybrydowe sterowanie Rycerzem kliknięciem na arenie (ruch / cel priorytetowy + AI) oraz dopracowana grafika kamiennego korytarza, pochodni, peleryny Rycerza i brył 2.5D. | Ukończono |
| **Faza 12** | Większy Rycerz, Paper-Doll PoE, Siatka Bazaar i Kolorowe Ikony | Większy komiksowy Rycerz (`body_radius = 24`) w żywszym indygo-szkarłatnym lochu, rozdzielenie na 4 sloty uzbrojenia Paper-Doll w stylu PoE (`Hełm`, `Miecz`, `Zbroja`, `Buty`) z bonusami Serii (`Szkarłatna`, `Żelazna`, `Burzowa`, `Słoneczna`) oraz podświetlaniem slotu w momencie użycia, dolny plecak `6×3` na relikty (`Marchewka`, `Sznurek`, `Osełka`, `Puklerz`, `Sztylet`, `Zioło`, `Krzesiwo`, `Pierścień`) z wędrującą linią aktywacji Bazaar i blokadą przestawiania zużytych reliktów, odkrywane kombosy (ukryte przed tooltipem), kolorowe ikony komiksowe, większe przyciski pauzy/tempa w prawym dolnym rogu oraz `SaveManager` v6. | Ukończono |
| **Faza 13** | Mroczna Planszówka, 5 Slotów Uzbrojenia, 2-Fazowa Linia, 3 Tryby Rycerza i Kosz | Zmiana oprawy na styl **Mrocznej Planszówki** (miękkie krawędzie i cienie bez ciężkich czarnych konturów, jednolite płytki wielopolowe bez kreski przez środek), 5-slotowy Paper-Doll z **Drugą Ręką** (`Tarcza`/`Lewak`) zdobywany wyłącznie w drafcie nagród między poziomami (miks uzbrojenia i umiejętności), 2-fazowy cykl plecaka (`UKŁADANIE` `4.2s` z przywróconą zamianą przedmiotów → `AKTYWACJA` `2.6s`), 14 intuicyjnych kombosów reliktów i konkretne opisy liczbowe, 3 tryby Rycerza (`Agresywny` / `Zbalansowany` / `Defensywny`) koło pauzy i tempa, spokojniejsze tempo walki + limit max 3 reliktów na mapę, 7-slotowy schowek z ikoną **Kosza** oraz `SaveManager` v7. | Ukończono |
| **Faza 14** | Pokoje ze Statyczną Kamerą + Boss, Małe Statystyki, Plecak `7×4` i Bogate Popupy | Walka pokój po pokoju (`Pokój 1/3` → `Pokój 2/3` → `BOSS` na końcu każdego poziomu) ze statyczną kamerą w trakcie starcia i płynnym przejściem po wyczyszczeniu pokoju, większy figurkowy Rycerz (`body_radius = 34`), proste małe statystyki (`10 HP`, `1 Atak`, `3 Szybkość` gdzie `+3` podwaja prędkość), większy plecak `7×4` (`28` pól) i max `2` dropy na mapę, czyste podświetlanie kombosów bez plątaniny żółtych linii + karta podglądu kombosa przy przeciąganiu, większe popupy (`296 px`) oraz podpowiedzi po najechaniu na pigułki kombosów/serii/umiejętności i `SaveManager` v8. | Ukończono |
| **Faza 15** | Pokoje Isaac, Klikalny Łup i Drzwi, Nieregularny Plecak `7×5` i Styl Papier/Ołówek | Przebieg pokoi w stylu Binding of Isaac (jedna komnata na ekranie, klikalne przedmioty na podłodze zamiast automatycznego podnoszenia, otwierane drzwi `WALKA` / `SKARB` / `BOSS` po wyczyszczeniu pokoju), usunięcie górnego Paper-Dolla na rzecz większego nieregularnego plecaka `7×5` (`17/35` odblokowanych pól na start) mieszczącego zarówno uzbrojenie jak i relikty, blokada podnoszenia ze schowka i anulowanie trzymanego przedmiotu w trakcie fazy `AKTYWACJA`, krótkie konkretne opisy przedmiotów, draft nagród (`2 Umiejętności` + `Ulepsz przedmiot`), `SaveManager` v9 oraz prototyp stylu szkicownikowego (kremowy papier, ołówek i kredki). | Ukończono |
| **Faza 16** | Ciemniejsze Kredki na Całym Ekranie i Większa Skala Pokoju | Pełne przejście całego interfejsu (HUD, plecak, popupy, karty nagród, pauza, game over) oraz areny na paletę **postarzanego pergaminu i ciemniejszych kredek** (`#D4C3A3` / `#CFC0A2` / `#DDD0B6`, grafit `#1D1814`, szkarłat `#8E2228`, ochra `#A6751A`, stalowy `#5D738E`, pruski `#25466E`), plus wyraźne powiększenie elementów pokoju (Rycerz `body_radius = 46`, skrzynie `72×72`, wrogowie `38` / Boss `66`, dropy `58×58`, drzwi `110×42`) i zwężenie ścian pokoju (`58..802`, `84..674`) dla kameralnych, czytelnych starć. | Ukończono |
