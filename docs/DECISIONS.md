# Dziennik decyzji technicznych

Krótkie wpisy: co postanowiliśmy, dlaczego i czego to dotyczy. Nowe decyzje dopisujemy na końcu.

## D1. Mapa izometryczna 2:1 (romby 128 × 64)
**Dlaczego:** budynki i elementy terenu w atlasie stoją na rombach. Inny rzut wymagałby przerysowania budynków.
**Skutek:** `TileMapLayer` z `TILE_LAYOUT_DIAMOND_DOWN`; test `test_iso_matches_tilemap` pilnuje, żeby `Iso` i kafelki dawały to samo położenie.

## D2. Logika w przestrzeni siatki, widok tylko rzutuje
**Dlaczego:** prostsze ścieżki, odległości i testy; możliwa zmiana rzutu lub grafiki bez zmian w logice.
**Skutek:** jednostki mają `grid_pos`; `position` węzła to `Iso.grid_to_world(grid_pos)`.

## D3. Jeden krok symulacji `World.tick(delta)`
**Dlaczego:** testy mogą przeliczyć minuty gry w ułamku sekundy i bez okna; kolejność aktualizacji jest stała.
**Skutek:** węzły nie liczą logiki w `_process`; tam jest tylko animacja i rysowanie.

## D4. Dane jako zasoby Godot i JSON
**Dlaczego:** zmiany statystyk, kosztów i map bez dotykania kodu (wymóg data-driven).
**Skutek:** `UnitDef`, `BuildingDef`, `EconomyConfig` (.tres); mapa i imiona w JSON; grafiki opisane w `assets/manifest.json`, generowanym przez `tools/import_assets.py`.

## D5. Własny prosty runner testów
**Dlaczego:** brak dodatkowych wtyczek (np. GUT) do pobierania i aktualizowania; testy działają z wiersza poleceń.
**Skutek:** `tests/run_tests.gd`, pliki `tests/test_*.gd`, kod wyjścia 1 przy błędzie.

## D6. A* na siatce (AStarGrid2D) zamiast NavigationServer2D
**Dlaczego:** mapa i tak jest siatką; wynik jest deterministyczny, łatwy do testu i do zablokowania pól pod budynkami.
**Skutek:** `GridPathfinder` z wygładzaniem ścieżki i szukaniem najbliższego wolnego pola. Unikanie innych jednostek to proste rozpychanie w `World._separate`.

## D7. Grafiki w 2× i skala w manifeście
**Dlaczego:** przybliżenie kamery do 1,8× zostaje ostre; oryginały są dużo większe niż rozmiar w grze.
**Skutek:** człowiek ma ok. 112 px wysokości przy zoomie 1. Kafelki podłoża są w 1× z filtrem „nearest”, żeby zachować piksele.

## D8. GDScript, renderer Compatibility
**Dlaczego:** wystarczająca wydajność przy małej skali; zgodność z wcześniejszymi projektami Godot z materiałów; działa na słabszych kartach.
**Skutek:** C# tylko przy zmierzonej potrzebie (GDD 9.4).

## D9. Mózg i ciało dla zachowań
**Dlaczego:** decyzje (np. `CowBrain`) da się przetestować ze sztucznym ciałem, bez mapy i węzłów.
**Skutek:** ten sam wzór dla AI wrogów i towarzyszy.

## D10. Prostokąt zaznaczenia liczony od wciśnięcia do puszczenia
**Dlaczego:** w teście z prawdziwymi zdarzeniami myszy zgubione zdarzenie ruchu dawało zły prostokąt.
**Skutek:** `SelectionController._finish_left` liczy prostokąt z punktu wciśnięcia i puszczenia.

## D11. Jeden rozkaz na jednostkę zamiast komponentów i kolejki rozkazów
**Dlaczego:** GDD 9.3 proponował komponenty `Health`/`Attack`/`Targeting` i obiekty rozkazów. Przy pięciu rodzajach jednostek to więcej kodu niż korzyści.
**Skutek:** `Unit.order` (ruch, atak, budowa) i statystyki walki w `UnitDef`. Kolejkę rozkazów (Shift + PPM) dodamy, gdy będzie potrzebna; zmiana dotyczy tylko `Unit`.

## D12. Plac budowy to ten sam `Building`, z `constructed = false`
**Dlaczego:** plac zajmuje pola, można go zaznaczyć, zaatakować i naprawić tak samo jak budynek; osobna klasa powielałaby ten kod.
**Skutek:** `Building.add_work` buduje albo naprawia. Rekrutacja jest zablokowana do końca budowy (`ERR_NOT_BUILT`).

## D13. Napady opisane w pliku mapy
**Dlaczego:** każda misja może mieć inne tempo i siłę napadów bez zmian w kodzie.
**Skutek:** klucz `raids` w JSON mapy (`first`, `interval`, `sizes`, `archers_from`, `guards`, `reinforce`) czyta `EnemyDirector`.

## D14. Strzały naprowadzane, bez chybień
**Dlaczego:** chybienia wymagałyby zasad uników i osłon, których jeszcze nie ma. Lecąca strzała daje graczowi czytelną informację, kto strzela.
**Skutek:** `Arrow` leci za celem i zadaje obrażenia przy dotarciu; gdy cel zginie wcześniej, strzała znika.

## D15. Symulacja balansu osobno od testów
**Dlaczego:** wynik całej misji zależy od wielu liczb i nie jest prawdą „tak/nie”; test by się psuł przy każdej zmianie balansu.
**Skutek:** `tests/sim/balance_sim.gd` gra misję skryptem (bierny gracz albo prosta strategia) i wypisuje przebieg. Runner testów jej nie uruchamia.

## D16. Chatę łowców gracz musi zbudować
**Dlaczego:** pierwsza decyzja gry ma być prawdziwa: wydać mleko na chatę łowców, na drwala czy na krowę.
**Skutek:** mapa startuje z oborą i chatą drwali, dwoma drwalami i łuczniczką bez domu (Dobrawa nie zajmuje miejsca w żadnym budynku).

## D17. Ludzie jako papierowe lalki składane w grze (zastępuje wypalanie arkuszy z GDD 11.2)
**Dlaczego:** biblioteka ruchu 1.0 nie ma gotowych klatek, tylko wspólne pozy i osobne obrazki części ciała (średnio 21 na osobę). Wypalone arkusze miałyby 4656 klatek na każdy strój (18 animacji × 8 kierunków), czyli szacunkowo ponad 100 razy więcej miejsca. Pozy są już policzone, więc w grze nie ma kości ani IK.
**Skutek:** `tools/import_motion.py` kopiuje wybrane animacje, stroje i twarze do `assets/people/` (razem 7 MB). `MotionLibrary` czyta dane, `PersonFigure` rysuje jedną pozę. Przy eksporcie do .exe trzeba będzie dodać filtr `*.json, *.bin`, bo Godot domyślnie pomija takie pliki. Zmierzone: 100 osób zmieniających pozę w każdej klatce to ok. 2,2 ms na klatkę (RTX 4070 Laptop).

## D18. Moment trafienia pochodzi z animacji, ale liczy go symulacja
**Dlaczego:** cios ma być widoczny wtedy, kiedy znika zdrowie. Gdyby o trafieniu decydował węzeł rysujący, testy bez okna dawałyby inny wynik niż gra.
**Skutek:** `Unit` prowadzi własny licznik zamachu (`swing_time`), a `MotionLibrary.hit_time` podaje moment z danych (`strike`, `release`, `launch`). Widok tylko pokazuje ten licznik. Nowy rozkaz przerywa zamach, a kto odsunie się o ponad 0,6 pola, unika ciosu wręcz.

## D19. Jednostka i jej widok to osobne klasy
**Dlaczego:** `Unit` mieszał rozkazy z obracaniem obrazka. Teraz ludzie mają pełny ruch, a zwierzęta wciąż jeden obrazek, więc potrzebne są dwa sposoby rysowania.
**Skutek:** `UnitView` ma dwie odmiany: `PersonView` i widok zwierząt (do wersji 0.8 `PictureView`, od 0.9 `AnimalView`, zobacz D60). Wymiana widoku nie zmieniła `Unit`.

## D20. Twarz należy do osoby, strój do zawodu
**Dlaczego:** awans ma zachować imię i wygląd (GDD), a sąsiedzi nie mogą wyglądać jak klony.
**Skutek:** `face_id` jest stałe, `visual_id` to strój. Pule twarzy są w `data/faces.json` (od 0.10 zbója poznaje się po czarnym stroju, zobacz D69). `World.pick_face` bierze najpierw twarze, których nikt jeszcze nie ma.

## D21. Kroki liczone z przebytej drogi, obraz między krokami symulacji
**Dlaczego:** przy krokach liczonych czasem stopy ślizgają się po ziemi. Przy 144 Hz ruch liczony 60 razy na sekundę szarpie.
**Skutek:** faza kroku to `walked` podzielone przez drogę jednego cyklu z danych. `Unit._process` rysuje pozycję między dwoma ostatnimi krokami symulacji. Zmierzone przy 60, 144 i 240 klatkach na sekundę: każdy krok na ekranie jest równy.

## D22. Strzelanie, praca i upadek tylko w sześciu widokach
**Dlaczego:** widziane dokładnie z przodu lub z tyłu łuk i młotek chowają się za tułowiem, a leżąca postać wygląda, jakby stała.
**Skutek:** `PersonView.CORNER_ONLY`: zamiast kierunku S lub N widać najbliższy skośny.

## D23. Balans sprawdzany na wielu grach, nie na jednej
**Dlaczego:** opis balansu w wersji 0.2 opierał się na jednej grze i był zbyt optymistyczny. Wynik zależy od liczb losowych.
**Skutek:** `balance_sim.gd --runs=16 --seed=1000` gra wiele razy i podaje podsumowanie. Prosty skrypt wygrał 17 z 64 gier w 0.2 i 20 z 64 w 0.3.

## D24. Trasy liczone szybciej i rozłożone na kroki
**Dlaczego:** jedna trasa przez całą mapę zajmowała 8,1 ms, prawie w całości na wygładzaniu. Rozkaz ataku na obóz dla 15 osób zatrzymywał obraz na 114 ms.
**Skutek:** `GridPathfinder.line_clear` czyta własną kopię zablokowanych pól bez wywoływania funkcji. Trasa trwa ok. 1,2 ms i jest taka sama jak wcześniej (porównane na 600 losowych). `World.may_search` pozwala najwyżej trzem osobom na krok szukać drogi do celu ataku lub budowy. Po zmianie najdłuższy krok w tej samej próbie to 16 ms.

## D25. Błąd skryptu w teście to niezaliczony test
**Dlaczego:** błąd skryptu przerywa funkcję testu przed sprawdzeniami, więc test wyglądał na zaliczony. Tak ukrył się błąd panelu, który po końcu misji pytał o usuniętego wroga.
**Skutek:** `tests/run_tests.gd` zbiera błędy silnika przez `Logger` i dolicza je do wyników. Koniec misji kasuje wszystkie rozkazy (`Unit.rest`), a `World.alive` przyjmuje też obiekty już usunięte.

## D26. Pasieka tylko na łące kwietnej (decyzja Tomka)
**Dlaczego:** pasieka ma stać na specjalnym terenie, a nie byle gdzie. Miejsce na miód staje się przez to czymś, o co trzeba zadbać i czego trzeba bronić.
**Skutek:** dawne „pastwiska” (znak `,` w pliku mapy) różniły się tylko szybszym odrostem trawy i gracz tego nie widział. Teraz to `Terrain.FLOWERS`, łąka kwietna z kwiatami na kafelku. `World.can_place` wymaga, żeby wszystkie pola pod pasieką były łąką, i podaje powód odmowy. Test sprawdza każde pole mapy. Inne budynki mogą stać na łące, ale zabierają kwiaty.

## D27. Kwiat na obrazku to kwiat w obliczeniach
**Dlaczego:** gracz ma ocenić miejsce na oko, bez liczenia.
**Skutek:** pole kwitnie, dopóki ma ponad 40% trawy (`GrassField.in_bloom`), i dokładnie wtedy kafelek ma kwiaty. Zaznaczona pasieka podświetla pola, z których zbiera. Z kafelków zwykłej trawy zniknęły białe kreski, które wyglądały jak kwiaty.

## D28. Awans zmienia definicję tej samej jednostki
**Dlaczego:** nowa jednostka w miejsce starej oznaczałaby przepisywanie imienia, twarzy, domu, rozkazu i zaznaczenia.
**Skutek:** `Unit.promote` podmienia `def` i strój. Reszta zostaje, razem z ranami. Przerywany jest tylko zamach starą bronią.

## D29. Sokolnik ma działać już teraz, bez mgły wojny (zastąpione przez D32)
**Dlaczego:** opis obiecywał odsłanianie mgły, której w grze nie ma. Gracz zapłaciłby 12 miodu za nic.
**Skutek:** sokolnik widzi najdalej i wzywa wolnych ludzi z okolicy (`call_radius`). Lot sokoła (`Falcon`) to klatki z jego własnej animacji, bez nowych grafik. Opisy łowcy i drwala mówią tylko o tym, co działa.

## D30. Porównanie strategii przy tej samej porze ataku
**Dlaczego:** skrypt atakował ok. 3. minuty, zanim ktokolwiek awansował, więc nie mierzył wpływu miodu.
**Skutek:** `balance_sim.gd --attack=300` trzyma ludzi w osadzie do 5. minuty. Wynik: 63 wygrane z 64 gier z miodem i bez, a poległych średnio 2,7 zamiast 5,5. Uwaga na przyszłość: misja jest łatwa, jeśli gracz nie spieszy się z atakiem.

## D31. Dwa topory z kodu biblioteki ruchu, a nie z doklejonego obrazka
**Dlaczego:** topornik ma mieć topór w lewej i w prawej ręce (decyzja Tomka). Biblioteka ruchu zna tylko jeden topór, a drugi obrazek doklejony do gotowych póz nie trzymałby się dłoni i zasłaniałby się źle.
**Skutek:** `tools/two_axes.cjs` (od 0.9 `tools/extra_gear.cjs`, zobacz D61) uruchamia kod biblioteki (`motion.js`, `render.js`) w Node i liczy pozy od nowa, z drugim toporem w lewej dłoni. Są trzy nowe ciosy: prawą, lewą (lustrzane odbicie prawego) i oboma naraz. Sprawdzian: z opcją `--plain` skrypt odtwarza oryginalne pozy z jednym toporem, zgodne co do bajtu w 2624 z 2624 przypadków.

## D32. Zwierzę jest przedmiotem, który ktoś nosi; sokolnika już nie ma (decyzja Tomka)
**Dlaczego:** sokół i wilk mają być towarzyszami kupowanymi za mleko w chacie łowców, a nie cechą jednego zawodu.
**Skutek:** `Companion` i `CompanionDef` (`data/companions/`). Zwierzę czeka przy chacie, każda osoba może je zabrać (prawy klik), odłożyć i przekazać. Jedna osoba nosi jedno zwierzę, a chata trzyma dwa (od 0.9 cztery). Zwierzę nie ma własnego zdrowia, więc nie ma drugiego paska do pilnowania; gdy opiekun padnie, zostaje na miejscu i czeka. Wilk wejdzie tą samą drogą, gdy przyjdzie paczka zwierząt.

## D33. Pułapka: trzy na łowcę, najstarsza ustępuje nowej
**Dlaczego:** bez limitu mapa zarosłaby pułapkami, a odmowa przy czwartej zmuszałaby do szukania starych.
**Skutek:** limit jest w danych (`trap_limit`). Pułapka łapie pierwszego wroga, zadaje 18 obrażeń i trzyma 4 s. Swoim ludziom i krowom nic nie robi. Nie wolno jej stawiać w brodzie. Sprawdzone w prawdziwym napadzie: w 9 z 9 partii, w których napad szedł brodem z pułapkami, ktoś się złapał.

## D34. Awans nigdy nie osłabia (decyzja Tomka)
**Dlaczego:** pierwsza wersja strzelca z bliska była słabsza od łucznika, czyli za miód dostawało się karę. Po sprawdzeniu to samo dotyczyło toporników (wolniejsza budowa i chód) i cieśli (słabszy cios).
**Skutek:** strzelec z bliska jest równy łucznikowi, a od 3 pól zadaje 10 zamiast 6 obrażeń i ma zasięg 8 zamiast 5 (`far_from`, `far_damage`). Topornik buduje jak drwal, cieśla bije jak drwal. Test porównuje każdą liczbę specjalisty z zawodem, z którego wyszedł, więc zasada obejmie też przyszłe zawody.

## D35. Porównanie wersji gra po grze
**Dlaczego:** po zmianach strategia, która nie używa niczego nowego, dała inny wynik w 5 z 64 gier. Różnica w średniej wyglądała jak przypadek.
**Skutek:** symulacja jest powtarzalna, więc obie wersje dało się porównać krok po kroku. Przyczyną był błąd: strzała do wroga, który wszedł na strzelca (ujemny odstęp), nie zadawała obrażeń. Po poprawce 64 z 64 gier są identyczne jak w 0.4, a test pilnuje ujemnego odstępu. Tak sprawdzamy odtąd każdą zmianę walki.

## D36. Droga jest osobną warstwą, a nie rodzajem terenu
**Dlaczego:** drogę buduje i usuwa gracz, a po usunięciu ma wrócić trawa albo łąka kwietna, która była tam wcześniej.
**Skutek:** `MapData.roads` leży nad terenem, a dawny teren `PATH` zniknął. Na drodze nie rośnie trawa ani kwiaty i nie stoi budynek. Droga nie kosztuje mleka, tylko pracę drwali (1,2 pracy na pole, cieśla robi to dwa razy szybciej). Rysuje ją `RoadView`: 47 kształtów z `tools/make_roads.py`, które na złączach pasują do siebie.

## D37. Przód chaty dotyka drogi; obora i pasieka nie muszą (decyzja Tomka)
**Dlaczego:** osada ma rosnąć wzdłuż dróg, ale krowy i pszczoły ich nie potrzebują.
**Skutek:** `BuildingDef.needs_road` jest w danych. Dla chaty co najmniej jedno z dwóch pól przed frontem musi być gotową drogą, sam plan nie wystarcza. Ostatniego takiego kawałka nie można usunąć. Budynki na mapie misji spełniają tę samą zasadę i pilnuje tego test.

## D38. Budynek ma dwa ustawienia, nie cztery (zmienione przez D55)
**Dlaczego:** każdy budynek jest narysowany tylko z jednej strony. Odbicie lustrzane daje drugi kierunek, ale tyłu nie da się uczciwie zrobić z rysunku przodu.
**Skutek:** `Building.front` to prawa albo lewa dolna krawędź działki. Klawisz R obraca podgląd, a podgląd sam odwraca się do drogi, jeśli jest tylko z drugiej strony. Stojący budynek też można obrócić. Drzwi (`door_point`) zawsze są z przodu, więc krowy i rekruci idą na właściwą stronę. Cztery kierunki będą możliwe, gdy pojawią się rysunki od tyłu.

## D39. Podwójne kliknięcie bierze ten sam zawód z ekranu (zmienione przez D47)
**Dlaczego:** „wszyscy drwale” to osoby, które gracz widzi. Zaznaczenie kogoś spoza ekranu mogłoby odwołać go od pracy bez wiedzy gracza.
**Skutek:** `World.same_type_in_rect` porównuje definicję, więc topornik nie liczy się jako drwal. Shift dodaje całą grupę do zaznaczenia.

## D40. Cel ataku widać na mapie i w panelu (decyzja Tomka)
**Dlaczego:** po rozkazie ataku zostawało tylko znikające kółko, więc nie było widać, kogo ludzie atakują. W tłoku klik trafiał we własną osobę, która zasłaniała wroga, i zamiast ataku wychodził marsz.
**Skutek:** wróg albo jego budynek ma czerwony znacznik pod kursorem i tak długo, jak atakuje go ktoś z zaznaczonych (`SelectionController.targets`). Panel podaje nazwę i zdrowie celu. `World.pick_enemy` pomija swoich. Cel można też wybrać lewym przyciskiem po naciśnięciu „Atakuj” (F). Klawisz A odpada, bo przesuwa kamerę.

## D41. Ludzie chodzą po drodze o 40% szybciej i sami ją wybierają (decyzja Tomka: szybciej)
**Dlaczego:** droga ma dawać coś więcej niż miejsce na chatę. Przy 40% droga z jednym zakrętem trwa tyle co skrót na ukos przez pole (1,41 raza krótszy), więc opłaca się nią iść. Przy 20% ludzie omijaliby większość dróg.
**Skutek:** liczba jest w danych (`EconomyConfig.road_speed`). Samo przyspieszenie nie wystarczało, bo trasa była liczona w odległości, a wygładzanie ścinało zakręty przez trawę. `GridPathfinder` ma teraz drugą siatkę A*, która liczy czas (droga szybciej, bród wolniej), a skrót jest brany tylko wtedy, gdy nie trwa dłużej. Zwierzęta zostały przy najkrótszej trasie: 600 losowych tras jest identycznych jak w 0.6.0. Szukanie trasy trwa średnio 0,27 ms zamiast 0,16 ms.
**Balans:** zbóje też chodzą drogą, więc pochopny atak ok. 3. minuty wygrywa 16 z 64 gier zamiast 33. Gracz, który czeka do 5. minuty, nadal wygrywa 64 z 64.

## D42. Malowana mapa to jeden obraz z siatką pól pod spodem (zastąpione przez D71)
**Dlaczego:** Tomek namalował dziesięć gotowych krain z domami, mostami i drzewami. Pocięcie ich na kafelki zepsułoby obraz, a rysowanie od nowa nie ma sensu.
**Skutek:** `tools/import_maps.py` czyta obrazy i dane z jego paczki, dzieli obraz na 112 × 112 pól i dla każdego decyduje: droga, trawa, kwiaty, goła ziemia albo niedostępne. Wynik to zwykły plik mapy, więc reszta gry nie wie, czy mapa jest z obrazu, czy z kafelków. Obraz jest powiększony cztery razy, bo wtedy ludzie pasują do namalowanych mostów. Shader (`painted_ground.gdshader`) wyostrza powiększenie, rysuje wyjedzoną trawę i kwiaty.
**Cena:** drzewa są częścią obrazu, więc nikt się za nimi nie chowa.

## D43. Na każdej mapie droga wchodzi z jednego brzegu i wychodzi drugim (decyzja Tomka)
**Dlaczego:** kraina ma być częścią świata, a nie wyspą dróg donikąd. Na części obrazów drogi kończyły się przed brzegiem albo przed pastwiskiem.
**Skutek:** skrypt domalowuje brakujące kawałki pędzlem wyciętym z drogi na tym samym obrazie, więc styl się zgadza. Test szuka na każdej mapie ciągu pól drogi od brzegu do brzegu, po którym da się przejść. Złapał jedną mapę (Wyspa Kupały), na której droga kończyła się przed mostami. Drogi z obrazu gracz nie może usunąć.

## D44. Palisada to budynki o wielkości jednego pola
**Dlaczego:** palisada ma mieć dowolny kształt i dać się rozbić w jednym miejscu.
**Skutek:** `Wall` dziedziczy po `Building`, więc plac budowy, praca, naprawa i zniszczenie działają bez nowego kodu. Gracz rysuje linię, a `World.plan_wall` rozkłada ją na części: tam, gdzie linia przecina drogę, wstawia bramę. Na namalowanych mapach końce bramy mogą oprzeć się o drzewa i skały, inaczej nie dałoby się zamknąć wąskiego przejścia. `tools/make_defences.py` tnie rysunki Tomka na cienkie paski, które ustawiają się w kolejności rysowania po linii muru.

## D45. Zbóje liczą, czy opłaca się rozbić mur
**Dlaczego:** gdyby mur był dla nich ścianą, zamknięta osada byłaby bezpieczna na zawsze. Gdyby go nie widzieli, pchaliby się w niego, choć obok jest wolne przejście.
**Skutek:** trzecia siatka A* dla zbójów: pole palisady kosztuje tyle co 24 pola marszu. Krótki mur obchodzą, zamknięty krąg rozbijają. Kto bije w mur, nie rzuca się na łucznika, którego nie może dosięgnąć.

## D46. Wieża ma dwie warstwy, a osoba na niej zostaje sobą
**Dlaczego:** ktoś na wieży ma być widoczny za balustradą, z tą samą twarzą i bronią.
**Skutek:** rysunek wieży ma tył i przód, a osoba stoi między nimi. Zasięg rośnie o 2 pola, wzrok o 3. Ciosy i strzały trafiają w wieżę. Na wieżę może wejść każdy, ale drwal nic z niej nie zrobi poza patrzeniem.
**Do decyzji Tomka:** drabina musi dotykać drogi, bo zasada „wszystkie budynki przodem do drogi” ma tylko dwa wyjątki. Wystarczy jedno pole w danych (`needs_road` w `watchtower.tres`), żeby to zmienić.

## D47. Podwójne kliknięcie bierze cały ród (decyzja Tomka, zmienia D39)
**Dlaczego:** drwal, cieśla i topornik to dla gracza jedni drwale, a łucznik, strzelec i łowca to jedni łucznicy.
**Skutek:** `Library.trade` podaje zawód, z którego ktoś wyszedł, a `World.same_trade_in_rect` po nim zaznacza. Dalej tylko z ekranu.

## D48. Awans grupy: tylu ludzi, na ilu starczy miodu (decyzja Tomka)
**Dlaczego:** klikanie po jednej osobie męczy, a odmowa całej grupie z powodu braku miodu byłaby złośliwa.
**Skutek:** `World.promote_group`; pierwsi idą ci, którzy pokonali najwięcej wrogów. Przycisk mówi z góry, ilu awansuje („2 z 4”). Pułapki dla grupy dzielą się po równo, do najbliższego łowcy.

## D49. Leczenie: 1% zdrowia na sekundę po 8 spokojnych sekundach (decyzja Tomka: troszeczkę)
**Dlaczego:** ranni mają wracać do sił między napadami, ale nie w trakcie walki.
**Skutek:** liczby są w `EconomyConfig` (`heal_after`, `heal_share`). Leczą się wszyscy, także krowy i zbóje, żeby zasada była jedna. Zadany albo otrzymany cios zaczyna odliczanie od nowa.

## D50. Idący mijają się z prawej strony
**Dlaczego:** pomiar mleka pokazał minuty, w których obora dostawała trzecią część zwykłej ilości. Dwie krowy idące dokładnie naprzeciw siebie pchały się bez końca, a dwie z jednym celem przepychały się o ten sam punkt. Ten błąd był w grze od pierwszej wersji.
**Skutek:** kto na kogoś wpada, ustępuje w prawo, a kto utknął blisko celu, uznaje, że doszedł (`World._make_way`). Mleka jest teraz co minutę 80–110 na każdej mapie. Bez poprawki dwa nowe testy nie przechodzą.

## D51. Prosta skraca najwyżej 32 pola trasy
**Dlaczego:** na dużej, krętej mapie wygładzanie sprawdzało z każdego punktu wszystkie proste aż do końca trasy i jedno szukanie trwało 6 ms.
**Skutek:** `GridPathfinder.LINE_REACH`. Trasy na wszystkich mapach są tak samo długie jak przedtem, a najdłuższe szukanie trwa 3 ms.

## D52. Artefakt to rzecz na ziemi, którą ludzie biorą sami (decyzja Tomka)
**Dlaczego:** gracz ma się cieszyć znaleziskiem, a nie pilnować, kto po nie pójdzie.
**Skutek:** `ItemDef` to dane (zawody, moc, liczby efektu), a `Item` to węzeł, który leży albo należy do osoby. „Lepszy” znaczy większa moc (1–3). Po jeden artefakt idzie jedna osoba, ta, której da najwięcej. Nikt nie idzie, gdy w pobliżu jest wróg. Rozkaz gracza wygrywa zawsze: kto szedł z własnej woli po rzecz, po którą gracz wysłał kogoś innego, zawraca. Bez tej zasady drwal zabierał sokoła sprzed nosa wybranej łuczniczce; pokazało to demo z myszą.
**Zwierzęta:** same idą tylko do rodu łuczników (`CompanionDef.trades`), bo sokół najwięcej daje komuś, kto strzela z daleka.

## D53. Liczby artefaktów są z pomiarów, nie z paczki
**Dlaczego:** z liczbami z paczki Topór Peruna był w walce słabszy od Dębowego Rozłupca, a Łuk Cichej Łani czasem gorszy niż zwykły łuk. Silniejszy artefakt musi być naprawdę lepszy, skoro ludzie sami go wybierają.
**Skutek:** trzy zmiany: Kruczy Łuk spowalnia co trzecią strzałą o 40% (było: co czwartą, 30%), Łuk Cichej Łani po 2 s bez ruchu strzela też o 30% mocniej (było: tylko dalej), Topór Peruna uderza piorunem co 8 s z siłą 200% (było: co 18 s, 60%). Trzech toporników przeciw ośmiu zbójom wygrywa 0% walk bez artefaktu, 20% z Rozłupcem i 100% z Toporem Peruna. Pilnuje tego test. Na wynik całych gier artefakty nie wpływają: 119 wygranych na 120 z nimi i tyle samo bez nich.

## D54. Drwale naprawiają bez rozkazu i wracają na miejsce (decyzja Tomka)
**Dlaczego:** klikanie w każdy nadgryziony budynek męczy.
**Skutek:** „drobna sprawa” (`Unit.is_on_errand`) to budowa albo podnoszenie z własnej woli. Zaczyna ją tylko ktoś bez rozkazu, przerywa ją każdy rozkaz i każdy wróg, a po niej osoba wraca tam, gdzie stała. Zasięg to 12 pól (`EconomyConfig.notice_damage`).
**Błąd przy okazji:** naprawa zaokrąglała każdy krok w górę do 1 punktu, więc cieśla naprawiał tak samo szybko jak drwal. Teraz naprawia dwa razy szybciej, tak jak miał od początku.

## D55. Budynek ma cztery strony (decyzja Tomka, zmienia D38)
**Dlaczego:** droga ma móc dojść z każdej strony.
**Skutek:** `BuildingDef.Front` ma cztery wartości. Obora, chata drwali i chata łowców mają cztery osobne rysunki (D58). Wieża ma jeden rysunek: od tyłu to połowa bez drabiny i jej odbicie (`tools/make_backs.py`). Pasieka nie potrzebuje drogi, więc wystarcza jej odbicie lustrzane. Strzałka pokazuje wejście, bo od tyłu nie widać drzwi.

## D56. Czytelność: droga jasna, przeszkoda ciemna (sposób wykonania zastąpiony przez D71)
**Dlaczego:** na malowanych mapach droga, trawa i krzaki miały podobną jasność, więc nie było widać, którędy da się iść.
**Skutek:** import map ma dwa nowe kroki. `readable()` daje drogom jeden jasny kolor i ciemny brzeg, a miejsca nie do przejścia przyciemnia i odbarwia. `crisp()` powiększa obraz dwa razy i wyostrza krawędzie. Decyduje o tym ta sama siatka pól, po której chodzą ludzie, więc obraz nie kłamie.

## D57. Jedna skala i jeden grunt dla ludzi, budynków i mapy
**Dlaczego:** ludzie byli za duzi przy budynkach, a budynki wyglądały jak naklejone na mapę.
**Skutek:** ludzie są o 16% mniejsi, budynki o 20% większe. Trawa u stóp budynku bierze kolor z mapy pod nim (`building.gdshader`), ziemia wokół jest wydeptana, a cień pada na grunt. Z podłoża zniknęło sztuczne ziarno.

## D58. Domy z paczki Zabudowa: cztery widoki, trzy etapy budowy, zgliszcza
**Dlaczego:** paczka Tomka ma pięć budynków namalowanych z czterech stron i wspólny plac budowy. Wcześniej tyły były sklejone z rysunków od przodu, a plac budowy był obciętym domem.
**Skutek:** `tools/import_buildings.py` bierze oborę, chatę drwali i chatę łowców. Kolejność widoków w paczce (SE, SW, NW, NE) jest taka sama jak w `BuildingDef.Front`, a wszystkie rysunki stoją na jednym punkcie, więc jedna skala pasuje do każdej działki 2 × 2. Budynek, który ma pliki `*_se`, `*_sw`, `*_nw`, `*_ne`, używa ich bez odbijania. Budowa pokazuje fundament, zrąb i więźbę (`BuildingDef.sites`), a po zniszczeniu zostają na 40 sekund zgliszcza (`BuildingDef.ruins`), po których można chodzić i na których można od razu budować. Etapy i zgliszcza mają w paczce jeden widok, więc dla dwóch stron są odbite. Obok obory na każdej mapie stoją studnia, maselnica i poidło jako ozdoba.
**Czeka:** chata wojów i chram (nie ma jeszcze ich zasad), wieża i pasieka od czterech stron (nie ma ich w paczce).

## D59. Kliknięcie trafia w rysunek, a nie w prostokąt
**Dlaczego:** nowe domy mają wysokie, skośne dachy. Pusty róg prostokąta jednej chaty zasłaniał oborę stojącą obok i kliknięcie w oborę zaznaczało chatę.
**Skutek:** `Building.covers()` sprawdza, czy w tym miejscu rysunek nie jest przezroczysty, z zapasem 6 pikseli. Ludzie zostają przy prostokącie, bo w małą postać trudniej trafić.

## D60. Zwierzęta to gotowe klatki w 256 kolorach, a nie pozy
**Dlaczego:** paczki Stado i Wilk mają inny układ niż biblioteka ludzi: gotowe klatki w ośmiu kierunkach, razem ok. 200 MB. Wczytane wprost zajęłyby na karcie graficznej wiele razy więcej.
**Skutek:** `tools/import_animals.py` przycina klatki i zapisuje je jako numery kolorów, spakowane zstd: 25 MB na dziewięć krów, wilka i psa. `AnimalLibrary` rozpakowuje zwierzęta w tle, na innych wątkach, `AnimalFigure` rysuje jedną klatkę. Krowy różnią się wyglądem, a ruszają się tak samo, więc mają wspólną listę ruchów.
**Pies:** w paczce go nie ma. `tools/render_dog.cjs` rysuje go programem z paczki wilka, z inną sierścią, uszami, ogonem i obrożą, według obrazka psa pasterskiego z zestawu grafik. Można go podmienić, gdy powstanie osobna paczka.

## D61. Chata wojów: dwa zawody i cztery awanse (decyzja Tomka)
**Dlaczego:** woj z mieczem i włócznik mają dawać inne wybory niż drwale i łucznicy: atak, obronę albo dystans.
**Skutek:** woj awansuje na miecznika (wielki miecz, szeroki cios trafia jeszcze dwóch) albo tarczownika (40% mniej obrażeń, tarczą ogłusza), a włócznik na oszczepnika (rzuca z 4,5 pola, z bliska kłuje) albo strażnika (tarcza i włócznia, 30% mniej obrażeń). Biblioteka ruchu nie zna wielkiego miecza, oszczepu ani miecza bez tarczy, więc `tools/extra_gear.cjs` liczy te pozy jej własnym kodem. Sprawdzian z opcją `--plain`: 9456 z 9456 porównanych póz zgodnych co do bajtu.
**Zmiana względem GDD:** pierwsza propozycja miała tarczownika i włócznika jako awanse woja. Teraz włócznik jest osobnym zawodem z własnymi awansami.

## D62. Pastuszek nie walczy, tylko opiekuje się stadem (decyzja Tomka)
**Dlaczego:** ekonomia ma mieć swojego człowieka, a krowy zbójów i dzikie zwierzęta mają być powodem do wypraw.
**Skutek:** krowy do 5 pól od pastuszka pasą się dwa razy szybciej; kilku pastuszków się nie sumuje. Z owczarkiem opieka sięga 8 pól, a krowy chodzą o 30% szybciej. Prawy przycisk na krowie zbójów, dzikiej krowie albo wilku wysyła pastuszka, żeby ją przywołał. Krowa potrzebuje wolnego miejsca w oborze, bo inaczej limit czterech miejsc straciłby sens. Zwierzęta na mapach ustawia `tools/place_animals.py` według reguł: dwie krowy przy obozie, trzy dzikie i wilk (w Wilczych Jarach dwa).
**Pomiar:** wioska, która atakuje od razu, zbiera z pastuszkiem 122 mleka na minutę zamiast 82 i wygrywa 77 z 88 gier zamiast 57.

## D63. Brama ma trzy ustawienia (decyzja Tomka)
**Skutek:** automatyczna, zawsze otwarta, zawsze zamknięta (`Wall.Mode`). Otwarta przepuszcza też zbójów, a szukanie drogi traktuje ją jak zwykłe pole. Zamknięta zatrzymuje także swoich.

## D64. 72 głowy złożone z osobnych twarzy, włosów i bród
**Dlaczego:** ludzie z jednego zawodu mieli tylko kilka twarzy z biblioteki ruchu.
**Skutek:** `tools/heads.py` składa głowy z paczki: 24 według zestawów autora, 48 według tabeli w skrypcie, każda z inną fryzurą. Twarz z przepaską wieszcza nie trafia do wioski i czeka na chram, więc losowanych jest 71. Zbóje zostają przy starych głowach (czerwone czapki, zielone kaptury), żeby było ich widać z daleka.
**Ograniczenie:** paczka pokazuje głowy z przodu. Tył głowy powstaje z odbitych włosów tej samej fryzury.

## D65. Przeniesiony budynek staje w połowie gotowy (decyzja Tomka: ma się dać przenosić)
**Dlaczego:** darmowe i natychmiastowe przenosiny byłyby sztuczką w walce: chata uciekałaby przed napadem albo zjawiała się przy obozie.
**Skutek:** przeniesienie nic nie kosztuje, ale budynek trzeba dokończyć (do dwóch wolnych drwali przychodzi samych) i do tego czasu nikogo nie szkoli. Mieszkańcy, zwierzęta, kolejka i flaga zostają, a uszkodzenia się nie naprawiają. Studnia, maselnica i poidło przenoszą się od razu, bo są ozdobą. Palisady się nie przenosi, tylko rozbiera.

## D66. Zburzenie oddaje połowę mleka
**Dlaczego:** zwrot całości zachęcałby do burzenia po każdym szkoleniu, a zero karałoby za pomyłkę.
**Skutek:** `World.demolish` oddaje połowę ceny razy zdrowie budynku, cały plac budowy i pełną cenę ludzi w szkoleniu. Ludzie zburzonej chaty żyją dalej. Przycisk trzeba nacisnąć dwa razy w ciągu 4 sekund. „Usuń drogę” działa po narysowanej linii: zaczęta na drodze bierze same drogi (brama zostaje), zaczęta na palisadzie bierze palisadę. Starej drogi z obrazu mapy nie da się usunąć, a ostatni kawałek przed chatą musi zostać.

## D67. Awans przerywa zamach
**Dlaczego:** losowe gry znalazły błąd: kto awansował w trakcie ciosu, dalej grał ruch starej broni, a nowa takiego nie ma. Obrazki postaci się rozsypywały.
**Skutek:** `Unit.promote` kończy zamach, a `PersonFigure` w razie braku ruchu pokazuje spokojną postawę. Pilnuje tego test, który bez poprawki nie przechodzi.

## D68. Pięćdziesiąt gotowych postaci (decyzja Tomka)
**Dlaczego:** losowanie twarzy, włosów i brody dawało czasem dziwne połączenia. Postacie mają być ładne, pasować do zawodu i mieć imiona.
**Skutek:** `data/characters.json` ma po dziesięć osób dla każdego z pięciu pierwszych zawodów: imię, twarz, fryzura, broda, nakrycie głowy, budowa ciała. Kto się rekrutuje, jest jedną z nich, dopóki jakaś zostaje; potem gra losuje jak dawniej. Brody z paczki pasują do jednego kształtu żuchwy, więc `tools/beards.py` dopasowuje je według ręcznie ustawionych punktów.

## D69. Zawód poznaje się po stroju i sylwetce, a wroga po czerni (decyzja Tomka)
**Dlaczego:** z daleka drwal, łucznik i zbój wyglądali podobnie.
**Skutek:** `tools/clothes.py` kroi i farbuje stroje: drwale są szerocy i noszą skórzane fartuchy, łucznicy szczupli i zieloni, wojowie czerwoni, włócznicy niebiescy, pastuszkowie w białej wełnie. Strój wroga robi shader: każde ubranie zbója staje się prawie czarne, a pod nogami ma czerwony pierścień. Dzięki temu każda przyszła wroga postać jest od razu „czarna”, bez nowych obrazków.

## D70. Cała gra jest rysunkiem tuszem (decyzja Tomka, zastępuje „Storybook Pixel Art”; od 0.14 zastąpiona przez D105)
**Dlaczego:** ludzie, zwierzęta, domy i mapy pochodziły z różnych paczek i nie pasowały do siebie. Tomek wybrał z trzech próbek styl C: płaskie kolory, ciemny kontur, mało cienia.
**Skutek:** `tools/ink.py` zamienia malowany obrazek w rysunek (plamy, kilka stopni światła, wspólna paleta, cienkie linie, kontur), a `tools/draw_world.py` przepuszcza przez niego wszystkie obrazki z `art_src/`. Oryginały zostają, więc zmiana stylu to jedno uruchomienie skryptu, a nowy obrazek od razu pasuje do reszty.
**Kontur ludzi:** postać składa się z ok. 21 kawałków, więc kontur wokół każdego pociąłby ciało. Kanał alfa obrazka niesie dwie informacje: ile punktu zajmuje rysunek i jak daleko jest do jego brzegu. `PersonFigure` rysuje najpierw obrysy wszystkich części, potem same części. Kontur obiega całą osobę w każdej pozie.
**Cena:** każda osoba jest rysowana dwa razy, więc 100 osób w ciągłym ruchu to 5 ms na klatkę zamiast 2,2 ms. Cała klatka na dużej mapie z 33 osobami trwa 1,5–2,7 ms (RTX 4070 Laptop).

## D71. Mapy cztery razy większe i rysowane przez grę (decyzja Tomka)
**Dlaczego:** mapy były za małe, a powiększony obraz byłby jeszcze bardziej rozmyty. Obraz 12 288 × 8192 na mapę zająłby też setki megabajtów.
**Skutek:** mapa ma 224 × 224 pola i jest tylko planem: jeden znak na pole. `tools/make_maps.py` układa ją z pastwisk i dróg Tomka oraz kształtów wody, skał, pól i miejsc odrysowanych ręcznie z jego obrazów, a potem dodaje postrzępione brzegi, lasy, łąki, obozy i zwierzęta. Ten sam plan daje zawsze tę samą mapę. `land.gdshader` rysuje ziemię z odległości do brzegu, drogi i skały, więc jest ostra przy każdym przybliżeniu. Drzewa i skały są osobnymi obrazkami, więc można za nimi stanąć.
**Zmierzone:** wczytanie mapy 0,3–0,5 s, krok gry 0,4–0,5 ms, najdłuższa trasa do 2 ms. Przejść się da po 53–85% pól.
**Co się zmieniło względem obrazów:** zniknęło kilka szczegółów (wiatrak, latarnia, schody w klifach), a brody stały się mostami, po których chodzi się tak szybko jak po drodze. Stare drogi można teraz usuwać, bo nie są już częścią obrazu.

## D72. Minimapa
**Dlaczego:** na mapie cztery razy większej łatwo zgubić własną wioskę.
**Skutek:** `scripts/ui/minimap.gd` pokazuje mały obraz mapy, kropki i ramkę kamery; kliknięcie przenosi widok, a napadnięte miejsce miga. Ten sam mały obraz jest w menu. Robi go sama gra (`scripts/debug/map_pictures.gd`), więc zawsze zgadza się z mapą; po zmianie mapy trzeba go zrobić jeszcze raz.

## D73. Kto szturmuje obóz, ten się broni
**Dlaczego:** pomiar na dużych mapach: siedem osób z rozkazem „atakuj obóz” ginęło bez jednego zabitego zbója, bo biły w dom i nie odpowiadały strażnikom. Na małych mapach ukrywał to przypadek.
**Skutek:** gdy ktoś z szturmujących oberwie, wszyscy szturmujący w pobliżu ruszają na napastnika, a gdy wrogów w zasięgu wzroku już nie ma, wracają do budynku (`Unit._defend_the_storm`). Nowy rozkaz gracza to kasuje. Ta sama siódemka wygrała potem na wszystkich sześciu sprawdzonych mapach i straciła od 0 do 2 osób.

## D74. Dwa zawody w każdym domu, nowe nazwy budynków (decyzja Tomka)
**Dlaczego:** w oborze mieszkał pastuszek razem z krowami, a w chatach drwali i łowców po jednym zawodzie. Tomek chciał po dwa zawody w każdym domu, a nazwy miały do tego pasować.
**Skutek:** Leśna chata (drwal, zielarka), Zagroda (łucznik, pastuszek), Chata wojów bez zmian, Chram (żerca, gęślarz), a obora tylko dla krów. Identyfikatory w danych zostały stare (`woodcutters_hut`, `hunters_hut`), żeby nie zmieniać map i testów bez potrzeby.
**Cena:** pastuszek wymaga teraz zagrody (60 mleka), więc przychodzi później niż w 0.10.

## D75. Pomocnicy to osobny rodzaj ludzi
**Dlaczego:** zielarka i gęślarz w grupie z rozkazem ataku szli prosto na wroga i ginęli pierwsi.
**Skutek:** klasa `Helper` ma własny rozkaz „idź za”: trzyma się 2,4 pola za najbliższym walczącym, najpierw za tym, kto bije wręcz. Gdy przywódca padnie, wybiera następnego. Sama zielarka, bez wojska, może zaatakować.

## D76. Leczenie jest słabe, pieśni się nie sumują, klątwa działa na grupę
**Dlaczego:** gra była już łatwa dla cierpliwego gracza, a silne leczenie od pierwszej minuty zabrałoby walce sens. Dziesięciu gęślarzy nie może zastąpić wojska.
**Skutek:** zielarka oddaje 6 zdrowia co 4 s, dużo mniej, niż zadaje jeden zbój. Z kilku pieśni liczy się najlepsza. Klątwa trafia wszystkich wrogów, którzy stoją razem, bo wiedźma leczy słabiej niż uzdrowicielka i musi mieć coś w zamian.

## D77. Piorun uderza w miejsce, a nie w osobę
**Dlaczego:** żerca ma być świetny na budynki i grupy, a nie pewną śmiercią dla każdego, kogo wskaże.
**Skutek:** piorun spada tam, gdzie cel stał w chwili rzutu, na wszystkich wrogów w kręgu. Swoich nie rani, bo w ścisku gracz nie mógłby go używać. Wołchw ma mocny środek, płanetnik szerszy krąg i dwa następne pioruny, które spadają także wtedy, gdy on już poszedł dalej.

## D78. Obóz zbójów za palisadą (decyzja Tomka: więcej celów dla żercy)
**Dlaczego:** wroga wioska ma przyjść później, a żerca potrzebował budynków do burzenia.
**Skutek:** `tools/fortify_camps.py` stawia na każdej mapie krąg palisady, bramę przy każdej drodze i dwie wieże z łucznikami. Skrypt można uruchamiać wiele razy i zawsze wychodzi to samo. Ścieżki rozróżniają teraz mury wioski i mury zbójów, a wyszukiwanie dla szturmujących (`STORMER`) może przejść przez obcy mur za odpowiednią cenę.
**Zmierzone:** z czterema strażnikami jak w 0.10 ośmiu zwykłych ludzi nie miało szans, a ośmiu specjalistów wygrywało zawsze. Zostało trzech strażników, bo doszło dwóch łuczników na wieżach.

## D79. Kto szturmuje mur, ten go kończy
**Dlaczego:** dwie wieże strzelały na zmianę i ludzie biegali od jednej do drugiej, nie burząc żadnej.
**Skutek:** łucznik na wieży nie przerywa wyłamywania muru ani burzenia innej wieży. Napastnik na ziemi nadal przerywa, o ile nie stoi za murem. Bez rozkazu nikt nie zaczyna szturmu, nawet gdy widzi zbójów za palisadą.

## D80. Wojsko dochodzi razem
**Dlaczego:** próbne gry na Złotych Łanach (134 pola do obozu) przegrywały nawet z ośmioma specjalistami, choć ta sama grupa postawiona pod bramą wygrywała. Szybsi dochodzili pierwsi i ginęli po kolei.
**Skutek:** `March` porównuje, ile kto ma jeszcze do celu, i zwalnia tych z przodu, najwyżej do 45% ich prędkości. Kończy się 10 pól przed celem, po pierwszym trafieniu albo z nowym rozkazem. Ta sama armia wygrywa tam teraz 4 gry z 4.
**Szybkość:** kto idzie do budynku, szuka drogi co 0,6 s dopiero blisko, a z daleka co 3 s. Krok gry z marszem 30 osób przez mapę trwa dzięki temu 1,6 ms zamiast 3,3 ms.

## D81. Wyniki próbnych gier po zmianach w 0.11
**Zmierzone:** 10 sposobów gry po 44 gry (4 na każdej z 11 map). Pośpieszny atak drwalami i łucznikami wygrywa 1 z 44 (w 0.10: 39), z chatą wojów 23, z pasieką i awansami 21. Kto przygotuje się do piątej minuty albo zacznie od pastuszka, wygrywa 41–44 z 44. Najlepiej idzie wojom i łucznikom po awansach: 44 z 44 i średnio 5,5 straconych ludzi i krów.
**Wniosek:** gra przestała być łatwa dla pośpiesznych, a każdą mapę da się wygrać. Najtrudniejsze są Złote Łany, bo obóz jest daleko, a wieś zostaje pusta. Uzdrowicielki i chram nie wygrywają same, tylko zastępują część wojska.
**Decyzja Tomka (2026-12-26):** ta trudność zostaje.
**Ograniczenie:** gra skrypt, a nie człowiek. Nie celuje piorunami, nie stawia palisad i nie wycofuje rannych.

## D82. Świat nie zna „gracza”, tylko strony
**Dlaczego:** w 0.11 pytanie „czy to nasze?” znaczyło w stu miejscach „czy właściciel to 0”. Drugiej wioski nie dało się dodać bez wyjątków.
**Skutek:** strony to gracz (0), zbóje (1), dzikie zwierzęta (2) i trzy dalsze wioski (3–5). Każda wioska ma klasę `Village`: zapasy, straty, drużynę i barwę. `World.me` mówi tylko, na co patrzy ten ekran. `MatchSetup` opisuje grę (mapa, wioski, poziomy, drużyny, zbóje, mgła) i jest ten sam w menu, w zapisie i w sieci. Misje korzystają z tych samych zasad co potyczki.

## D83. Wszystkie kliknięcia przechodzą przez jedno biurko
**Dlaczego:** gra w sieci, komputerowy gracz i zapis potrzebują tego samego: rozkazu jako danych, a nie jako kliknięcia w interfejsie.
**Skutek:** `OrderDesk.give(nazwa, argumenty)` zamienia ludzi i domy na numery, a potem wykonuje rozkaz od razu albo oddaje go sieci. Rozkaz dla cudzych ludzi nie działa. Próby znalazły dwa przyciski („Zburz” i „Zdejmij flagę”), które omijały biurko; oba są poprawione.

## D84. Komputerowy gracz gra według tych samych zasad
**Dlaczego:** przeciwnik, który dostaje mleko za darmo, szybko przestaje być ciekawy.
**Skutek:** `VillageMind` wydaje te same rozkazy co człowiek i płaci te same ceny. Co 0,7–3,5 sekundy (zależnie od poziomu) kupuje pierwszą brakującą rzecz z listy życzeń, szuka działki i drogi, awansuje ludzi, przywołuje dzikie krowy, broni wsi i wysyła wojsko, gdy jest silniejszy od celu. Poziomy (łatwy, zwykły, trudny) różnią się tempem myślenia, wielkością wsi i odwagą, a nie zasadami.
**Zmierzone:** gry komputerów ze sobą: wyższy poziom wygrał wszystkie 6 gier mieszanych, a 12 gier równych skończyło się 6 : 4 i dwoma remisami po limicie czasu.
**Przewaga komputera, o której mówimy wprost:** zna całą mapę, także we mgle, i o niczym nie zapomina.

## D85. Krok gry 1/30 sekundy zamiast 1/60
**Dlaczego:** cztery trudne wioski to do 184 ludzi i kilkadziesiąt krów. Rzadszy krok daje dwa razy więcej czasu na obliczenia, a widok i tak dopowiada ruch między krokami.
**Skutek:** `World.STEP = 1/30`, ruch na ekranie jest płynny, bo `World.step_fraction()` mówi, jaka część kroku minęła. Szybsza gra (klawisze + i −, do czterech razy) to więcej takich samych kroków, więc wynik gry nie zależy od tempa.
**Znaleziony błąd:** po tej zmianie Złote Łany zrobiły się trudniejsze (19 wygranych na 24 zamiast 24). Każdy cios czekał na pełny krok i reszta czasu przepadała: topornik bił o 5% rzadziej, woj o 3%, a łucznicy tak samo jak dotąd. Teraz resztka kroku przechodzi na następny cios (`Unit._start_swing`), liczba ciosów nie zależy od długości kroku, a Złote Łany wracają do 23 wygranych na 24.

## D86. Migawka zamiast ręcznego zapisywania pól
**Dlaczego:** jednostki, domy i zwierzęta mają razem ponad dwieście zmiennych. Lista pisana ręcznie zestarzałaby się przy pierwszej nowej mechanice.
**Skutek:** `Snapshot` czyta zmienne skryptów i zapisuje je jako zwykłe dane, a wskazania na inne obiekty jako numery. Pomija tylko to, co należy do obrazu (lista `SKIP`). Ta sama migawka służy do zapisu gry i do naprawy gry w sieci. Test zapisuje grę w środku bitwy, wczytuje ją i sprawdza, że obie toczą się dalej tak samo.

## D87. Gra w sieci: wspólne tury, a nie przesyłanie świata
**Dlaczego:** pełny stan czterech wiosek co chwilę to dużo danych, a rozkaz to nazwa i kilka liczb.
**Skutek:** każdy komputer liczy całą grę sam. `NetGame` dzieli czas na tury po trzy kroki (0,1 s). Gospodarz zbiera rozkazy, układa je w jednej kolejności i rozsyła, a wszyscy wykonują je w tej samej turze. Warunek: gra musi liczyć się wszędzie tak samo, więc wszystkie losy pochodzą z jednego generatora świata.
**Zabezpieczenie:** co 10 tur komputery porównują odcisk świata (`World.fingerprint()`). Gdy się różni, gospodarz wysyła migawkę i gra toczy się dalej. Odciski od razu znalazły prawdziwy błąd: wilk losował miejsce z generatora poza światem.
**Gdy ktoś odchodzi:** jego wioskę przejmuje komputer. Gdy zniknie gospodarz, pozostali grają dalej u siebie, każdy z komputerami.

## D88. Tylko sieć lokalna albo znany adres IP
**Dlaczego:** gra przez internet bez ustawiania routera wymaga serwera pośredniczącego. To koszt i cudze dane, a gra jest projektem do portfolio.
**Skutek:** `LanBeacon` co chwilę ogłasza otwartą grę w sieci lokalnej (UDP 24691), a gracz widzi ją na liście. Można też wpisać adres. Sama gra idzie przez port 24690. Wersje gry muszą być takie same.
**Ograniczenie:** sprawdzone do trzech okien na jednym komputerze, a nie na dwóch prawdziwych komputerach.

## D89. Mgła wojny to pergamin i tylko widok
**Dlaczego:** czarna mgła nie pasuje do rysunku tuszem. Nieodkryta mapa wygląda jak pusta karta z poszarpanym brzegiem, a miejsce, na które nikt nie patrzy, jest zakreskowane.
**Skutek:** `FogOfWar` liczy dwie małe tekstury (widziane teraz, widziane kiedyś), a shader je rysuje. Mgła niczego nie zmienia w zasadach gry, więc nie rozjeżdża gry w sieci. Sojusznicy widzą razem. Misje zostają z odkrytą mapą, bo ich trudność została uzgodniona bez mgły.

## D90. Dźwięki i muzyka z obliczeń
**Dlaczego:** żadna paczka nie miała dźwięków, a cudze nagrania to licencje do pilnowania.
**Skutek:** `tools/make_sounds.py` liczy 23 rodzaje dźwięków i trzy pieśni (razem 45 plików): struny szarpane jak w gęślach, piszczałka, bęben. `SoundBoard` słucha zdarzeń świata, więc logika gry nie wie o dźwięku. Gdy blisko kamery trwa walka, spokojna pieśń przechodzi w wojenną.
**Ograniczenie:** strojenie, głośność i widmo są zmierzone, ale nikt jeszcze nie ocenił ich uchem.

## D91. Zapis gry w dwóch miejscach
**Dlaczego:** duża potyczka trwa kwadrans i dłużej, a zamknięcie okna nie może jej kasować.
**Skutek:** F5 i F9 to szybki zapis, a drugi zapis gra robi sama co trzy minuty i przy wyjściu. Menu pokazuje oba. Plik ma numer wersji i gra nie wczytuje zapisu z innej wersji, bo dane jednostek mogły się zmienić.

## D92. Natarcie zamiast samego marszu
**Dlaczego:** armia wysłana zwykłym rozkazem ruchu idzie i nie odpowiada na strzały. Z drugą wioską na mapie to codzienność.
**Skutek:** F i lewy przycisk na ziemi (albo Ctrl i prawy) to natarcie: ludzie idą razem, biją każdego wroga po drodze i ruszają dalej, a na miejscu palą domy. Zwykły ruch został bez zmian, żeby dało się uciec.

## D93. Jedna rada naraz
**Dlaczego:** gra ma już kilkanaście budynków i dwadzieścia cztery zawody, a nikt nie czyta instrukcji.
**Skutek:** `Advisor` mówi jednym zdaniem, czego wsi teraz najbardziej brakuje: krów, pasieki, chaty, wojska albo obrony przed napadem. Patrzy na stan wsi, a nie na listę kroków, więc po stracie stada wraca do krów. Wyłącza się ją w menu gry.

## D94. Wyniki prób w 0.12
**Misje:** te same strategie i mapy co w 0.11, po 44 gry: 0, 3, 21, 31, 44, 42, 39, 43, 42 i 44 wygrane (w 0.11: 0, 1, 21, 23, 44, 42, 41, 44, 42, 43). Trudność została, tak jak chciał Tomek. Bezpośrednie porównanie obu wersji na Złotych Łanach: 23–24 i 23 wygrane na 24.
**Uwaga o skrypcie:** wiersz „z chramem” długo niczego nie mierzył, bo skrypt nigdy nie uzbierał 100 mleka. Wyszło to na jaw, gdy dwa wiersze tabeli miały identyczne liczby. Teraz skrypt na chram oszczędza.
**Potyczki:** wyższy poziom komputera wygrał wszystkie 6 gier mieszanych, a równe gry kończą się różnie. Jeden krok gry dwóch wiosek trwa średnio 1 ms.
**Program:** 283 testy, 16 losowych gier w prawdziwym programie z zapisywaniem i wczytywaniem w trakcie, 23 dema z prawdziwą myszą i klawiaturą, trzy okna w sieci przez minutę bez rozjazdu.
**Szybkość:** cztery wioski, mgła i około 130 ludzi i krów to 3–10 ms na klatkę.
**Czego nie wiemy:** jak grają w to ludzie, jak brzmi muzyka i jak zachowa się prawdziwa sieć.

## D95. Oprawa osobno od gry
**Dlaczego:** Tomek chciał ładniejszej gry. Dym, ptaki i pory dnia nie mogą jednak zmienić wyniku bitwy ani rozjechać gry w sieci.
**Skutek:** wszystko, co tylko cieszy oko, siedzi w `scripts/scenery/` pod jednym węzłem `Scenery`. Czyta świat, niczego w nim nie zmienia i nie rzuca kośćmi świata. Świat o nim nie wie, więc testy i symulacje działają bez niego. Test gra tę samą wojnę z oprawą i bez i porównuje odciski światów.

## D96. Dzień i noc są tylko widokiem
**Dlaczego:** światło najtaniej zmienia nastrój całej mapy. Noc, w której gorzej widać, byłaby nową zasadą, a mapy mają być czytelne.
**Skutek:** doba trwa 10 minut gry. `Daylight` miesza barwę światła, długość i siłę cieni oraz blask lamp z tabeli godzin. Noc jest niebieska, ale nigdy ciemna (pilnuje tego test). Mokradła i Wyspa Kupały mają swoją stałą porę, bo ich kolory są namalowane na wieczór. Pory dnia można wyłączyć w menu gry.

## D97. Cień domu liczony z obrazka
**Dlaczego:** pochylona kopia obrazka działa dla drzewa, które stoi na jednym punkcie. Cień domu odklejał się od ścian.
**Skutek:** dom to dwie ściany na przednich krawędziach działki. `house_shade.gdshader` dla każdego punktu ziemi szuka punktu obrazka, który stoi między nim a słońcem. Cień wychodzi spod ściany i chodzi za słońcem.

## D98. Punkty lamp i dachów w danych
**Dlaczego:** śnieg, dym, ogień i światło w oknach muszą trafiać w obrazek każdego z domów, w każdą z czterech stron.
**Skutek:** `data/roofs.json` ma rogi połaci dachu, a `data/lights.json` punkty okien, drzwi, świec i ognia. Nowy dom wymaga kilku liczb, a nie nowego kodu. Test sprawdza, że każdy dom je ma i że leżą w jego obrazku.

## D99. Rzeźbione deski zamiast ramek z kodu
**Dlaczego:** płaskie brązowe prostokąty były najsłabszą częścią obrazu.
**Skutek:** `tools/draw_ui.py` rysuje ramy, przyciski, haft, wskaźniki, ikony i znak SLAVA, a `Carving` składa z nich motyw. Na belkach są rozety sześciopłatkowe i wilcze zęby, czyli zwykła ciesielska ornamentyka. Swarzyc i kołowrotów nie używamy, bo dziś znaczą coś innego.
**Czcionka:** w 0.13.0 została domyślna z Godota, a nagłówki zmieniła dopiero decyzja D103.

## D100. Za menu żyje prawdziwa wioska
**Dlaczego:** pierwszy ekran ma od razu pokazać, czym jest gra.
**Skutek:** `TitleScene` wczytuje zapis (`data/title_village.state`, 27 kB) i puszcza go dalej z dwoma komputerami, o zachodzie słońca. Start menu trwa ułamek sekundy.
**Ryzyko:** zapis pasuje tylko do swojej wersji danych. Pilnuje tego test, a `scripts/debug/title_village.gd` robi nowy w kilka sekund.

## D101. Najpierw pomiar, potem przyspieszanie
**Pomiar:** oprawa dokładała około 3 ms na klatkę w późnej potyczce. Po wyłączaniu części po kolei okazało się, że 2 ms bierze sam dym, bo każdy kłąb był rysowany z kół od nowa.
**Skutek:** kłąb i płomień są gotowymi obrazkami (`assets/effects/`). Chmury, wiatr i opady robi karta graficzna i ich koszt ginie w błędzie pomiaru. Na słabszy komputer jest wyłącznik „Pełne ozdoby”.

**Pomiar na baterii (26 grudnia 2026):** ta sama późna potyczka (cztery wioski, mgła, około 130 ludzi i krów) bez ładowarki: 22–26 ms na klatkę z oprawą i 18–24 ms bez niej, czyli około 40 klatek na sekundę. Oprawa to z tego 2–4 ms. Z ładowarką ta sama scena zajmuje 6–11 ms (88–180 klatek na sekundę), a oprawa około 1 ms.

## D102. Dwa błędy znalezione przy robieniu zrzutów
**Środek wioski bez dojścia:** środek liczył się jako punkt w połowie drogi między oborą a chatą. Na Żmijowym Jeziorze wypadał w jednej kratce zamkniętej studnią i korytem. Komputer grający tą wioską co 0,7 sekundy wołał ludzi do domu i nikt nie mógł dojść. Teraz `_middle_of` szuka najbliższego miejsca, z którego da się dojść do drzwi chaty, a test sprawdza to na wszystkich mapach.
**Polegli po końcu gry:** ludzie ostatniej wioski odchodzą już po sprzątaniu kroku, a następnego kroku nie ma. Zostawali na liście, znikali z pamięci i liczniki na ekranie się psuły. `_finish` sprząta teraz sam.
**Zrzuty jako JPG:** nowa faktura ziemi pakuje się w PNG do około 2 MB na obrazek. Zrzuty w `docs/screenshots` są w JPG (jakość 90), po około 0,5 MB.

## D103. Bona Nova tylko w nagłówkach (0.13.1)
**Decyzja Tomka (26 grudnia 2026):** nagłówki dostają czcionkę Bona Nova z Google Fonts.
**Skutek:** w motywie jest styl `Carving.HEADING`. Mają go nazwy krain, imiona, hasło na ekranie tytułowym, „Cel”, tytuł menu, pauza i wynik gry. Przyciski, liczniki, rady i opisy zostają w domyślnej czcionce Godota: prostej, dobrej do drobnego tekstu.
**Licencja:** SIL Open Font License 1.1. Pozwala dołączyć czcionkę do gry, ale tekst licencji musi iść razem z nią, więc leży obok w `assets/fonts/OFL.txt`. Przy eksporcie do .exe trzeba go dodać do plików gry.
**Pilnuje tego test:** czcionka ma mieć każdy znak z `translations/ui.csv` i z list imion.

## D104. Portrety z popiersi z paczki (0.13.2)
**Uwaga Tomka (26 grudnia 2026):** „niektóre postacie na swoich portretach wyglądają dziwnie”.
**Przyczyna:** portret był figurką z mapy powiększoną trzy razy. Strój miał za mało szczegółów, dalsze ramię wyglądało jak balon obok szyi, a kadr ucinał włosy.
**Skutek:** `tools/make_portraits.py` bierze z paczki „Włosy i Twarze” popiersia, głowy i nakrycia w pełnej wielkości. W paczce leżą na jednej siatce, więc pasują bez przesuwania. Gra nakłada na siebie trzy obrazki, a kolor strony daje ten sam shader co na mapie (`cloth.gdshaderinc`). 193 obrazki zajmują 3,6 MB zamiast tysięcy gotowych połączeń.
**Nakrycia głowy:** obok czapki w tym samym pliku leży maska: gdzie widać głowę, gdzie jest cień kaptura i gdzie włosy dostają kontur. Bez niej włosy kończyły się prostą linią.
**Zmienione osoby:** Mirosława, Kazimir i Ludosława mają inne fryzury, a Mściwoj inną twarz (miał przepaskę na oczach).
**Pilnuje tego test:** każdy strój, każde nakrycie i każda ze 152 głów ma swój obrazek.

## D105. Malowany świat zamiast rysunku tuszem (0.14.0, decyzja Tomka, zastępuje D70)
**Decyzja Tomka (26 grudnia 2026):** gra ma trafić do portfolio, a „nie jest jakoś specjalnie wyglądająca imponująco”. Po obejrzeniu próbki: „tak, przerób całą”.
**Przyczyna:** paczki Tomka były dobre. To skrypty stylu tuszu gasiły kolory i spłaszczały światło, a ziemia miała gładkie plamy bez śladu pędzla.
**Skutek dla obrazków:** `tools/ink.py` zostawia malunek takim, jaki jest: tylko go wyostrza, lekko nasyca i obrysowuje cienkim konturem. Kontur został, bo odcina ludzi i domy od trawy. Dotyczy to domów, drzew, ludzi, zwierząt i przedmiotów.
**Skutek dla ziemi:** `tools/make_brush.py` wycina z namalowanych map kawałki łąki, wody i piasku, zabiera im kolor i skleja w jeden obrazek pociągnięć pędzla bez szwu. `land.gdshader` nakłada go na kolory krainy. Kolory dziewięciu krain w `data/looks.json` są dobrane do map Tomka. Droga ma koleiny i miękki brzeg.
**Drzewa, których nie ma w paczce:** brzoza i wierzba powstają z liści namalowanego dębu, więc są malowane tą samą ręką.
**Podszyt:** kamienie nad wodą, paprocie, zioła i muchomory przy lesie (`undergrowth.gd`), około 10 tysięcy na mapie, wycięte z malowanych grup. Kwiaty rosną tylko przy lesie, żeby nikt nie wziął ich za łąkę dla pasieki. Na drogach nic nie rośnie. Pilnuje tego test na wszystkich mapach.
**Zmierzone:** klatka na mapie z czterema wioskami trwa 2,1–2,3 ms, a w stylu tuszu trwała 2,9–3,4 ms (RTX 4070 Laptop, ładowarka). Zysk dało usunięcie z shadera kroków, które i tak były zamalowane. Późna potyczka czterech wiosek z mgłą, mierzona jedna po drugiej w tych samych warunkach: 0.13.2 od 8,3 do 14,6 ms, 0.14.0 od 7,2 do 13,8 ms.
**Pułapka:** Godot czyta też folder `build/`. Leżała tam próbka z klasą o tej samej nazwie i gra po cichu używała jej zamiast właściwego pliku. Teraz w `build/` leży `.gdignore`.
**Cena:** styl tuszu znika. Ostatnia wersja z nim to paczka 0.13.2.

## D106. Wersja do grania w przeglądarce (0.15.0)
**Decyzja Tomka (26 grudnia 2026):** „tak, pobierz i zrób”. Rekruter ma zagrać od razu, bez instalowania czegokolwiek.
**Bez wątków:** Godot ma dwa szablony na strony. Ten z wątkami wymaga nagłówków serwera, których GitHub Pages nie wysyła, więc użyty jest `web_nothreads`. Zadania w tle wykonują się wtedy po kolei. Zwierzęta są rozpakowywane dopiero przy pierwszym użyciu (jedna klatka trwa wtedy około 45 ms).
**Osobna, lżejsza kopia:** `tools/export_web.py` kopiuje projekt do `build/web-work` i tylko tam zapisuje malunki jako WebP z małą stratą (jakość 85–90%). Wersja na komputer zostaje dokładna. Obrazki, które są danymi, a nie malunkiem (pędzel, ziarno, części interfejsu), są dokładne wszędzie.
**Rozmiar:** obrazy i dane ważyły około 115 MB. Przed menu pobiera się 52 MB: 42 MB gry i 10 MB silnika. Kolejne 23 MB (sześć maści krów, wilk i pies) dochodzi, gdy menu jest już otwarte. Mapa czeka, aż wszystkie będą na miejscu. Na pierwszym ekranie brakującą krowę zastępuje inna.
**Pozy ludzi:** `motion.bin` jest teraz spakowany (zstd): 1,6 MB zamiast 13 MB, także w wersji na komputer.
**Co strona robi za silnik (`tools/web/page.js`), wszystko zmierzone na Intel UHD:**
- Silnik co klatkę pyta kartę graficzną o jeden przełącznik i czeka wtedy, aż karta skończy rysować. Zabierało to 9,5 ms z 11,8 ms pracy w każdej klatce. Strona pamięta odpowiedź.
- Silnik buduje na starcie programy do scen 3D, których gra nie używa (1,8 s). Strona podstawia puste. Start w czystej przeglądarce skrócił się z 6,6 do 4,6 s.
- Na ekranach o podwójnej ostrości słaba karta rysuje za wolno. Strona zmniejsza wtedy liczbę punktów, krok po kroku. Jeśli krok nic nie daje (na przykład przeglądarka oszczędza energię), wraca do pełnej ostrości.
**Rozmiar okna:** w przeglądarce cały obraz skaluje się do okna (`Browser.fit`), bo strony mają różne rozmiary. Na komputerze nic się nie zmieniło.
**Błędy znalezione po drodze:** kwadracik przy nazwie wioski był literą, której nie ma czcionka gry (na komputerze dorysowywał ją Windows), więc teraz jest kształtem. Kamera uciekała w róg, zanim mysz się poruszyła, i nie wiedziała, że kursor wyszedł poza okno.
**Czego nie ma:** gry w sieci (strona nie może otworzyć portów UDP) i przycisku wyjścia. Zamiast niego jest pełny ekran.
**Zapisy:** trzymają się w przeglądarce i przetrwały odświeżenie strony. Strona nie mówi grze, że jest zamykana, więc gra zapisuje się sama co minutę, a nie co trzy.
**Płynność (Chrome, Intel UHD, 1600×900):** misja 77–84 klatki na sekundę, późna potyczka czterech wiosek (123 postacie i krowy, 93 budynki) 49–57.
**Niesprawdzone:** Firefox, Safari, Mac i sam pełny ekran, bo przeglądarki użyte do testów nie pozwalają na niego żadnej stronie.

## D107. Publikacja (decyzja Tomka, 26 grudnia 2026)
**Decyzja:** kod, malowane oryginały i gra są publiczne w repozytorium `slava`. Gra działa pod adresem https://tomasz-grzeskowiak.github.io/slava/.
**Jak:** gałąź `main` trzyma projekt, a gałąź `gh-pages` tylko gotową stronę z `build/web`, w jednym commicie. Nową wersję strony wysyła się w miejsce starej, żeby repozytorium nie rosło o 76 MB przy każdej zmianie. Poprawki samej strony, bez gry, dochodzą jako małe commity.
**Końce linii:** `.gitattributes` ustawia LF, tak jak robi to Godot, więc pliki są takie same na każdym systemie.
**Autor:** Tomek jest jedynym autorem, a AI wspierało kodowanie i tworzenie grafik. Mówią o tym README i strona z grą. (Grafiki dopisane 28 grudnia 2026 na jego prośbę.)
**Inspiracja:** README, strona i GDD mówią wprost, że gra jest bardzo silnie inspirowana grami Polanie i Polanie II.
**Podtytuł:** „Mlekiem i miodem” zamiast „Mleko, miód i topór”.
**Utrata karty graficznej:** dwa z ponad 30 startów w Chrome skończyły się tym, że przeglądarka odebrała grze kartę. Silnik pokazuje wtedy tylko surowe okienko po angielsku. Przyczyny nie udało się odtworzyć: nie są nią programy nieznane sterownikowi (start trwa tyle samo) ani cztery gry uruchomione naraz. Przy starcie strona próbuje jeszcze raz sama, a później wraca z wyjaśnieniem i przyciskiem.
**Zmierzone na publicznej stronie:** misja 85 klatek na sekundę (Chrome, Intel UHD, 1600×900).

## D108. Kampania obok scenariuszy (0.16.0, decyzja Tomka)
**Decyzja Tomka (26 grudnia 2026):** „kampania / pojedyncze scenariusze”, a na początek trzy misje.
**Menu:** Kampania · Scenariusze · Potyczka · Gra w sieci. Dawne „misje” nazywają się teraz scenariuszami. Mają te same zasady, mapy i trudność co wcześniej.
**Dlaczego trzy, a nie osiem:** Tomek najpierw gra i ocenia opowieść oraz trudność. Pomyłka w trzech misjach kosztuje mniej niż w ośmiu.
**Kto opowiada:** pięcioro malowanych bohaterów z paczki Wizualizacje, przepuszczonych przez ten sam kontur co reszta gry.

## D109. Misja to dane, a cele sprawdza jedna klasa
**Decyzja:** misja to jeden plik w `data/campaign/`: opowieść, etapy, cele, napady, ludzie i krowy. Zna je klasa `Quest`, która dwa razy na sekundę patrzy na świat i niczego w nim nie zmienia poza wysłaniem napadu.
**Dlaczego tak:** nową misję pisze się bez kodu, o ile wystarczą istniejące rodzaje celów (krowy, budynek, droga, ludzie, wojsko, awans, obsadzona wieża, ratunek, odparcie napadów, przetrwanie). Testy przechodzą po wszystkich plikach i sprawdzają teksty w obu językach, wolne pola i drogę każdego napadu.
**Cel raz osiągnięty zostaje osiągnięty.** Śmierć pastuszka nie cofa celu „zwerbuj pastuszka”. Inaczej lista skakałaby w środku walki.
**Pułapka Godota:** funkcja statyczna o nazwie `reload` w `Settings` była przesłonięta przez wbudowaną funkcję każdego skryptu, która ustawia zmienne statyczne od nowa. Test pisał przez to do prawdziwych ustawień gracza. Funkcja nazywa się teraz `read_again`, a testy sprawdzają, że pracują na własnym pliku.
**Zapis gry:** stan celów jest częścią migawki świata. Misja wczytana w połowie toczy się dalej dokładnie tak samo; pilnuje tego test.

## D110. Troje ludzi idzie dalej
**Decyzja:** po zwycięstwie gracz wybiera do trzech osób. Gra od razu proponuje najbardziej doświadczone i zapisuje wybór przy każdym kliknięciu, więc zamknięcie okna niczego nie gubi.
**Dlaczego trzy:** tylu ludzi ma wieś na początku. Więcej osób wygrywałoby następną misję za gracza. Każdą misję da się wygrać także bez nich (symulacja poniżej).
**Co przechodzi:** imię, twarz, zawód z awansem, przedmiot i zwierzę. Przedmiot, który ktoś przyniósł, nie leży drugi raz na mapie. Twarze już spotkane nie wracają jako obcy ludzie, a polegli nie wracają wcale.

## D111. Trudność trzech pierwszych misji
**Pomiar:** `tests/sim/campaign_sim.gd` gra prostym graczem, który robi to, o co proszą cele.
- **Łąka nad rzeką:** wygrane 8 z 8 w 3 minuty, strat 0–4. To nauka i ma być łatwa.
- **Mleczna Dolina:** wygrane 10 z 10 w 5 minut, bez pomocy trojga ludzi 5 z 5 w 6–7 minut. Napady zaczynają się w 180. sekundzie i rosną od 3 do 5 zbójów. Pierwsza wersja (napady po 2) nie zmuszała do niczego.
- **Złote Łany:** pierwszą wersję (19 zbójów) wygrywał nawet gracz, który nic nie robił. Teraz przychodzi 48 zbójów w pięciu napadach. Kto się przygotuje, wygrywa 6 z 6 i traci do 5 osób i krów; z połową wojska 6 z 6 i do 9 strat; bez trojga ludzi 6 z 6 i do 10 strat. Kto nic nie robi, przegrywa 6 z 6. Przy 67 zbójach zaczynają się porażki, a przy 80 przegrywa każdy z tych graczy.
**Czego to nie mówi:** skrypt zna misję i się nie waha. Człowiek będzie wolniejszy, więc prawdziwą trudność pokaże dopiero gra Tomka.
**Kwestie bohaterów:** kto czeka, czeka najwyżej 5 sekund. Wcześniej stara podpowiedź wisiała jeszcze przy następnym celu.

## D112. Pięć następnych misji i każda o czymś innym (0.17.0, decyzja Tomka)
**Decyzja Tomka (26 grudnia 2026):** „Pasuje, rób dalsze”, po ocenie fabuły i trudności trzech pierwszych misji. Tamte trzy zostają bez zmian; inaczej kończy się tylko ostatnie zdanie misji 3, żeby prowadziło do czwartej.
**Zasada:** żadna misja nie powtarza celu innej. Bez wsi (Wilcze Jary), eskorta i obrona wzgórza (Mokradła), zatrzymywanie wozów na dwóch drogach (Przełęcz), gospodarka i podział wojska (Wyspa), szturm (Gród).
**Mapy:** te same duże mapy co w scenariuszach, z własnymi ludźmi, domami i murami zapisanymi w pliku misji. Scenariusze się nie zmieniły.
**Nowe rodzaje celów:** jeńcy, zapasy, miejsca do zdobycia i utrzymania, wóz do odprowadzenia, wozy do zatrzymania, pokonanie jednej osoby. Każdy sprawdza ta sama klasa `Quest`, a miejsca rysuje `Spot`, wozy prowadzi `Cart`.

## D113. Jedna decyzja, która coś kosztuje
**Decyzja:** po piątej misji gracz oddaje bursztyn przodkom albo zatrzymuje go dla wsi. Oddany daje w misjach 6–8 pomoc ludzi z doliny. Zatrzymany daje zapas mleka i miodu, ale też więcej wrogów.
**Dlaczego gra mówi o skutkach wprost:** drobny napis pod przyciskiem zapowiada, co się zmieni. Ukryta kara za decyzję uczyłaby tylko wczytywania zapisu.
**Dlaczego nie ma złego zakończenia:** zatrzymanie bursztynu to trudniejsza droga, a nie błąd. W obu wariantach dolina jest wolna, a różni się to, kto odnosi bursztyn.
**Jak to jest zapisane:** części misji mają pole `"if"`. `Quest` układa z nich misję na początku, więc reszta gry nie wie nic o decyzjach. Kto gra dalszą misję bez odpowiedzi, ten „oddał”.
**Czego nie robię:** trzeciej możliwości (oddać bogom). Bogowie są odłożeni decyzją Tomka.

## D114. Wóz, który gracz prowadzi, stojąc obok
**Decyzja:** wozu się nie zaznacza i nie wydaje mu rozkazów. Jedzie za tym, kto przy nim jest, i zna swoją drogę.
**Dlaczego:** osobny rodzaj rozkazu dla jednego przedmiotu w dwóch misjach trzeba by tłumaczyć. „Idź obok” tłumaczy się samo, a zbóje używają tej samej zasady: kto zostawi wóz, temu go zabiorą.
**Rysunek:** wóz Tomka z paczki Zabudowa, wycięty z kępy trawy. Jest jednym obrazkiem, więc koła się nie kręcą.

## D115. Wódz, którego rany się nie goją
**Problem:** w pierwszej wersji wódz miał 420 punktów życia i padał w kilka sekund. Z 900 punktami i gojeniem się ran nieudany szturm nie dawał niczego: prosty gracz atakował w kółko i w 5 z 10 gier trudniejszego wariantu kończył po ponad 20 minutach albo wcale.
**Decyzja:** 800 punktów życia, a rany przywódcy zostają. Zasada dotyczy tylko tych, którzy się poddają (pole `yields`), a rada w rogu ekranu mówi o niej graczowi.
**Poddaje się zamiast ginąć:** opowieść potrzebuje go żywego, bo sam odnosi bursztyn do kurhanów. Ratibor, który też mówi dalej, zamiast ginąć odchodzi ranny.
**Widoczny w tłumie:** większy, podwójny krąg i zawsze widoczny pasek życia.

## D116. Trudność misji 4–8
**Pomiar:** `tests/sim/campaign_sim.gd`, po 6 gier na misję i na wariant decyzji. Kto robi to, o co proszą cele, wygrał 48 z 48. Bez trojga ludzi z poprzednich misji 15 z 15. Kto nic nie robi, nie wygrał ani razu (0 z 10).
**Straty:** od 0–8 osób w misjach 4–6, przez 2–9 na wyspie, do 9–14 w finale. Finał z zatrzymanym bursztynem kosztuje 18–32 osoby i zwykle potrzebuje drugiego szturmu.
**Co poprawiły pomiary:** napady na wyspie narastały bez końca, więc nowe czekają, gdy na mapie jest ich już dwanaścioro. W finale zostało mniej straży przy dworze. Prosty gracz przegrywał też dlatego, że zostawiał oborę bez opieki; rada mówi teraz, żeby ktoś w niej został.
**Czego to nie mówi:** to samo co w D111. Skrypt zna misję i się nie waha.

## D117. Mosty rysowane odcinkami
**Problem:** Mokradła Welesa miały w przeglądarce 20 klatek na sekundę, a inne mapy 50–70. Było tak już w wersji 0.15, tylko nikt nie zmierzył tej mapy. Wszystkie deski, kreski i słupki wszystkich mostów były jednym obiektem: 2800 poleceń rysowania w każdej klatce, także wtedy, gdy na ekranie nie było żadnego mostu.
**Decyzja:** most dzieli się na odcinki po 20 desek. Każdy odcinek ma jedną tablicę trójkątów, więc jest jednym poleceniem, a silnik pomija odcinki poza ekranem.
**Wynik:** 2957 poleceń w klatce zmieniło się w 159, praca strony na klatkę z 48 ms w 4 ms, a 20 klatek na sekundę w 51 (Chrome). Rysunek mostów jest ten sam.
**Na przyszłość:** test pilnuje długości odcinków, a liczba poleceń na wszystkich dziesięciu mapach jest sprawdzona: od 105 do 188.

## D118. Krótkie README, szczegóły w osobnych dokumentach
**Problem:** README miało prawie 600 linii i ponad 50 obrazów, razem około 70 MB. Najlepsze ujęcia ginęły wśród zrzutów z panelami, a rekruter musiał przewijać całą listę funkcji.
**Decyzja:** README pokazuje grę w ruchu, a potem krótko: ludzi, krainy, kampanię, budowę programu, uruchomienie i najważniejsze braki. Reszta tekstu jest bez skrótów w `docs/`: `HOW_TO_PLAY`, `FEATURES`, `HOW_IT_IS_MADE`, `TESTING`, `LIMITS` i `GALLERY`.
**Filmy w WebP zamiast GIF:** pełne kolory i ostry obraz przy 1–3 MB na film, a stare GIF-y miały 256 kolorów i 4–8 MB.
**Ujęcia:** pochodzą z działającej gry. Panele są schowane, część scen ustawił skrypt, a kilka filmów jest przyspieszonych. README mówi o tym wprost.
