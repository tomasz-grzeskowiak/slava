# SLAVA — Game Design Document 0.1

**Gatunek:** Slavic Fantasy Real-Time Strategy with RPG Elements
**Kierunek artystyczny:** malowany, baśniowy świat Słowian z cienkim ciemnym konturem (od 0.14; w 0.10–0.13 rysunek tuszem)
**Silnik:** Godot 4.8, GDScript
**Platforma startowa:** PC (Windows) i strona WWW (od 0.15), mysz i klawiatura; dla jednej osoby albo do czterech w sieci lokalnej
**Wersja dokumentu:** 0.1, uzupełniona o stan prototypu 0.17.0 (26 grudnia 2026)

## Jak czytać ten dokument

Każda decyzja ma znacznik:

- **[USTALONE]** to decyzja Tomka z koncepcji projektu albo z atlasu grafik. Zmieniamy ją tylko wtedy, gdy Tomek się zgodzi.
- **[PROPOZYCJA]** to nowy pomysł z tego dokumentu. Wymaga oceny i może zostać odrzucony.
- **[ZROBIONE]** to element, który działa już w prototypie (0.1: etap 1; 0.2: walka, budowanie, napady, koniec misji; 0.3: ruch ludzi; 0.4: łąki kwietne, miód, awans; 0.5: czterej specjaliści, pułapki, sokół jako towarzysz; 0.6: drogi, przód i obracanie budynków, podwójne kliknięcie, znacznik celu; 0.7: malowane mapy, palisada, brama, wieża, rozkazy i awanse grupy, leczenie; 0.8: artefakty, flagi, cztery strony budynków; 0.9: chata wojów, pastuszek, wilk i owczarek, ruch zwierząt, nowe twarze, burzenie i przenoszenie; 0.10: rysunek tuszem, mapy cztery razy większe, minimapa, 50 gotowych postaci, stroje zawodów, czarni wrogowie; 0.11: dwa zawody w każdym domu, chram, umocniony obóz; 0.12: potyczki z komputerowymi wioskami, gra w sieci, mgła wojny, dźwięk, zapis gry; 0.13: pory dnia, żywa ziemia i wioska, śnieg na dachach, rzeźbiony interfejs, ekran tytułowy) i ma testy.

Liczby w ekonomii są wartościami startowymi do testów gry. Tam, gdzie liczba pochodzi z pomiaru w prototypie, jest to wyraźnie napisane.

---

## 1. Podsumowanie koncepcji

SLAVA to kameralna strategia czasu rzeczywistego 2D w rzucie izometrycznym, osadzona w baśniowym świecie dawnych Słowian. Gracz prowadzi małą osadę. Jej bogactwem jest **stado krów**, które pasie się na łąkach i daje **mleko**. Za mleko gracz rekrutuje niewielu ludzi. Każdy z nich ma imię, twarz, wyposażenie i jedną decyzję awansu, opłacaną **miodem**. Najrzadszy surowiec to **bursztyn**. Gracz zdobywa go w świecie i oddaje bogom w zamian za dary.

Gra jest bardzo silnie inspirowana polskimi strategiami Polanie i Polanie II i mówi o tym otwarcie. Ma jednak własny świat, fabułę, mechaniki i grafikę:

- **Mało jednostek, każda ważna.** Cztery miejsca w budynku i dwa poziomy rozwoju sprawiają, że armia liczy kilkanaście osób, nie setki. Strata doświadczonej wojowniczki z wilkiem u boku powinna boleć.
- **Ekonomia, która chodzi po mapie.** Mleko nie leży w kopalni. Krowy same chodzą na pastwiska i z powrotem. Wróg może je zaatakować, a pastwiska to teren, o który warto walczyć.
- **Mitologia w rozgrywce.** Bogowie, duchy i stworzenia nie są tylko dekoracją. Dają dary, stawiają warunki, bywają neutralne albo pomocne.
- **Baśń z przymrużeniem oka.** Poważne motywy (przetrwanie, konflikt plemion, zapomniani bogowie) przeplatają się ze słowiańskim poczuciem absurdu.

Najbliższy cel to grywalny MVP: jedna mapa, trzy budynki, kilka jednostek, wypas, rekrutacja, awans, walka i misja z wygraną i porażką.

---

## 2. Game Design Document 0.1

### 2.1 Filary projektu [USTALONE]

1. Prosta i ciekawa ekonomia, mleko jako główny surowiec.
2. Niewielkie, wartościowe armie.
3. Indywidualność jednostek: imię, wygląd, wyposażenie, towarzysz.
4. Specjalizacje: jeden awans, dwie drogi.
5. Wymienne wyposażenie widoczne na mapie.
6. Zwierzęta jako towarzysze.
7. Bogowie i mitologia słowiańska.
8. Żyjący świat przyrody.
9. Klimatyczna grafika: jeden malowany świat dla ludzi, zwierząt, budynków i map.
10. Przystępne zasady i duża głębia taktyczna.

### 2.2 Pętla rozgrywki

**Pętla minutowa (gospodarka):** krowy pasą się, wracają do obory i dają mleko. Gracz wydaje mleko na krowy (inwestycja) albo ludzi (siła), a łąki trzeba bronić i zmieniać, bo wypasione pole odrasta powoli.

**Pętla kilkuminutowa (rozwój):** gracz zdobywa miód i za niego awansuje wybranych ludzi na specjalistów. Bursztyn wymienia na dar boga.

**Pętla misji:** zwiad, obrona stada, odbicie lub zdobycie pastwisk, rozbicie wroga, wykonanie celu fabularnego.

### 2.3 Sterowanie [ZROBIONE w zakresie prototypu 0.12]

| Akcja | Sterowanie |
|---|---|
| Zaznacz jednostkę lub budynek | lewy przycisk myszy |
| Zaznacz grupę | przeciągnięcie lewym przyciskiem (tylko własne jednostki) |
| Zaznacz cały ród na ekranie | podwójne kliknięcie na osobie: drwal, cieśla i topornik razem; łucznik, strzelec i łowca razem (0.7) |
| Dodaj do zaznaczenia | Shift + lewy przycisk |
| Rozkaz ruchu; dla krów: nowe pastwisko | prawy przycisk myszy na ziemi |
| Atak | prawy przycisk myszy na wrogu lub wrogim budynku; albo przycisk „Atakuj” (F) i lewy przycisk na celu (0.6). Cel ma czerwony znacznik |
| Budowa lub naprawa (drwale) | prawy przycisk myszy na placu budowy lub uszkodzonym budynku |
| Postaw budynek | zaznacz drwali, przycisk „Zbuduj” w panelu, lewy przycisk na mapie (prawy lub Esc anuluje) |
| Obróć budynek | R podczas stawiania, kolejno na cztery strony; dla stojącego R albo przycisk „Obróć” (0.6, cztery strony od 0.8) |
| Przenieś budynek | zaznacz go, M albo „Przenieś”, lewy przycisk na nowym miejscu (0.9) |
| Zburz budynek | zaznacz go, dwa razy Delete albo „Zburz” (0.9) |
| Usuń drogę lub palisadę | zaznacz drwali, „Usuń drogę”, przeciągnij lewym przyciskiem (0.9) |
| Ustaw bramę | zaznacz ją i wybierz: automatyczna, zawsze otwarta, zawsze zamknięta (0.9) |
| Przywołaj zwierzę | zaznacz pastuszka albo bacę, prawy przycisk na krowie zbójów albo dzikim zwierzęciu (0.9) |
| Zbuduj drogę | zaznacz drwali, przycisk „Droga”, przeciągnij lewym przyciskiem; prawy na drodze usuwa kawałek (0.6) |
| Zbuduj palisadę | zaznacz drwali, przycisk „Palisada”, przeciągnij lewym przyciskiem; prawy na palisadzie rozbiera kawałek (0.7) |
| Wejdź na wieżę | zaznacz osobę, prawy przycisk na wieży; „Zejdź z wieży” w panelu (0.7) |
| Weź artefakt | samo, gdy leży blisko; dalszy: zaznacz osobę, prawy przycisk na artefakcie; „Odłóż” w panelu (0.8) |
| Ustaw flagę | zaznacz budynek, przycisk „Flaga” i lewy przycisk na mapie albo od razu prawy przycisk; „Zdejmij flagę” w panelu (0.8) |
| Natarcie (0.12) | F i lewy przycisk na ziemi albo Ctrl + prawy przycisk: ludzie walczą z każdym po drodze |
| Grupy (0.12) | Ctrl + 1…9 zapamiętuje, 1…9 przywołuje, dwa razy przenosi kamerę |
| Następny wolny drwal (0.12) | N |
| Miejsce ostatniego alarmu / dom (0.12) | spacja / H |
| Tempo gry (0.12) | + i −, od 1 do 4 (w sieci stałe) |
| Zapis i wczytanie (0.12) | F5 i F9; gra zapisuje się też sama co 3 minuty i przy wyjściu |
| Dźwięk (0.12) | K; głośność w menu gry |
| Menu gry z listą klawiszy (0.12) | F1, Esc albo „Menu” |
| Pauza | P |
| Kamera | WSAD, strzałki, krawędź ekranu, przeciąganie środkowym przyciskiem |
| Zoom | kółko myszy (w stronę kursora) |
| Odznacz | Esc (gdy nic nie jest zaznaczone, otwiera menu gry) |

[PROPOZYCJA] Później: zatrzymanie, utrzymanie pozycji, kolejka rozkazów z Shift.

### 2.4 Widok i mapa

- **[USTALONE]** 2D, widok z góry pod kątem, perspektywa ¾, kamera z zoomem, mapa z pól.
- **[ZROBIONE]** Mapa jest **izometryczna (romby 2:1, 128 × 64 px)**. Tak narysowano budynki i elementy terenu w atlasie (obora, kępa trawy, droga stoją na rombach), więc rzut izometryczny łączy je bez przerysowywania. Logika gry działa na zwykłej siatce kwadratów; rzut to tylko sposób rysowania.
- **[ZROBIONE]** Pierwsza mapa ma 44 × 44 pola: trawę, trzy łąki kwietne, las na obrzeżach, rzekę z dwoma mostami, kamienie, krzaki, pnie, święty dąb, studnię, kurhan i obóz zbójów za rzeką. Mapa jest plikiem JSON z jednym znakiem na pole, więc łatwo ją edytować.
- **[USTALONE + ZROBIONE w 0.7, większe w 0.10]** Dziesięć krain według obrazów Tomka, wybieranych w menu na początku gry: Mleczna Dolina, Bursztynowy Brzeg, Mokradła Welesa, Przełęcz Peruna, Dębowy Gród, Żmijowe Jezioro, Złote Łany, Wilcze Jary, Gaj Mokoszy, Wyspa Kupały. Od 0.10 mają 224 × 224 pola, czyli cztery razy więcej niż przedtem. Układ pastwisk i dróg został, a ziemię rysuje gra. Chodzić można wszędzie poza wodą, skałami i gęstym lasem (53–85% pól). Mała łąka z wersji 0.6 zostaje jako mapa do prób.
- **[ZROBIONE w 0.10]** Minimapa w rogu: ludzie, krowy, domy, zbóje i dzikie zwierzęta jako kropki, ramka kamery, kliknięcie przenosi widok, napadnięte miejsce miga.
- **[USTALONE + ZROBIONE w 0.7]** Na każdej mapie droga wchodzi z jednego brzegu i wychodzi drugim.
- **[USTALONE + ZROBIONE w 0.8]** Mapa mówi wprost, gdzie jest droga, a gdzie nie da się przejść: drogi są jasne z ciemnym brzegiem, a gęsty las i skały stoją zwartą ścianą. Nad miejscem, do którego zaznaczeni nie dojdą, zmienia się kursor.
- **[ZROBIONE w 0.12]** Mgła wojny w potyczkach i w sieci: nieodkryta ziemia to czysty pergamin z poszarpanym brzegiem, a miejsce, na które nikt nie patrzy, jest zakreskowane i nie pokazuje obcych. Misje zostają z odkrytą mapą.
- **[ZROBIONE w 0.12]** Każda z dziesięciu dużych map ma miejsca startowe dla czterech wiosek.

---

## 3. Mocne i słabe strony projektu

### Mocne strony

1. **Wyraźna tożsamość.** Słowiańska baśń i ekonomia mleka są rozpoznawalne od pierwszego zrzutu ekranu. Mało gier tak wygląda.
2. **Ekonomia z naturalnym napięciem.** Krowy są ruchomym, wrażliwym surowcem. Napad na stado to od razu cel taktyczny, bez sztucznych zasad.
3. **Mała skala sprzyja jakości.** Kilkanaście jednostek na stronę oznacza mniej grafiki naraz, prostsze AI, czytelną walkę i realną szansę na zrobienie gry przez jedną osobę.
4. **Gotowy, spójny kierunek graficzny.** 78 grafik świata, 152 warstwy postaci, 8 wzorów i 2 animacje to mocna baza. Prototyp pokazuje, że grafiki dobrze się łączą na mapie.
5. **Przywiązanie do jednostek.** Imię, twarz i jeden ważny wybór awansu dają emocje typowe dla RPG bez rozbudowanego RPG.

### Słabe strony i ryzyka

1. **Koszt animacji (największe ryzyko).** 13 ról × 2 płcie × 8 kierunków × ok. 10 animacji × wymienne wyposażenie to tysiące klatek. Bez potoku „szkielet → arkusze warstw” (punkt 11) projekt utknie na grafice.
2. **Grafiki mają jeden kąt.** Postacie z kreatora 0.4 patrzą w prawo-przód (¾). Inne kierunki, chód i walka wymagają nowych rysunków lub szkieletu.
3. **Zbyt wiele systemów naraz.** Trzy surowce, awans, ekwipunek, towarzysze, bogowie, artefakty, rytuały i stworzenia to materiał na kilka gier. Trzeba je wprowadzać po kolei, a każdy musi najpierw działać w małej wersji.
4. **Mikrozarządzanie.** Ekwipunek, towarzysze i zdolności w grze RTS mogą zamienić bitwę w klikanie po panelach. Zmiany wyposażenia powinny być rzadkie i odbywać się w osadzie (punkt 7).
5. **Nakładające się role.** Sokolnik i sokół-towarzysz robiliby to samo, dlatego sokolnika już nie ma (0.5). Topornik, tarczownik i włócznik to trzy jednostki walczące wręcz. Bez jasnych przeciwieństw będą się mylić (punkt 5).
6. **Mitologia i rzetelność.** Część „słowiańskich bogów” znanych z popkultury to późne rekonstrukcje. Trzeba to uczciwie oddzielić (punkt 8).
7. **Teren.** W atlasie nie ma bezszwowych kafelków podłoża ani przejść brzeg–woda. Prototyp do 0.9 używał tymczasowych kafelków, a od 0.10 podłoże rysuje shader.

---

## 4. Proponowane uproszczenia

| Obszar | Pomysł z koncepcji | Propozycja | Powód |
|---|---|---|---|
| Pasterz | jednostka bez specjalizacji | **[PROPOZYCJA]** Po MVP: najwyżej 1 pasterz na oborę. Działa jak aura: krowy w zasięgu pasą się szybciej i uciekają przed wrogiem w jego stronę. Nie wymaga sterowania. | Daje sens jednostce bez nowego mikrozarządzania. |
| Miód | pasieki, dzikie ule, barcie | **[USTALONE + ZROBIONE w 0.4]** Pasieka stoi tylko na łące kwietnej i produkuje miód sama, a tempo zależy od liczby kwitnących pól wokół. **[PROPOZYCJA]** Barcie na mapie dają jednorazowy zapas po dojściu jednostki (czasem pilnowane przez niedźwiedzia). | Bez nowych robotników. Tworzy konflikt krowy kontra pszczoły o te same łąki. |
| Bursztyn | eksploracja, kult, zadania, skrzynie | **[PROPOZYCJA]** Bez budynku produkcji. Tylko z mapy: skrzynie, kurhany (ryzyko gniewu duchów), brzegi rzek, zadania. | Rzadkość wynika z mapy, a nie z liczników. |
| Ekwipunek | 3 sloty | **[PROPOZYCJA]** Zmiana tylko w osadzie (przy budynku jednostki albo w kuźni). W polu jednostka używa tego, co ma. | Mniej mikrozarządzania w bitwie. |
| Budynki | 5 rekrutacyjnych + wiele dodatkowych | **[PROPOZYCJA]** MVP: obora, chata drwali, chata łowców. Pasieka, palisada, chata wojów i chram już są. Kuźnia, targ i świątynie bogów dopiero po teście ekwipunku. | Każdy budynek musi bronić swojego miejsca w grze. |
| Bogowie | 8 bogów | **[PROPOZYCJA]** Na start 3 bogowie (Perun, Weles, Mokosz). W misji gracz wybiera jednego patrona w chramie. **[USTALONE]** Na razie bez bogów w grze, może później. | Mniej grafiki i balansu; decyzja ma wagę. |
| Kierunki | 8 kierunków | **[USTALONE]** etapowo 1 → 4 → 8. **[PROPOZYCJA]** 8 kierunków = 5 narysowanych + 3 odbite lustrzanie. | Oszczędza ok. 40% klatek. |
| Formacje | formacje | **[PROPOZYCJA]** Na MVP jedno rozstawienie grupy (każdy dostaje własne pole przy celu, już działa). Szyk liniowy i klin po etapie walki. | Formacje mają sens dopiero z walką. |

---

## 5. Jednostki i specjalizacje: propozycja ostateczna

**[USTALONE]** Dwa poziomy. Poziom 1 to jednostka podstawowa, poziom 2 to jedna z dwóch specjalizacji. Rekrutacja kosztuje mleko, awans kosztuje miód. Trzeciego poziomu nie ma. Awans zachowuje imię, twarz i cechy jednostki, a zmienia wyposażenie, strój i umiejętności.

| Budynek | Poziom 1 | Specjalizacja A | Specjalizacja B | Status |
|---|---|---|---|---|
| Obora | Krowa (zwierzę gospodarcze) | — | — | **[USTALONE]** |
| Leśna chata | Drwal | **Topornik**: topór w każdej ręce, lepszy w walce | **Cieśla**: lepszy w budowie i naprawie | **[USTALONE + ZROBIONE w 0.5]** |
| Zagroda | Łucznik | **Strzelec**: duży zasięg, mocniejszy na dystans | **Łowca**: pułapki, a jego zwierzę jest silniejsze niż u innych | **[USTALONE + ZROBIONE w 0.5]** |
| Zagroda | Pastuszek: krowy obok pasą się szybciej, przywołuje zwierzęta, nie walczy | **Baca**: większy krąg, więcej mleka, przywołuje z daleka | **Bartnik**: krowy i pszczoły | **[USTALONE + ZROBIONE]**: pastuszek w 0.9, awanse w 0.11 |
| Leśna chata | Zielarka: leczy, bardzo mały atak | **Uzdrowicielka**: leczy kilka osób naraz | **Wiedźma**: klątwy | **[USTALONE + ZROBIONE w 0.11]** |
| Chram | Żerca: pioruny w krąg, świetne na budynki | **Wołchw**: bardziej jeden cel | **Płanetnik**: bardziej obszar | **[USTALONE + ZROBIONE w 0.11]** |
| Chram | Gęślarz: pieśń wzmacnia naszych | **Bajarz**: pieśń także chroni | **Skomoroch**: jeszcze szybsze ciosy i bieg | **[USTALONE + ZROBIONE w 0.11]** |
| Chata wojów | Woj | **Miecznik**: wielki miecz, większy atak | **Tarczownik**: miecz i tarcza, większa obrona | **[USTALONE + ZROBIONE w 0.9]** |
| Chata wojów | Włócznik | **Oszczepnik**: atakuje z dystansu | **Strażnik**: włócznia i tarcza | **[USTALONE + ZROBIONE w 0.9]** |

**[PROPOZYCJA] Rozwiązanie nakładających się ról:**

- **Awans nigdy nie osłabia [USTALONE + ZROBIONE]:** specjalista w niczym nie jest gorszy od zawodu, z którego wyszedł. Pilnuje tego test.
- **Zwierzę to towarzysz, a nie zawód [USTALONE + ZROBIONE]:** sokoła może nosić każdy. Sokolnika nie ma.
- **Łowca nie dostaje osobnego zwierzęcia [USTALONE + ZROBIONE].** Zamiast tego wzmacnia towarzysza, którego nosi (sokół łowcy uderza dwa razy mocniej niż sokół drwala).
- **Przeciwieństwa w walce [PROPOZYCJA]** (prosty trójkąt plus jedna strzałka), żeby trzy jednostki walczące wręcz się nie myliły:
  - włócznik pokonuje duże stworzenia i szarżujących,
  - topornik pokonuje opancerzonych (tarczownik, kolczuga),
  - tarczownik pokonuje łuczników (blokuje strzały),
  - łucznik pokonuje lekkich, nieopancerzonych.

**Statystyki startowe [ZROBIONE jako dane]** znajdują się w `data/units/*.tres`. Zdrowie, prędkość, zasięg widzenia, koszt i czas rekrutacji można zmieniać bez dotykania kodu. Na przykład drwal ma 45 HP, kosztuje 35 mleka i rekrutuje się 6 s; łucznik ma 35 HP, kosztuje 45 mleka i rekrutuje się 7 s. Awans działa od 0.4.

**Awans [ZROBIONE w 0.4]:** gracz zaznacza jedną osobę i w panelu wybiera jeden z dwóch zawodów. Zmiana jest natychmiastowa, w dowolnym miejscu mapy. Osoba zachowuje imię, twarz, miejsce w budynku, liczbę pokonanych i odniesione rany.

| Specjalista | Koszt | Co daje dziś | Jeszcze nie ma |
|---|---|---|---|
| Topornik | 10 miodu | 70 HP zamiast 45; topór w każdej ręce, 8 obrażeń co 0,8 s; co trzeci cios zadaje oboma i trafia dwóch wrogów (albo jednego dwa razy) | przewaga nad pancerzem (nie ma jeszcze pancerza) |
| Cieśla | 8 miodu | buduje i naprawia dwa razy szybciej niż drwal | umocnienia |
| Strzelec | 10 miodu | strzela z 8 pól zamiast 5 i widzi z 10; z bliska 6 obrażeń jak łucznik, od 3 pól 10 | — |
| Łowca | 10 miodu | 7 obrażeń co 1,5 s z 5 pól; do 3 pułapek (18 obrażeń, trzyma wroga 4 s); jego zwierzę uderza dwa razy mocniej | tropienie |
| Miecznik | 12 miodu | 75 HP zamiast 60; 15 obrażeń co 1,1 s zamiast 9; szeroki cios trafia jeszcze dwóch wrogów | — |
| Tarczownik | 12 miodu | 90 HP; dostaje o 40% mniej obrażeń; uderzenie tarczą ogłusza na 1,5 s | osłona sojuszników |
| Oszczepnik | 12 miodu | 55 HP zamiast 50; rzuca z 4,5 pola za 9, z bliska kłuje za 8 | — |
| Strażnik | 12 miodu | 80 HP; 9 obrażeń z 1,3 pola; dostaje o 30% mniej obrażeń | szyk |

**Walka [ZROBIONE w 0.2, liczby startowe]:**

| Jednostka | HP | Obrażenia | Co ile s | Zasięg | Praca przy budowie |
|---|---|---|---|---|---|
| Drwal | 45 | 7 | 1,1 | wręcz | 1 / s |
| Łucznik | 35 | 6 | 1,6 | 5 pól, strzała | — |
| Woj | 60 | 9 | 1,1 | wręcz | — |
| Włócznik | 50 | 8 | 1,2 | 1,3 pola | — |
| Pastuszek | 35 | — | — | — | — |
| Zbój | 40 | 6 | 1,2 | wręcz | — |
| Zbój z łukiem | 30 | 5 | 1,8 | 4,5 pola, strzała | — |
| Krowa | 30 | — | — | — | — |

Jednostka bez rozkazu sama atakuje wroga w zasięgu wzroku, ale nie goni go dalej niż kilka pól od miejsca, gdzie stała. Rozkaz ruchu ma pierwszeństwo: jednostka idzie i nie odpowiada na zaczepki. Zraniona krowa ucieka do obory. Strzała leci do celu i trafia, chyba że cel zginie wcześniej (uproszczenie, bez chybień). Śmierć zwalnia miejsce w budynku, a imię poległego trafia na listę na koniec misji.

### 5.1 Układ osady [USTALONE + ZROBIONE w 0.11]

W każdym budynku poza oborą mieszkają dwa zawody, a każdy zawód ma dwa awanse. Miejsca w budynku są cztery. Obok nowych nazw są te z wersji 0.10.

| Budynek | Zawód | Awans 1 | Awans 2 |
|---|---|---|---|
| Obora | tylko krowy | — | — |
| **Leśna chata** (do 0.10 Chata drwali) | drwal | topornik | cieśla |
| Leśna chata | **zielarka** | **uzdrowicielka** | **wiedźma** |
| **Zagroda** (do 0.10 Chata łowców) | łucznik | strzelec | łowca |
| Zagroda | pastuszek (do 0.10 w oborze) | **baca** | **bartnik** |
| Chata wojów | woj | miecznik | tarczownik |
| Chata wojów | włócznik | oszczepnik | strażnik |
| **Chram** (100 mleka, przodem do drogi) | **żerca** | **wołchw** | **płanetnik** |
| Chram | **gęślarz** | **bajarz** | **skomoroch** |

**Nowe zawody w liczbach (0.11):**

| Zawód | Koszt | Co daje |
|---|---|---|
| Zielarka | 40 mleka | sama idzie do rannego i oddaje mu 6 zdrowia co 4 s; bije za 2 |
| Uzdrowicielka | 10 miodu | leczy do czterech osób naraz, z 3,5 pola |
| Wiedźma | 12 miodu | leczy jak zielarka; klątwa co 6 s: wrogowie stojący razem biją o 40% słabiej i chodzą o 40% wolniej przez 6 s |
| Baca | 10 miodu | krąg 8 pól zamiast 5, krowy dają półtora raza więcej mleka, przywołuje z 6 pól i dwa razy szybciej |
| Bartnik | 8 miodu | opiekuje się krowami jak pastuszek, a pasieka w jego kręgu daje dwa razy więcej miodu; zwierzęta przywołuje jak pastuszek |
| Żerca | 60 mleka | piorun co 5 s z 5 pól: 12 obrażeń każdemu w kręgu 1,4 pola, budynkom 70; swoich nie rani |
| Wołchw | 14 miodu | środek pioruna bije za 40, a w budynek za 110 |
| Płanetnik | 14 miodu | krąg 2,2 pola i dwa następne pioruny w to samo miejsce |
| Gęślarz | 50 mleka | w kręgu 4,5 pola wszyscy nasi biją o 25% szybciej; kilku gęślarzy się nie sumuje |
| Bajarz | 12 miodu | krąg 5 pól, a słuchacze dostają też o 25% mniej obrażeń |
| Skomoroch | 12 miodu | słuchacze biją o 45% szybciej i biegają o 25% szybciej |

**[ZROBIONE]** Zielarki i grajkowie w atakującej grupie idą za najbliższym walczącym, a nie na wroga.

**[USTALONE]** Cała wroga wioska: później. Łączenie awansów chramu z bogami: na razie nie, może później.

### 5.2 Umocniony obóz zbójów [USTALONE + ZROBIONE w 0.11]

- Na każdej mapie obóz otacza palisada. Tam, gdzie wchodzi droga, stoi brama. Obok niej są dwie wieże z łucznikami, a w środku trzech strażników.
- Brama otwiera się tylko przed zbójami, więc napady wychodzą jak dawniej.
- Rozkaz „atakuj obóz” wystarczy: ludzie sami wybierają najkrótszą drogę i wyłamują przejście. Bez rozkazu nikt palisady nie rusza.
- Kto wyłamuje mur albo wieżę, kończy to, zanim odpowie łucznikowi z wieży.
- Grupa wysłana daleko dochodzi razem: szybsi zwalniają, dopóki reszta nie dojdzie.
- Wygrana bez zmian: spalony obóz.

---

### 5.3 Potyczka: inne wioski na mapie [ZROBIONE w 0.12]

Tomek chciał najpierw wrogiej wioski, a potem kilku komputerowych graczy, którzy rozbudowują się tak jak on, z krowami i pasiekami. Tak działa potyczka:

- Na każdej z dziesięciu dużych map stają do czterech wiosek: gracz i jeden, dwóch albo trzech rywali. Każda zaczyna tak samo, z oborą, leśną chatą i kilkoma krowami.
- Rywal ma poziom: **łatwy**, **zwykły** albo **trudny**. Może grać sam, być sojusznikiem gracza albo trzymać z innym rywalem. Do tego można włączyć albo wyłączyć zbójów i mgłę wojny.
- Komputerowa wioska robi to samo co gracz: kupuje krowy, układa drogi, stawia domy, zbiera miód, awansuje ludzi, zbiera artefakty, przywołuje dzikie krowy (od poziomu zwykłego), kupuje łucznikom wilki, wprowadza łuczników na wieże, broni się i atakuje. Płaci te same ceny i nie dostaje nic za darmo. Zna za to całą mapę, także we mgle.
- Wioska upada, gdy straci ostatni dom. Wygrywa ta drużyna, która zostanie.
- Wioski mają swoje barwy: gracz ma zwykłe stroje, a rywale niebieskie, zielone i fioletowe. W grze sieciowej każdy widzi siebie w zwykłych strojach.

**[ZROBIONE w 0.12]** Gra w sieci: do czterech osób, każda ze swoją wioską, na przykład dwie osoby w jednej drużynie przeciw dwóm trudnym komputerom.

---

## 6. Ekonomia: mleko, miód, bursztyn

### 6.1 Mleko [USTALONE + ZROBIONE]

Cykl krowy działa w prototypie i ma testy:

1. Krowa szuka najlepszego wolnego pola z trawą w promieniu 9 pól od swojego „punktu wypasu”. Na początku jest to miejsce startu, a gracz zmienia go prawym przyciskiem.
2. Rezerwuje pole, żeby dwie krowy nie jadły tej samej kępy.
3. Pasie się (8 jednostek trawy na sekundę). Każda jednostka trawy daje 0,1 mleka.
4. Z pełnym wymieniem (10 mleka) idzie do drzwi obory i oddaje mleko (1,5 s).
5. Wraca szukać trawy.

Trawa ma 100 jednostek na pole. Odrasta 0,8/s na zwykłej trawie i 1,6/s na łące kwietnej. Wypasione pola mają na mapie widocznie bledszy, brązowy kolor.

**Pomiar w prototypie:** 3 krowy przy oborze dały ok. 120 mleka w 90 s gry (z 40 do 160), czyli ok. 1,3 mleka/s. Gdy łąki przy oborze się wyczerpią, krowy chodzą dalej i tempo spada. To zamierzony mechanizm: dalekie pastwiska dają mleko, ale wymagają obrony. Pełny balans wymaga testów z napadami.

**Pastuszek [USTALONE + ZROBIONE w 0.9]:** kosztuje 35 mleka i zajmuje jedno z czterech miejsc w budynku (od 0.11 w zagrodzie, wcześniej w oborze). Krowy do 5 pól od niego pasą się dwa razy szybciej. Z owczarkiem opieka sięga 8 pól, a krowy chodzą o 30% szybciej. Kilku pastuszków się nie sumuje. Pastuszek nie walczy, a ranny ucieka.

**Obce zwierzęta [USTALONE + ZROBIONE w 0.9]:** na każdej mapie są dwie krowy zbójów przy obozie, trzy dzikie krowy i wilk (w Wilczych Jarach dwa). Pastuszek je przywołuje. Krowa potrzebuje wolnego miejsca w oborze, a wilk zostaje przy pastuszku albo czeka na kogoś.

**[PROPOZYCJA] Kolejne zasady:**

- Krowa kosztuje 25 mleka. Przy tym tempie zwraca się po ok. minucie, więc wybór „krowa czy wojownik” jest realny.
- Obora mieści 4 krowy. Więcej krów wymaga drugiej obory, a ta stoi bliżej innych łąk, więc rozbudowa jest też decyzją o terenie.
- **[ZROBIONE w 0.2]** Krowa zaatakowana ucieka do obory (mleka z wymienia jeszcze nie traci).
- Zbóje mogą ukraść krowę: zaprowadzić ją do swojego obozu w czasie napadu. Odbijanie krów już działa (0.9), kradzieży jeszcze nie ma.

### 6.2 Miód [USTALONE: zastosowanie i miejsce pasieki / ZROBIONE w 0.4]

- **Zastosowanie [USTALONE]:** awans jednostki, lepsze wyposażenie, wybrane ulepszenia.
- **Łąka kwietna [USTALONE + ZROBIONE]:** osobny teren, na mapie widać na nim kwiaty. **Pasiekę można postawić tylko tam**: każde z czterech pól pod nią musi być łąką. Przy stawianiu gra podświetla dozwolone miejsca i pokazuje, ile miodu da wybrane.
- **Pasieka [ZROBIONE]:** kosztuje 50 mleka i nie potrzebuje robotników. Każde kwitnące pole w promieniu 4 pól daje 0,3 miodu na minutę, więc pasieka na środku łąki daje ok. 5–9 miodu na minutę. Wypasione pole nie kwitnie, dopóki trawa nie odrośnie, więc krowy i pszczoły konkurują o te same łąki.
- **Dwie pasieki [ZROBIONE]:** kwitnące pole karmi tylko najbliższą, więc druga na tej samej małej łące nic nie dodaje.
- **Barcie [PROPOZYCJA]:** stare drzewa na mapie, jednorazowo 10–20 miodu po dojściu jednostki. Niektóre pilnuje niedźwiedź albo rój (krótki efekt osłabienia).
- **Koszty awansu [ZROBIONE]:** topornik 10 miodu, cieśla 8, strzelec 10, łowca 10, miecznik, tarczownik, oszczepnik i strażnik po 12.

### 6.3 Bursztyn [PROPOZYCJA]

- **Źródła:** skrzynie, kurhany, brzegi rzek po burzy, nagrody za zadania. Bez budynku produkcji.
- **Zastosowanie:** dary dla bogów (błogosławieństwa i rytuały), artefakty.
- **Ryzyko i wybór:** otwarcie kurhanu daje bursztyn, ale może obudzić upiora albo zdenerwować ducha przodka.

### 6.4 Drogi i ustawienie budynków [USTALONE + ZROBIONE w 0.6, cztery strony w 0.8, przenoszenie w 0.9]

- **Droga:** układają ją drwale na polach, które gracz narysuje myszą. Nie kosztuje mleka, ale zabiera czas, trawę i kwiaty. Nie prowadzi przez wodę, las, skały ani budynki.
- **Zasada:** chata dotyka drogi przodem. Obora i pasieka mogą stać bez drogi.
- **Obracanie [USTALONE + ZROBIONE w 0.8]:** przód budynku patrzy w jedną z czterech stron, więc droga może dojść z każdej. Strzałka pokazuje wejście, także gdy jest za budynkiem. Palisada i brama mają dwa kierunki.
- **Flaga [USTALONE + ZROBIONE w 0.8]:** każdy budynek, w którym powstają jednostki, ma flagę zbiórki. Nowi ludzie idą do niej, a nowa krowa tam się pasie.
- **Przenoszenie [USTALONE + ZROBIONE w 0.9]:** każdy budynek można przenieść za darmo na inne dozwolone miejsce. Staje w połowie gotowy i drwale muszą go dokończyć. Mieszkańcy, zwierzęta i kolejka zostają. Studnia, maselnica i poidło przenoszą się od razu.
- **Burzenie [USTALONE + ZROBIONE w 0.9]:** oddaje połowę mleka, mniej za uszkodzony budynek, a za plac budowy całość. Ludzie żyją dalej. Drogi i palisady usuwa się po narysowanej linii. Zostaje tylko ostatni kawałek przed chatą.
- **Szybszy chód [USTALONE + ZROBIONE w 0.6.1]:** ludzie chodzą po drodze o 40% szybciej i sami ją wybierają, gdy oszczędza czas. Zbóje też z niej korzystają, więc droga do mostu pomaga obu stronom. Zwierzęta chodzą jak dotąd.

### 6.5 Obrona osady [USTALONE + ZROBIONE w 0.7]

- **Palisada:** 3 mleka za pole. Gracz rysuje linię, a drwale stawiają ją kawałek po kawałku. Zatrzymuje wszystkich. Zbóje obchodzą krótki mur, a zamknięty krąg rozbijają.
- **Brama:** 20 mleka. Przepuszcza ludzi i krowy gracza, zbójów nie. Powstaje sama tam, gdzie palisada przecina drogę, albo gracz stawia ją osobno. Ma trzy ustawienia (0.9): automatyczna, zawsze otwarta (także dla zbójów), zawsze zamknięta (także dla swoich).
- **Wieża strażnicza:** 50 mleka, jedno miejsce. Osoba na górze widzi o 3 pola dalej i strzela o 2 pola dalej, a zbóje biją w wieżę, nie w nią. Drabina musi dotykać drogi, bo taka jest zasada dla budynków; można to wyłączyć jednym polem w danych.
- **Leczenie:** kto przez 8 sekund nie walczy, odzyskuje 1% zdrowia na sekundę. Dotyczy wszystkich, także zbójów.
- **Praca w grupie:** drwale budują razem jeden budynek, a po skończeniu idą do następnego placu obok. Zaznaczona grupa dostaje wspólny rozkaz budowy, pułapek i awansu; awansuje tylu, na ilu starczy miodu.
- **Naprawa bez rozkazu [USTALONE + ZROBIONE w 0.8]:** wolny drwal, cieśla albo topornik naprawia uszkodzony budynek do 12 pól od siebie i wraca na swoje miejsce. Rozkaz gracza i wróg w pobliżu są ważniejsze.

### 6.6 Czego nie ma [USTALONE]

Drewna, kamienia, złota, żelaza i łańcuchów produkcji. Drwal nie produkuje drewna: buduje, naprawia, usuwa przeszkody i walczy.

---

## 7. Ekwipunek i towarzysze

### 7.1 Ekwipunek [USTALONE: 3 sloty / ZROBIONE: artefakty w slocie broni / PROPOZYCJA: reszta]

**Jak działa dziś [USTALONE + ZROBIONE w 0.8]:** artefakty leżą na mapach. Wolna osoba sama podnosi artefakt do 8 pól od siebie, jeśli pasuje do jej zawodu i jest silniejszy niż ten, który ma. Stary zostaje na ziemi. Nikt nie idzie po artefakt przy wrogu, a rozkaz gracza jest zawsze ważniejszy. Czego gracz każe odłożyć, tego ta osoba sama nie weźmie z powrotem.

| Artefakt | Dla kogo | Moc | Co robi |
|---|---|---|---|
| Kruczy Łuk | łucznik, strzelec, łowca | 1 | co trzecia strzała spowalnia wroga o 40% na 3 s |
| Łuk Cichej Łani | łucznik, strzelec, łowca | 2 | po 2 s bez ruchu strzela o 20% dalej i o 30% mocniej |
| Dębowy Rozłupiec | drwal, topornik, cieśla | 1 | co trzeci cios trafia też dwóch wrogów obok za połowę siły |
| Topór Peruna | jak wyżej | 3 | co 8 s piorun w dwóch najbliższych wrogów |
| Młot Mistrza | jak wyżej | 1 | naprawia o 30% szybciej |
| Młot Swaroga | jak wyżej | 3 | naprawia o 30% szybciej i co 45 s osłania budynek na 15 s |
| Siekiera Borowa | jak wyżej | 1 | układa drogi o 40% szybciej |

Pozostałe 29 artefaktów z paczki czeka na zawody, zwierzęta i mgłę wojny, których jeszcze nie ma. Poniższa propozycja opisuje pełny ekwipunek.

| Slot | Zawartość | Przykłady |
|---|---|---|
| 1. Broń lub narzędzie | jeden przedmiot | siekiera, topór bojowy, miecz, włócznia, łuk, kostur, młotek, sierp |
| 2. Strój lub pancerz | jeden przedmiot | lniana koszula, skóra, kolczuga, pancerz płytkowy, szaty żercy, futra |
| 3. Wyposażenie specjalne | **albo** amulet / artefakt, **albo** zwierzę | talizman, relikwia, dar boga, wilk, pies |

**[PROPOZYCJA] Zasady:**

1. Każda klasa ma domyślny zestaw. Awans wymienia go na zestaw specjalisty.
2. Lepsze przedmioty kupuje się za miód albo znajduje na mapie.
3. Zmiana wyposażenia tylko w osadzie: jednostka podchodzi do swojego budynku. Panel pokazuje 3 sloty i listę pasujących przedmiotów.
4. Klasa ogranicza dozwolone przedmioty (np. łuk tylko łucznicy). Płeć niczego nie ogranicza.
5. Każdy przedmiot to plik danych `ItemDef` (slot, zmiany statystyk, dozwolone klasy, zdolność, warstwa wyglądu). Widoczny przedmiot zmienia warstwę grafiki postaci.
6. Slot 3 to **najważniejszy wybór**: artefakt boga albo zwierzę, nigdy oba. To pomysł z atlasu (strona 9) i warto go zachować.

### 7.2 Towarzysze [USTALONE: zasada / ZROBIONE: sokół, wilk, owczarek / PROPOZYCJA: reszta]

**Jak działa dziś [USTALONE + ZROBIONE w 0.5]:** zwierzę kupuje się za mleko w zagrodzie i działa jak przedmiot. Czeka przy chacie, a gracz zaznacza osobę i klika zwierzę prawym przyciskiem. Od tej chwili jest jej częścią: idzie wszędzie z nią, a przyciskiem w panelu można je zostawić dla kogoś innego. Wolny łucznik, strzelec albo łowca bierze czekające zwierzę sam, najpierw łowca (0.8); drwal tylko na rozkaz. Woj i włócznik sami biorą wilka, a pastuszek psa (0.9). Jedna osoba ma jedno zwierzę, a chata trzyma cztery. Zwierzę nie ma osobnego zdrowia. Gdy opiekun padnie, zostaje na miejscu i czeka na kogoś.

| Zwierzę | Koszt | Co daje | Stan |
|---|---|---|---|
| Sokół | 40 mleka | siedzi na ramieniu; opiekun widzi 3 pola dalej; co 5 s sam uderza wroga do 6,5 pola (5 obrażeń, u łowcy 10) | **zrobione** |
| Wilk | 60 mleka | biegnie obok opiekuna; co 1,8 s gryzie wroga do 4,5 pola (5 obrażeń, u łowcy 10), a ugryziony chwilę jest wolniejszy | **zrobione w 0.9** |
| Owczarek | 50 mleka | dla pastuszka: szersza opieka, szybsze krowy; gryzie słabo (3 obrażenia co 2 s) | **zrobione w 0.9** |

Poniższa propozycja powstała przed wersją 0.9. Działa z niej podążanie, pomaganie i wracanie; zwierzęta nadal nie mają własnego zdrowia, więc nie uciekają i nie giną.

**Zachowanie** (prosta maszyna stanów, bez sterowania przez gracza):

| Stan | Kiedy | Co robi |
|---|---|---|
| Podąża | domyślnie | idzie 1–2 pola za właścicielem |
| Pomaga | właściciel atakuje | atakuje ten sam cel |
| Pilnuje | pies przypisany do obory | krąży przy stadzie i szczeka na wrogów, odsłaniając ich |
| Wraca | dalej niż 6 pól od właściciela | biegnie do właściciela, nie walczy |
| Ucieka | mniej niż 25% HP | wraca do właściciela, potem leczy się powoli |

**Utrata:** zwierzę, które zginie, przepada na zawsze, razem z imieniem. Nowe można kupić w zagrodzie za mleko.

**Lista na start (MVP+1):** wilk (walka, tropienie), pies (stado, ochrona), kruk (wykrywa zagrożenia w promieniu). Niedźwiedź, lis, sowa, wąż, jeleń i kot później.

---

## 8. Bogowie i artefakty

### 8.1 Rzetelność mitologii [USTALONE: zasada / PROPOZYCJA: podział]

Gra przedstawia **autorską interpretację** mitologii. W encyklopedii gry (późniejsza funkcja) każde bóstwo dostaje krótką notkę z jednym z trzech oznaczeń. Poniższy podział jest wstępny. **Przed publikacją tekstów w grze trzeba go sprawdzić w literaturze naukowej**, np. w pracach Aleksandra Gieysztora lub Leszka Słupeckiego.

| Postać | Oznaczenie wstępne | Uzasadnienie (do weryfikacji) |
|---|---|---|
| Perun | potwierdzony w źródłach | Ruś: lista bóstw Włodzimierza w „Powieści minionych lat” (980) i przysięgi w traktatach z Bizancjum |
| Weles (Wołos) | potwierdzony w źródłach | Ruś: traktaty z Bizancjum, bóg bydła |
| Mokosz | potwierdzona w źródłach | Ruś: ta sama lista z 980 r. |
| Strzybóg | potwierdzony w źródłach | Ruś: ta sama lista z 980 r. (Stribog) |
| Swaróg | potwierdzony, mało danych | ruska glosa do kroniki Malalasa; Swarożyc u Słowian połabskich |
| Świętowit | potwierdzony w źródłach | Słowianie połabscy: świątynia w Arkonie opisana przez Saxo Gramatyka |
| Marzanna | obrzęd ludowy, status bóstwa niepewny | topienie kukły zimy to żywy zwyczaj; jako bogini pojawia się u Długosza (XV w.), co badacze oceniają ostrożnie |
| Jaryło | późna rekonstrukcja | wschodniosłowiańskie zwyczaje ludowe opisane w XIX w. |
| Leszy, rusałka, południca, utopiec, strzyga, domowik, bies, żmij | folklor | zapisy etnograficzne, głównie XIX–XX w. |

### 8.2 Bogowie w rozgrywce [PROPOZYCJA]

Gracz w każdej misji wybiera w chramie **jednego patrona**. Patron daje:

- **błogosławieństwo** (stały, mały bonus),
- **rytuał** (moc aktywna, koszt bursztynu, długi czas odnowienia),
- **artefakt** (jeden na misję, do kupienia za bursztyn, zajmuje slot 3).

| Bóg | Błogosławieństwo | Rytuał | Artefakt |
|---|---|---|---|
| Perun | +10% obrażeń wręcz | Grom: piorun w obszar po krótkim ostrzeżeniu | **Topór Peruna**: co kilka ciosów błyskawica |
| Weles | zwierzęta mają +20% HP | Wezwanie: duchowy wilk na 30 s | **Kieł Welesa**: wzmacnia towarzysza albo przywołuje duchowego wilka |
| Mokosz | krowy +15% mleka | Opieka: leczy jednostki i krowy w obszarze | **Nić Mokoszy**: regeneracja; raz chroni przed śmiertelnym ciosem |
| Swaróg | szybsza budowa i naprawa | Ogień: płonące strzały przez 20 s | **Młot Swaroga**: budowa, naprawa, obrażenia budowlom |
| Świętowit | +2 zasięgu widzenia | Wróżba: odsłania obszar mapy | **Oko Świętowita**: duży zasięg widzenia, wykrywa ukrytych |
| Marzanna | wrogowie w mgle są wolniejsi | Mróz: spowalnia wrogów w obszarze | **Serce Marzanny**: ciosy spowalniają, magia lodu |
| Strzybóg | +10% szybkości ruchu | Wicher: odpycha wrogów, gasi ogień | (później) |
| Jaryło | trawa odrasta szybciej | Wiosna: natychmiast odnawia łąki w obszarze | (później) |

Mokosz i Jaryło wiążą bogów z ekonomią mleka, a Perun i Marzanna z walką. Dzięki temu wybór patrona zmienia styl gry, a nie tylko liczby.

**Kolejność:** Perun, Weles, Mokosz po MVP; reszta później. **[USTALONE]** Bez trzeciego poziomu awansu.

---

## 9. Architektura techniczna w Godot 4

### 9.1 Zasady [ZROBIONE]

1. **Logika oddzielona od wyglądu.** Logika działa w „przestrzeni siatki” (1 jednostka = 1 pole). Węzły tylko rzutują pozycję na ekran (`Iso.grid_to_world`). Zmiana grafiki lub rzutu nie dotyka logiki.
2. **Jeden krok symulacji.** Całą grę przesuwa `World.tick(delta)`: trawę, budynki, jednostki i rozpychanie. Gra wywołuje go w `_physics_process`, a testy ręcznie. Dzięki temu dwie minuty gry przelicza się w teście w ułamku sekundy.
3. **Czyste klasy logiki bez węzłów** (`RefCounted`): `GrassField`, `GridPathfinder`, `ResourceBank`, `SlotPool`, `CowBrain`, `MapData`. Każdą łatwo przetestować osobno.
4. **Dane poza kodem:**
   - jednostki i budynki: zasoby Godot (`UnitDef`, `BuildingDef`) w `data/units`, `data/buildings`,
   - liczby ekonomii: `data/economy.tres`,
   - mapa: JSON z jednym znakiem na pole i listą obiektów,
   - imiona: `data/names.json`,
   - grafiki: `assets/manifest.json` (ścieżka, skala, punkt oparcia, klatki), generowany przez skrypt importu.
5. **Mózg i ciało.** `CowBrain` decyduje, a `Cow` (węzeł) wykonuje: chodzi, je, oddaje mleko. Test podstawia sztuczne ciało i sprawdza decyzje bez mapy. Ten wzór przeniesiemy na AI wrogów i towarzyszy.
6. **Teksty przez klucze tłumaczeń** (`translations/ui.csv`, kolumny pl i en). Interfejs jest po polsku, angielski działa już teraz (`--locale=en`).

### 9.2 Moduły etapu 1 [ZROBIONE]

| Moduł | Plik | Rola |
|---|---|---|
| Rzut | `scripts/core/iso.gd` | siatka ↔ ekran, romby 128 × 64 |
| Mapa | `scripts/core/map_data.gd` | wczytanie JSON, legenda znaków, blokady |
| Trawa | `scripts/core/grass_field.gd` | ilość, odrost, rezerwacje, wybór najlepszego pola |
| Ścieżki | `scripts/core/grid_pathfinder.gd` | A* (`AStarGrid2D`), wygładzanie, pole najbliższe celu, rozstawienie grupy |
| Zasoby | `scripts/core/resource_bank.gd` | mleko, miód, bursztyn, koszty |
| Miejsca | `scripts/core/slot_pool.gd` | 4 miejsca w budynku, rezerwacja na czas rekrutacji |
| Krowa | `scripts/core/cow_brain.gd`, `scripts/world/cow.gd` | maszyna stanów wypasu |
| Świat | `scripts/world/world.gd` | budowa misji, krok symulacji, rozkazy, wybieranie |
| Widok | `land_view.gd` + `land.gdshader`, `woods.gd`, `bridges.gd`, `shades.gd`, `unit.gd`, `building.gd` | ziemia, drzewa, mosty, sprite'y, cienie, zaznaczenie |
| Sterowanie | `rts_camera.gd`, `selection_controller.gd` | kamera, zaznaczanie, rozkazy |
| Interfejs | `scripts/ui/hud.gd` | liczniki, panel zaznaczenia, rekrutacja, budowa, cel misji, alarmy, ekran końca |
| Walka (0.2) | `unit.gd`, `arrow.gd`, `world.gd` | rozkazy ruch / atak / budowa, trafienia, strzały, śmierć |
| Budowanie (0.2) | `building.gd`, `world.gd`, `selection_controller.gd` | plac budowy, praca drwali, naprawa, zniszczenie, podgląd stawiania |
| Ruch ludzi (0.3) | `scripts/core/motion_library.gd`, `scripts/world/views/` | animacje, stroje i twarze; wybór ruchu do tego, co robi jednostka |
| Miód (0.4) | `scripts/world/apiary.gd`, `world.gd` | łąki kwietne, liczenie kwiatów, miód, awans |
| Towarzysze (0.5) | `scripts/world/companion.gd`, `scripts/defs/companion_def.gd` | czekanie, przywołanie, miejsce na ramieniu, atak i powrót |
| Drogi (0.6) | `world.gd`, `map_data.gd`, `land_view.gd` | plan drogi, praca drwali, usuwanie; od 0.10 rysuje je shader ziemi |
| Pułapki (0.5) | `scripts/world/trap.gd` | złapanie i przytrzymanie pierwszego wroga |
| Obrona (0.7) | `wall.gd`, `tower.gd`, `world.gd`, `grid_pathfinder.gd` | palisada, brama, wieża z jedną osobą, trasy zbójów przez mur |
| Mapy (0.7, od nowa w 0.10) | `tools/make_maps.py`, `scripts/ui/map_menu.gd`, `scripts/ui/minimap.gd` | plan 224 × 224 pól z krótkiego opisu, menu, minimapa |
| Pomocnicy (0.11) | `helper.gd`, `herbalist.gd`, `minstrel.gd`, `shepherd.gd` | leczenie, klątwa, pieśń, opieka nad krowami i pszczołami |
| Pioruny (0.11) | `world.gd`, `lightning.gd`, `scorch.gd` | uderzenie w krąg, kolejne pioruny, ślad na ziemi |
| Umocniony obóz (0.11) | `tools/fortify_camps.py`, `grid_pathfinder.gd`, `march.gd` | palisada, bramy i wieże zbójów, trasa szturmu przez mur, wspólny marsz |
| Wioski (0.12) | `village.gd`, `match_setup.gd`, `order_desk.gd` | strony i drużyny, opis gry, jedna droga dla wszystkich rozkazów |
| Komputerowy gracz (0.12) | `village_mind.gd` | lista życzeń, wybór działek, obrona, wyprawy, trzy poziomy |
| Gra w sieci (0.12) | `scripts/net/net_game.gd`, `lan_beacon.gd` | wspólne tury, porównanie odcisków, naprawa migawką, szukanie gier w sieci lokalnej |
| Zapis (0.12) | `snapshot.gd`, `save_file.gd` | cały stan gry jako dane; zapis szybki i samoczynny |
| Mgła wojny (0.12) | `fog_of_war.gd` + `.gdshader` | co widać teraz i co widziano kiedyś, pergamin, minimapa |
| Dźwięk (0.12) | `tools/make_sounds.py`, `sound_board.gd` | dźwięki i pieśni z obliczeń, spokojna i wojenna muzyka |
| Pomoc w grze (0.12) | `advisor.gd`, `game_menu.gd`, `end_screen.gd` | rady, menu z klawiszami, podsumowanie wiosek |
| Malowany styl (0.14) | `tools/ink.py`, `tools/draw_world.py`, `tools/make_brush.py`, `land.gdshader`, `undergrowth.gd`, `person_figure.gdshader` | żywe kolory i wspólny kontur obrazków, pociągnięcia pędzla na ziemi, kamienie i rośliny |
| Wróg (0.2) | `scripts/world/enemy_director.gd` | straż obozu, fale napadów z pliku mapy, uzupełnianie straży |

### 9.3 Następne systemy [PROPOZYCJA]

- **Walka [ZROBIONE w 0.2, prościej niż w tej propozycji]:** zamiast osobnych komponentów i obiektów rozkazów jednostka ma jeden rozkaz (`Order`: ruch, atak, budowa) i statystyki walki w `UnitDef`. Zobacz DECISIONS D11. Od 0.3 moment trafienia pochodzi z danych animacji (D18). Kolejka rozkazów przyjdzie później.
- **AI wroga [ZROBIONE w 0.2]:** `EnemyDirector`. Straż stoi przy obozie, a obóz co 100 s wysyła rosnący napad, który idzie najpierw na krowy. Na razie fale rosną z czasem, nie z tym, jak bardzo gracz zwleka.
- **Mgła wojny [ZROBIONE w 0.12]:** siatka widoczności liczona kilka razy na sekundę z zasięgu widzenia ludzi i domów, rysowana jako mała tekstura na całą mapę. Shader robi z niej pergamin z poszarpanym brzegiem. Zobacz D89.
- **Światło:** `CanvasModulate` dla pory dnia i `PointLight2D` dla ognisk i czarów. Cienie zostają jako miękkie owale (już są), bo pełne cienie 2D przy setkach obiektów są drogie, a mało widoczne w tym stylu.
- **Ścieżki dla wielu jednostek:** A* na 44 × 44 polach trwa 0,3 ms, a na 224 × 224 najdłużej 2 ms (0.10). Przy ponad 100 jednostkach rozważymy pola przepływu (flow field), ewentualnie w C#.
- **Zapis gry [ZROBIONE w 0.12]:** stan logiki zapisuje się jako zwykłe dane, bez list pól pisanych ręcznie. Zobacz D86 i D91.

### 9.4 GDScript czy C# [PROPOZYCJA]

Zostajemy przy GDScript. Przy kilkunastu, kilkudziesięciu jednostkach i siatce 44 × 44 jest wystarczająco szybki, a cały krok symulacji działa w testach bez problemu. C# rozważymy tylko dla konkretnego gorącego miejsca, zmierzonego profilerem (np. pola przepływu na dużej mapie). Dwa języki w małym projekcie to dodatkowy koszt budowania i eksportu.

---

## 10. Struktura folderów

```
slava/
├── project.godot
├── README.md                 opis po angielsku
├── assets/                   grafiki gotowe do gry (generowane skryptami)
│   ├── manifest.json         skala i punkt oparcia nieruchomych grafik
│   ├── audio/                dźwięki i pieśni z tools/make_sounds.py
│   ├── people/               ludzie: obrazki części ciała, stroje, twarze, pozy
│   ├── world/                budynki, krowa, drzewa, miejsca
│   └── land/                 ziarno papieru dla podłoża
├── data/                     dane gry do edycji bez kodu
│   ├── units/*.tres          UnitDef
│   ├── buildings/*.tres      BuildingDef
│   ├── economy.tres          EconomyConfig
│   ├── maps/*.json           mapy misji
│   ├── faces.json            kto może mieć jaką twarz
│   └── names.json            imiona ludzi i krów
├── scenes/main.tscn
├── scripts/
│   ├── core/                 czysta logika (bez węzłów)
│   ├── defs/                 klasy definicji (Resource)
│   ├── world/                węzły mapy: świat, jednostki, budynki, kamera
│   │   └── views/            wygląd jednostek: ruch ludzi i zwierząt
│   ├── net/                  gra w sieci lokalnej
│   ├── scenery/              oprawa: pory dnia, lampy, dym, zwierzęta w tle, iskry
│   ├── ui/                   interfejs
│   └── debug/                narzędzia sprawdzające (demo wejścia myszy)
├── translations/ui.csv       teksty pl / en
├── tests/                    testy uruchamiane bez okna
├── tools/                    skrypty Python: import grafik i ruchu, malowany styl, mapy, dźwięki, paczka ZIP
└── docs/                     GDD, decyzje, zrzuty ekranu
```

**[PROPOZYCJA] Później dojdą:** `data/items/` (ItemDef), `data/gods/`, `data/companions/`, `scripts/combat/`, `scripts/ai/`, `assets/animations/` (arkusze warstw z potoku animacji) i osobny projekt `art-rig/` na szkielet postaci.

---

## 11. Modułowy system postaci i animacji

### 11.1 Porównanie podejść

| Kryterium | A: szkielet w grze (Skeleton2D, Bone2D, IK na żywo) | B: tylko gotowe arkusze klatek | C: hybryda (szkielet do tworzenia, warstwy klatek w grze) |
|---|---|---|---|
| Wymienne wyposażenie | łatwe (podmiana sprite'a na kości) | trudne (każda kombinacja to osobny arkusz) | łatwe (każda warstwa ma własny arkusz, ta sama klatka) |
| Wygląd pixel artu | obracane piksele „pływają” i robią schodki | najlepszy, można poprawiać ręcznie | dobry: render w 2× i zmniejszenie, możliwe poprawki ręczne |
| Koszt w grze przy 50–100 jednostkach | wysoki (kości, IK, wiele węzłów na postać) | najniższy | niski (5–8 sprite'ów z tym samym numerem klatki) |
| Koszt tworzenia | niski po zbudowaniu szkieletu | bardzo wysoki | niski po zbudowaniu potoku |
| Kontrola momentu ciosu | tak | ręcznie | tak (dane z eksportu, jak `strikeFrame`) |

### 11.2 Rekomendacja: C, hybryda [ZROBIONE w 0.3 dla ludzi, prościej niż w tej propozycji]

**Jak jest w grze:** biblioteka ruchu ludzi 1.0 daje wspólne pozy i osobne obrazki części ciała w 8 kierunkach. Zamiast wypalać arkusze klatek, gra składa postać z obrazków na podstawie gotowych póz. Nie ma kości ani IK w grze, a strój i twarz zmienia się przez podmianę obrazków. Zobacz DECISIONS D17–D22. Poniższa propozycja zostaje jako punkt odniesienia dla zwierząt.


1. **Wspólny szkielet ludzi** w osobnym projekcie narzędziowym (Godot albo rozbudowany `rig.js` z drwala, który już ma IK łokci i kolan). Kości: miednica, tułów, szyja, głowa, ramiona, przedramiona, dłonie, uda, podudzia, stopy oraz punkty mocowania: `hand_r`, `hand_l`, `back`, `head`, `belt`.
2. **Animacje tworzone raz na szkielecie** (idle, chód, bieg, ataki według broni, praca, trafienie, śmierć) w 5 kierunkach (S, SE, E, NE, N). SW, W i NW to odbicia lustrzane.
3. **Wypalanie (bake) warstw:** dla każdej animacji i kierunku eksport osobnych arkuszy dla warstw: ciało i skóra, strój, pancerz, głowa i twarz, włosy i zarost, nakrycie głowy, broń, tarcza. Wszystkie mają te same klatki i ten sam punkt oparcia.
4. **W grze:** postać to stos kilku `Sprite2D` z tym samym numerem klatki. Kolory włosów, skóry i ubrań zmienia shader podmiany palety, jak w kreatorze 0.4 (`catalog.json`). Eksport zapisuje dane klatek: moment ciosu, położenie dłoni, punkt wylotu strzały.
5. **Kolejność warstw** zależy od kierunku (w widoku z tyłu tarcza jest przed ciałem, kołczan za ciałem). Zapisujemy ją w danych kierunku, nie w kodzie.

### 11.3 Budżet klatek [PROPOZYCJA, do pomiaru]

| Animacja | Klatki | kl./s |
|---|---|---|
| Idle | 8–12 | 8 |
| Chód | 8 | 12 |
| Bieg | 8 | 14 |
| Atak (na typ broni) | 8–10 | 12 |
| Trafienie | 3 | 12 |
| Śmierć | 8 | 10 |
| Praca (budowa, rąbanie, rytuał) | 10–16 | 10–12 |

Obecny drwal ma 64 klatki przy 20 kl./s, czyli jakość „filmową”. Do gry wystarczy co czwarta klatka (16 klatek przy 10 kl./s), a moment ciosu wypada wtedy na klatce 8. Pamięć trzeba zmierzyć na pierwszej postaci. Warstwy ciała, głowy i włosów są wspólne dla wszystkich klas, a w grze arkusze ruchu przechowujemy w rozdzielczości 1×, nie 2×.

### 11.4 Kierunki etapami [USTALONE: 1 → 4 → 8; ludzie mają 8 od wersji 0.3]

1. SE (obecny widok ¾) + odbicie SW.
2. Dodanie NE + odbicie NW (widok z tyłu).
3. S, E, N → pełne 8 kierunków.

---

## 12. Lista potrzebnych grafik i animacji

### MVP (etapy 2–7)

| Grupa | Elementy | Uwagi |
|---|---|---|
| Podłoże | trawa w 4 stanach, łąka kwietna w 2 stanach, las, woda, bród, piasek, droga | **zrobione w 0.10**: rysuje je shader, więc kafelki nie są potrzebne |
| Krowa | idle, chód, wypas (pochylona głowa), ucieczka, trafienie, śmierć | **są (0.9)**: dziewięć umaszczeń, 8 kierunków |
| Drwal / cieśla / topornik | idle, chód, atak siekierą, budowa (młotek), rąbanie przeszkody, trafienie, śmierć | cieśla i topornik to zmiana warstw broni i stroju |
| Łucznik | idle, chód, strzał, trafienie, śmierć | strzała jako osobny pocisk |
| Zbój z toporem | idle, chód, atak, trafienie, śmierć, prowadzenie krowy | |
| Budynki MVP | obora, chata drwali, chata łowców, obóz zbójów: plac budowy, 3 etapy budowy, uszkodzenie, zniszczenie | **są (0.8)**: cztery widoki, etapy i zgliszcza; brakuje wyglądu uszkodzonego domu oraz czterech widoków wieży i pasieki |
| Przeszkody | pień i głaz do usunięcia (2 stany) | |
| Źródło miodu | pasieka + barć na drzewie | |
| Interfejs | ikony mleka, miodu, bursztynu; ikona miejsc w budynku; ikona awansu; ramka panelu (ciemne drewno, rzeźbienia); kursory: ruch, atak, wypas | teraz są tymczasowe ikony wektorowe |
| Efekty | trafienie, kropla mleka, awans, wybór celu | |

### Po MVP

Żerca i jego specjaliści (woj, włócznik i ich awanse są od 0.9); kolejni towarzysze (kruk; wilk i pies są od 0.9); bogowie jako karty w chramie (z istniejących ilustracji); artefakty (ikona + efekt); duchy i stworzenia; pora dnia, pogoda; palisada z bramą (segmenty).

---

## 13. Ponowne wykorzystanie istniejących grafik

| Materiał | Użycie w prototypie 0.1 | Dalsze użycie |
|---|---|---|
| Krowa | jednostka krowy do wersji 0.8 | zastąpiona paczką Stado |
| Paczki Stado oraz Wilk i Krowa | — | od 0.9 **dziewięć krów i wilk w ruchu**; programem z paczki powstał też owczarek |
| Paczka Włosy i Twarze (72 twarze, 96 fryzur, 12 bród) | — | od 0.9 **głowy mieszkańców wioski**; twarz z przepaską wieszcza czeka na chram |
| Paczka Zabudowa (5 budynków z 4 stron, etapy budowy, zgliszcza, otoczenie) | — | od 0.8 **obora, chata drwali, chata łowców, plac budowy, zgliszcza, studnia, maselnica, poidło**, od 0.9 **chata wojów**, od 0.11 **chram**; czekają ule, tarcza i wóz bursztynu |
| Obora | obora do wersji 0.7 | zastąpiona paczką Zabudowa |
| Chata mieszkalna | chata drwali do wersji 0.7 | zastąpiona paczką Zabudowa |
| Strzelnica łucznicza | chata łowców do wersji 0.7 | zastąpiona paczką Zabudowa |
| Chata z tarczami | — | chatę wojów zrobiła paczka Zabudowa (0.9) |
| Chram z posągami | — | chram |
| Pasieka | **pasieka (od 0.4)** | |
| Kuźnia, stoisko kupieckie, chata zielarki | — | kuźnia (ekwipunek), targ, chata uzdrowiciela |
| Wieża, brama, palisada, dwór | **wieża, brama i palisada (0.7)** | dwór w palisadzie jako siedziba wroga w misji |
| Zrujnowana chata | **obóz zbójów** | |
| Drzewa, świerki, głazy, podszyt, pień | **dekoracje i przeszkody** | pień jako przeszkoda do usunięcia przez drwala |
| Kępa trawy, droga gruntowa | — | to bloki z bokami, nie bezszwowe kafelki; tylko jako wzór: do 0.9 posłużyły do kafelków |
| Most, pomost, zagroda, studnia | studnia do wersji 0.7 | most nad rzeką; zagroda jako rozbudowa obory |
| Święty dąb, kurhan, posąg, ruiny, źródełko | **święty dąb, kurhan** | miejsca bursztynu, barcie, punkty orientacyjne |
| Zbóje (6) | — (od 0.3 zbóje pochodzą z biblioteki ruchu) | wzór stroju dla herszta i pozostałych |
| Zwierzęta (6) | — | dzikie zwierzęta i towarzysze |
| Bogowie (6) | — | karty patronów w chramie |
| Duchy (6), upiory (6) | — | stworzenia neutralne i nocni wrogowie |
| Bohaterowie (6) | — | postacie kampanii (np. gęślarz jako narrator) |
| Pętle idle kreatora 0.4 (8) | — (w 0.1 i 0.2 jednostki w grze) | zastąpione biblioteką ruchu |
| Wzory postaci (8 PNG) | — (w 0.1 i 0.2 portrety) | ekran postaci; portret w panelu rysuje teraz biblioteka ruchu |
| Biblioteka ruchu ludzi 1.0 | **wszyscy ludzie w grze**: 18 animacji, 16 strojów, 40 twarzy, 8 kierunków | kolejne zawody i animacje (lista w `tools/import_motion.py`) |
| 152 warstwy kreatora | — | wzór stylu i kolorów warstw; jedna poza ¾, więc nie zastąpią innych kierunków |
| Animacja drwala (64 klatki, IK) | — | rąbanie przeszkody (po zmniejszeniu do 16 klatek) i wzór dla wspólnego szkieletu |

Przy imporcie skrypt `tools/import_assets.py` przycina przezroczyste marginesy, skaluje do rozmiaru w grze (obora ok. 250 px; człowiek z biblioteki ruchu ma ok. 112 px), zapisuje w 2× dla ostrego zoomu i notuje sumę SHA-256 źródła z `Spis.csv`. Oryginały zostają poza repozytorium.

---

## 14. Zakres MVP

**[USTALONE]** Jedna misja od początku do końca: rozbudowa osady, ochrona stada przed zbójami, zniszczenie ich obozu.

| Element | Zakres | Stan |
|---|---|---|
| Mapa | trawa, łąki kwietne, las, rzeka, drzewa, kamienie, start gracza, obóz wroga | **zrobione**, od 0.10 bez kafelków |
| Kamera | ruch, krawędź ekranu, zoom | **zrobione** |
| Zaznaczanie | pojedyncze, ramką, z Shift, cały typ podwójnym kliknięciem | **zrobione** |
| Ruch | A*, omijanie przeszkód, rozpychanie, rozstawienie grupy | **zrobione** |
| Krowy | wypas, odrost trawy, mleko, punkt wypasu | **zrobione** |
| Rekrutacja | koszt w mleku, 4 miejsca w budynku, kolejka | **zrobione** |
| Interfejs | liczniki, panel zaznaczenia, portret, rekrutacja, komunikaty | **zrobione** (tymczasowy wygląd) |
| Budynki | obora, chata drwali, chata łowców, pasieka | **zrobione**: plac budowy, praca drwali, naprawa, zniszczenie |
| Jednostki | krowa, drwal, łucznik, topornik, cieśla, zbój | **zrobione**, także strzelec, łowca i zbój z łukiem |
| Walka | zdrowie, śmierć, wręcz i dystans | **zrobione**, od 0.3 z pełnymi animacjami ludzi |
| AI wroga | napady na krowy, obrona obozu | **zrobione** w prostej wersji |
| Miód i awans | pasieka na łące kwietnej, awans drwala i łucznika | **zrobione w 0.4** |
| Specjaliści i sokół | dwa topory, strzał z daleka, pułapki, towarzysz za mleko | **zrobione w 0.5** |
| Drogi i obracanie | droga układana przez drwali, chaty przodem do drogi, obracanie budynków | **zrobione w 0.6** |
| Obrona | palisada, brama, wieża strażnicza, leczenie poza walką, rozkazy i awanse grupy | **zrobione w 0.7** |
| Dziesięć malowanych map | menu, drogi od brzegu do brzegu, jeden obóz na każdej | **zrobione w 0.7** |
| Artefakty, flagi, samodzielna naprawa | siedem artefaktów, flaga zbiórki, naprawa budynków obok | **zrobione w 0.8** |
| Cztery strony budynków i czytelne mapy | budynki namalowane z czterech stron, trzy etapy budowy, zgliszcza, jasne drogi, ciemniejsze przeszkody | **zrobione w 0.8** |
| Chata wojów | woj i włócznik, cztery awanse, tarcze, wielki miecz, oszczepy | **zrobione w 0.9** |
| Pastuszek i zwierzęta | opieka nad stadem, przywoływanie, wilk, owczarek, dziewięć umaszczeń krów w ruchu | **zrobione w 0.9** |
| Burzenie i przenoszenie | wszystkie budynki, drogi, palisady, studnia, maselnica, poidło; trzy ustawienia bramy | **zrobione w 0.9** |
| Jeden styl i większe mapy | rysunek tuszem dla całej gry, dziesięć map po 224 × 224 pola, minimapa, 50 gotowych postaci, stroje zawodów, czarni wrogowie, szturm, który się broni | **zrobione w 0.10** |
| Dwa zawody w każdym domu | zielarka, żerca, gęślarz i osiem nowych awansów, chram, nowe nazwy budynków, 80 gotowych postaci | **zrobione w 0.11** |
| Umocniony obóz | palisada, bramy i dwie wieże zbójów na każdej mapie, szturm jednym rozkazem, wspólny marsz | **zrobione w 0.11** |
| Potyczki | do trzech komputerowych wiosek z własną gospodarką, trzy poziomy, drużyny | **zrobione w 0.12** |
| Gra w sieci | do czterech osób w sieci lokalnej, komputer przejmuje wioskę tego, kto odszedł | **zrobione w 0.12** |
| Mgła, dźwięk, zapis, wygoda | mgła wojny, dźwięki i trzy pieśni, zapis gry, natarcie, grupy, tempo, rady, menu gry | **zrobione w 0.12** |
| Malowany świat | dziewięć krain w kolorach map Tomka, ślady pędzla na ziemi, kamienie nad wodą, podszyt, nowe brzozy i wierzby | **zrobione w 0.14** |
| Wygrana i porażka | zniszczony obóz / utrata osady; w potyczce ostatnia drużyna z domem | **zrobione** |

---

## 15. Roadmapa produkcji

Każdy etap kończy się grą, którą da się uruchomić, testami i zrzutami ekranu.

| Etap | Zawartość | Jak sprawdzimy | Stan |
|---|---|---|---|
| **0. Fundament** | repozytorium, import grafik, manifest, dane, tłumaczenia, testy bez okna | testy przechodzą | **zrobione** |
| **1. Osada i stado** | mapa izometryczna, kamera, zaznaczanie, ruch z A*, krowy i trawa, mleko, rekrutacja z limitem 4 | 22 testy + zrzuty + demo myszy | **zrobione** |
| **2. Walka** | zdrowie, atak, cel i pościg, łucznik strzela, śmierć zwalnia miejsce w budynku, zbój napada na krowy, krowa ucieka | 33 testy (walka, śmierć, ucieczka krowy, napad) + demo myszy | **zrobione w 0.2** |
| **3. Budowanie** | plac budowy, koszt w mleku, drwal buduje i naprawia, usuwanie pnia i głazu | test: chata powstaje z pracy dwóch drwali | **zrobione w 0.2**, bez usuwania pnia i głazu |
| **4. Miód i awans** | pasieka zależna od łąk, barcie, awans drwal → topornik / cieśla z zachowaniem imienia i twarzy | testy: pasieka tylko na łące, miód z kwiatów, awans zachowuje imię, twarz i miejsce | **zrobione w 0.4**, bez barci |
| **5. Misja 1** | cele misji, fale napadów, mgła wojny, minimapa, wygrana i porażka | przejście misji od początku do końca | cel, fale, wygrana i porażka **zrobione w 0.2**, minimapa **w 0.10**, mgła **w 0.12** (w potyczkach) |
| **6. Animacje v1** | ruch ludzi: bieg, ataki, strzał, praca, trafienie, śmierć; potem ruch zwierząt | testy momentu trafienia, kroków i kierunków + nagrania klatka po klatce | ludzie **zrobione w 0.3** (8 kierunków), zwierzęta **zrobione w 0.9** |
| **7. MVP do pokazania** | grafika interfejsu, kursory, dźwięki tymczasowe, balans, eksport Windows | build .exe działa na czystym komputerze | dźwięki i muzyka **zrobione w 0.12**, grafika interfejsu i kursory **w 0.13**; reszta nie |
| 8+ | bogowie w chramie (sam chram **zrobiony w 0.11**), wroga wioska (**zrobiona w 0.12**), ekwipunek, towarzysze, bursztyn, kampania | | po MVP |

---

## 16. Fabuła i kampania

Kampania: **[USTALONE 2026-12-26]**, misje 1–3: **[ZROBIONE w 0.16, fabuła i trudność przyjęte przez Tomka]**, misje 4–8 z zakończeniem: **[ZROBIONE w 0.17, przyjęte przez Tomka]**.

**Świat.** Dolina Siedmiu Łąk: kraina rzek, puszcz i pastwisk, w której ludzie, duchy i bogowie żyją obok siebie, choć nie zawsze w zgodzie. Od kilku zim w kurhanach giną bursztynowe dary dla przodków. Duchy zaczynają się budzić, a sąsiednie plemiona walczą o coraz mniejsze pastwiska.

**Osada gracza.** Mała wieś nad rzeką. Ma oborę, kilka chat i więcej krów niż wojowników.

**Główny motyw.** Ktoś okrada kurhany. Zbóje są tylko pierwszym znakiem większego problemu: wódz z Dębowego Grodu (znak: słońce na czerwonym tle) zbiera bursztyn, żeby „kupić” przychylność bogów i wypędzić wszystkich z doliny. W piątej misji gracz wybiera, czy oddać bursztyn przodkom, czy zatrzymać go dla wsi. To jest wątek „konsekwencji decyzji”.

**Humor.** Słowiański absurd w małych scenach: krowa, która uparcie wraca do jednej kępy przy świętym dębie, Domowik obrażony o niedolane mleko (trzeba mu postawić miskę, co kosztuje mleko i jest zabawną mini-decyzją), zbóje kłócący się o to, czyja krowa jest „ładniejsza”.

**Jak działa kampania [ZROBIONE w 0.16]:**

- Menu: Kampania · Scenariusze · Potyczka · Gra w sieci. Scenariusze to dotychczasowe 11 misji z niezmienionymi zasadami i trudnością.
- Misja składa się z etapów. Etap ma cele, wypowiedź jednego z bohaterów i własne napady. Etap kończy się, gdy cele są osiągnięte albo gdy minie jego czas. Cel raz osiągnięty zostaje osiągnięty.
- Opowiadają malowani bohaterowie z paczki Tomka: gęślarz (narrator), gospodyni, zielarka, łowca w wilczej skórze i konny z włócznią. Od piątej misji dochodzą wiedźma z mokradeł, Domowik i Dzierżykraj, wódz Dębowego Grodu.
- Po zwycięstwie gracz wybiera do trzech osób. Zachowują imię, twarz, awans, przedmiot i zwierzę. Kto poległ, ten nie wraca, nawet jako nowy rekrut.
- Przegraną misję zaczyna się od nowa z tymi samymi trzema osobami.
- Kliknięcie celu przesuwa kamerę do miejsca, o które w nim chodzi. To samo miejsce ma bursztynowy krąg na małej mapie.

**Co doszło w 0.17 [ZROBIONE]:**

- **Jeńcy:** czekają, aż w pobliżu nie będzie strażnika. Kto do nich podejdzie, temu dołączają do drużyny.
- **Miejsca do zdobycia i utrzymania:** krąg na ziemi zapełnia się, gdy stoją w nim nasi, a nie ma wroga. Zdobyte miejsce ma chorągiew, bramę, która się otwiera, albo ognisko.
- **Wóz z bursztynem:** jedzie, gdy obok idą jego ludzie, staje, gdy zostaje sam, i zmienia właściciela, gdy ktoś stanie przy nim bez wroga w pobliżu.
- **Zapasy na ucztę:** mleko i miód odkłada się naprawdę, znikają ze spiżarni.
- **Wódz:** ma większy krąg i zawsze widoczny pasek życia, jego rany się nie goją, a pokonany poddaje się i zostaje żywy.
- **Decyzja:** pytania nie da się pominąć. Odpowiedź zmienia misje 6, 7 i 8 oraz zakończenie.

**Misje:**

| Nr | Misja | Na czym polega | Co wychodzi na jaw | Stan |
|---|---|---|---|---|
| 1 | Łąka nad rzeką | nauka: czwarta krowa, droga, Zagroda, czworo łuczników, dwa napady | w worku zbója jest bursztyn z kurhanu, a na worku słońce | ZROBIONE |
| 2 | Mleczna Dolina | pastuszek sprowadza do domu trzy z pięciu uprowadzonych krów, po drodze pierwszy miód i awans | zbóje liczą noce do napadu na Złote Łany | ZROBIONE |
| 3 | Złote Łany | wieś na rozstaju: przygotowania do zmroku, potem pięć napadów z czterech stron do świtu | konny z Dębowego Grodu proponuje „spokój za bursztyn” | ZROBIONE |
| 4 | Wilcze Jary | bez obory i chat: garstka ludzi i dwa wilki uwalnia ośmioro kopaczy w trzech miejscach, a potem pali obóz | zbóje rozkopali sześć kurhanów z siedmiu, a ślady wozów prowadzą do Dębowego Grodu | ZROBIONE |
| 5 | Mokradła Welesa | wojsko z zielarką, odbicie wozu z bursztynem, przewiezienie go do siódmego kurhanu i obrona wzgórza | **wybór:** oddać bursztyn przodkom albo zatrzymać go dla wsi | ZROBIONE |
| 6 | Przełęcz Peruna | zima: sześć wozów jedzie dwiema drogami, trzeba zatrzymać cztery | konny odchodzi od wodza i dołącza; ma na imię Ratibor | ZROBIONE |
| 7 | Wyspa Kupały | odłożenie mleka i miodu na ucztę, zapalenie czterech ognisk i utrzymanie trzech | odpowiadają ogniska dziewięciu wsi, dolina przestaje płacić | ZROBIONE |
| 8 | Dębowy Gród | wojsko, dwie z czterech bram, a na końcu wódz Dzierżykraj przy swoim dworze | wódz sam odnosi bursztyn do kurhanów, a Wędrowniczka się znajduje | ZROBIONE |

**Co zmienia wybór z piątej misji:**

| | Bursztyn oddany przodkom | Bursztyn zatrzymany |
|---|---|---|
| Misje 6–8 | ludzie z doliny przychodzą pomóc | większy zapas mleka i miodu na początku, ale więcej wrogów |
| Opowieść | „przodkowie to pamiętają” | „kurhan trochę się gniewa, ale mu przejdzie” |

Oba warianty kończą się dobrze. „Zatrzymany” jest trudniejszy i gra mówi o tym przy przycisku.

**Starsze pomysły, z których można czerpać [PROPOZYCJA]:** Leszy, który nie lubi siekier i którego można przebłagać miodem; brody we mgle; kurhan z wyborem między bursztynem a spokojem przodków; rusałki w noc Kupały.

---

## 17. Ograniczenia prototypu 0.17 (stan na dziś)

- Opowieść ma jedno rozwidlenie, a zakończenia różnią się jedną wypowiedzią. Misje 6–8 mają te same cele po obu decyzjach.
- Trudność kampanii ustawiły testy i prosty gracz sterowany skryptem (`tests/sim/campaign_sim.gd`), a przyjął ją Tomek. Nikt poza nim jeszcze w nią nie grał.
- Bohaterowie opowieści to obrazy i tekst, nie mają głosu. Po mapie chodzi tylko dwóch: Ratibor i wódz, w strojach zwykłego oszczepnika i tarczownika, bo osobnych rysunków do ruchu nie ma.
- Wóz z bursztynem jest jednym obrazkiem: jego koła się nie kręcą i nikt go nie ciągnie.
- Gra działała dotąd na jednym komputerze (RTX 4070 i Intel UHD). Na baterii wersja w przeglądarce jest dużo wolniejsza: 29 klatek na sekundę w pierwszej misji i 19 w menu zamiast około 80.
- Noc jest tylko widokiem: nikt nie śpi i nikt nie widzi gorzej. Nie ma deszczu ani burz, a śnieg na dachach ma jedną grubość.
- Ptaki, pszczoły i motyle są ozdobą i niczego nie robią.
- Gra w sieci jest sprawdzona do trzech okien na jednym komputerze, a nie na dwóch prawdziwych komputerach. Przez internet zadziała tylko z przekierowanym portem 24690. Zapora Windows może zapytać o zgodę. Wszyscy muszą mieć tę samą wersję.
- W grze sieciowej tempo jest stałe, a zapisu nie da się wczytać. Gdy gospodarz zamknie grę, pozostali nie grają już razem: każdy kończy sam, z komputerami.
- Komputerowy gracz widzi przez mgłę, nie stawia palisad ani pułapek, nie burzy i nie przenosi domów.
- Potyczki sprawdziły komputery grające ze sobą i losowe rozkazy, a nie ludzie. Nie wiadomo, czy „zwykły” jest dla człowieka zwykły.
- Dźwięki i pieśni policzył program. Strojenie i głośność są zmierzone, ale nikt nie ocenił ich uchem.
- Kampania i scenariusze mają odkrytą mapę, mgła jest tylko w potyczkach i w sieci.

- Drzew nie można ściąć, a skał usunąć. Mapy są nowym rysunkiem według planu obrazów Tomka, a nie samymi obrazami: zniknęło kilka szczegółów, na przykład wiatrak, latarnia i schody w klifach.
- W scenariuszach na każdej mapie jest jeden obóz zbójów i ten sam plan napadów.
- Na wieżę nikt się nie wspina krok po kroku: osoba znika pod drabiną i pojawia się na górze. Mieści się tam jedna osoba, a drwal może stamtąd tylko patrzeć.
- Nikt nie ma drabin ani taranów: zbóje i nasi biją w palisadę tym, co mają w rękach. Na mury i domy stworzone są tylko pioruny.
- Zbóje nie naprawiają palisady i wież, a łucznika, który spadł z wieży, nikt nie zastępuje.
- Chram nie ma jeszcze bogów ani darów.
- Wieża i pasieka mają jeden rysunek. Tył wieży to jej połowa bez drabiny i odbicie tej połowy, pasieka tylko się odbija.
- Miejsca na mapach (święty dąb, kurhan i inne) są tylko ozdobą i stoją na stałe. Przenosiny są jednym krokiem: nikt nie nosi belek.
- Działa 7 z 36 artefaktów. Broń w ręku nie zmienia wyglądu razem z artefaktem. Siekiera Borowa miała przyspieszać usuwanie pni, a że tego jeszcze nie ma, przyspiesza układanie dróg.
- Droga nie musi łączyć się z resztą osady: wystarczy krótki kawałek przed chatą.
- Cieśla tylko pracuje szybciej i nie ma jeszcze własnej budowli. Drwale nie usuwają pni i głazów.
- Zwierzęta towarzyszące nie mają własnego zdrowia i nie można ich zaatakować. Dzikie wilki nikogo nie atakują. Zbóje mają dwie krowy od początku gry, ale w napadach nie kradną następnych. Zbóje nie widzą pułapek i ich nie omijają.
- Owczarka nie ma w paczce zwierząt: narysował go program z paczki wilka, według obrazka psa pasterskiego.
- Głowa i tułów mają dwa obrazki: przód i tył. Postać widziana dokładnie z przodu patrzy trochę w bok. Twarze nie mrugają i nie mówią. Tył głów mieszkańców składa skrypt z namalowanych włosów, bo paczka pokazuje je tylko z przodu.
- Strzelanie, praca i upadek mają sześć widoków zamiast ośmiu, bo z przodu i z tyłu łuk i młotek zasłania tułów.
- Rąbanie jest wczytane, ale czeka na usuwanie pni. Strzały i oszczepy nie chybiają.
- Etapy budowy i zgliszcza są wspólne dla wszystkich domów i mają jeden widok, więc dla dwóch stron są odbite lustrzanie. Pasieka, wieża i palisada rosną po staremu, od dołu rysunku.
- Ludzie, zwierzęta i domy pochodzą z różnych paczek. Łączy je paleta i kontur, ale z bliska dom ma drobniejsze kreski niż człowiek.
- Gotowych postaci jest 80, więc w długiej grze i w potyczkach imiona i twarze się powtarzają.
- Zbóje nie mają strategii: napady idą do najbliższej krowy, a straż tylko broni obozu.
- Nagłówki mają czcionkę Bona Nova, a przyciski i zwykły tekst domyślną czcionkę Godota.
- **[USTALONE 2026-12-26]** Trudność scenariuszy (dawnych misji) z wersji 0.11 zostaje. W 0.12 sprawdzona od nowa symulacją (`tests/sim/balance_sim.gd`), bez testów z ludźmi: 4 gry na każdej z 11 map dla każdej strategii, razem 44. Gracz bierny przegrywa zawsze. Kto atakuje od razu drwalami i łucznikami, wygrywa 3 gry, z chatą wojów 31. Kto przygotuje się do 5. minuty albo zacznie od pastuszka, wygrywa 39–44. Skrypt nie układa dróg, nie stawia pułapek ani palisad, nie celuje piorunami i nie przywołuje dzikich zwierząt.
