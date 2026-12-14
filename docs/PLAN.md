# ARPGnoid v2 — Plan projektu i organizacji pracy

> Żywy dokument projektu **ARPGnoid v2** — **2D Auto-Battler Rycerza** z minimalistyczną areną po lewej stronie i ekwipunkiem Tetrisowym w stylu **Backpack Hero** (w oprawie **Tactical Minimal Dark**) po prawej stronie.

---

## 1. Środowisko techniczne

- **Silnik:** Godot `4.7.2-stable` (`C:\Program Files\Godot\Godot_v4.7.2-stable_win64.exe`, Forward Plus, D3D12)
- **Rozdzielczość bazowa:** `1280×720` (16:9, `canvas_items` / `expand`)
- **Integracja AI:** `godot-ai` MCP (`project_run`, `logs_read`, `game_manage`, `project_manage`)
- **Typografia UI:** Czysty bezszeryfowy `SystemFont` (`Segoe UI`, `Arial`, `sans-serif`) bez ciężkich konturów
- **Zapis gry:** `SaveManager` v4 (`user://arpgnoid_v2_save.json`)

---

## 2. Wizja gry (GDD — Aktualny stan)

### Styl wizualny — Tactical Minimal Dark
- **Oszczędna paleta:** matowy antracyt tła (`#0E1016` / `#121620` / `#10131B`), obrysy łupkowe (`#2A3042`), czysta kość słoniowa/biel (`#E8ECF2`) dla Rycerza, strzałów i klocków oraz stonowana czerwień (`#D9535F`) wyłącznie dla wrogów i ich pocisków.
- **Kolor ma znaczenie:** arena jest niemal monochromatyczna, dzięki czemu jedyne wyraźne akcenty kolorystyczne to **rzadkość przedmiotów** (`Normal #C7D1DB`, `Magic #4DA3FF`, `Rare #F2C94C`, `Unique #F28C48`) oraz **złote synergie (`★`)**.
- **Widok główny vs Tooltip:**
  - W siatce, schowku i w dropach na arenie widać wyłącznie **wyraźny, gruby biały piktogram wektorowy** typu przedmiotu (`ItemGlyphs`: Miecz, Buty, Kirys/Zbroja, Amulet, Pierścień) + obrys rzadkości.
  - Po najechaniu myszą w **tooltipie** wyświetla się duża ilustracja przedmiotu (`76×76 px`) oraz zwięzłe statystyki.

### Główna pętla rozgrywki (Core Loop)
1. **Lewa strona (`860×720`) — Autonomiczny 2D Rycerz AI:**
   - Po całej 4-ściennej arenie chodzi automatycznie **Rycerz AI**, strzelający z dystansu jasnymi kulkami (`HeroShot`) w stronę najbliższych klocków.
   - **Warunek ukończenia mapy:** poziom kończy się po **rozbiciu wszystkich klocków** (nie trzeba zabijać wszystkich wież).
   - **Zagrożenie:** czerwoni przeciwnicy strzelają pociskami w Rycerza — Rycerz ma HP, może unikać pocisków (szybciej z Butami) lub wykonać **Przewrót** (z rzadkich Butów), a po utracie całego HP przegrywa.
   - **Łup:** rozbite klocki mogą upuścić przedmiot, który leży na arenie przez `11 s` — Rycerz sam podchodzi po łup, jeśli nie zagraża mu pocisk.
   - **Kontrolki tempa:** przyciski `1×` / `2×` / `⏸` nad areną.
2. **Prawa strona (`420×720`) — Ekwipunek Tetrisowy (styl Backpack Hero):**
   - **Pusty start:** gracz zaczyna z pustą siatką (`16/30` odblokowanych pól, układ `4×4` w siatce `6×5`), pustym schowkiem i `0◈`. Po każdej mapie odblokowują się `+2` pola siatki.
   - **Dominująca siatka `6×5` (`CELL_SIZE = 60 px`):** przedmioty `1×2` (Broń), `2×2` (Zbroja), `2×1` (Buty), `1×1` (Amulet, Pierścień) z obracaniem (`R` lub `PPM`).
   - **Podświetlanie sąsiadów na żywo:** podczas trzymania przedmiotu nad siatką wszystkie założone obok przedmioty, które wejdą z nim w synergię, podświetlają się na złoto i łączą linią.
   - **Podsumowanie statystyk pod siatką:** `ZDROWIE`, `ATAK`, `SZYBKOŚĆ` (wartość całkowita + bonus z przedmiotów) oraz aktywne moce/synergie.
   - **Mały Schowek na dole (`5` slotów w 1 rzędzie):** bez przycisków `ROZBIJ` / `PRZEKUJ` — wyłącznie ustawianie i obrót (`OBRÓĆ [R]` + `SFX`).
3. **Minimalistyczny system przedmiotów:**
   - **3 bazowe statystyki:** `+Zdrowie`, `+Atak`, `+Szybkość`.
   - **Zwykłe przedmioty:** dokładnie 1 statystyka (zero zbędnego tekstu).
   - **Magiczne przedmioty:** 1 statystyka + 1 krótka synergia sąsiedztwa (np. `Obok Broni: +3 Atak`, `Wzmacnia sąsiednie przedmioty (+20%)`).
   - **Rzadkie / Unikalne przedmioty:** 1–2 statystyki + 1 moc specjalna (`★ Przewrót` na Butach, `★ Podwójny strzał` na Broni, `★ Tarcza` na Zbroi, `★ Rykoszet` na Amulecie, `+30%` dla sąsiadów na Pierścieniu).
4. **Przerwa między mapami (Intermission):**
   - **Sklep Runiczny** (3 oferty za Odłamki `◈` + `PRZELOSUJ 4◈`) oraz **Wybór Mapy** (2 karty Ryzyko / Nagroda).

---

## 3. Kluczowe pliki (Mapa architektury)

- **Rdzeń danych:** `scripts/core/item_data.gd`, `scripts/core/hero_stats.gd`
- **Systemy:** `scripts/systems/inventory_system.gd`, `scripts/systems/loot_generator.gd`, `scripts/systems/map_builder.gd`, `scripts/systems/save_manager.gd`, `scripts/systems/sfx_synth.gd`
- **Encje areny:** `scripts/entities/arena.gd`, `scripts/entities/hero.gd`, `scripts/entities/hero_shot.gd`, `scripts/entities/brick.gd`, `scripts/entities/enemy.gd`, `scripts/entities/enemy_projectile.gd`, `scripts/entities/loot_drop.gd`
- **UI:** `scripts/ui/main_controller.gd`, `scripts/ui/inventory_panel.gd`, `scripts/ui/backpack_grid.gd`, `scripts/ui/item_slot.gd`, `scripts/ui/item_glyphs.gd`, `scripts/ui/item_tooltip.gd`, `scripts/ui/theme_factory.gd`, `scenes/main/Main.tscn`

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
