[README.md](https://github.com/user-attachments/files/35483021/README.md)
# Licznik tabletek: automatyczne wykrywanie i zliczanie tabletek (MATLAB)

Aplikacja wykrywa i zlicza tabletki na obrazach cyfrowych. Łączy metody
przetwarzania obrazu: filtrację, modelowanie tła i korekcję oświetlenia,
segmentację barwną, binaryzację, operacje morfologiczne, transformatę
odległości z wododziałem (watershed) oraz analizę kształtu i koloru.
Rozdziela tabletki, które się stykają lub częściowo na siebie nachodzą,
odrzuca błędne detekcje i klasyfikuje typ tabletki (kształt + kolor).
Projekt zawiera też generator obrazów testowych ze znaną liczbą tabletek
oraz skrypt eksperymentów, który liczy miary skuteczności i analizuje błędy.

## Wymagania

* MATLAB R2020b lub nowszy oraz Image Processing Toolbox.
  Aplikacja z GUI (`PillCounterApp`) korzysta z `uifigure`.
* Cały algorytm (`src/`), generator danych i skrypt eksperymentów działają
  także w GNU Octave ≥ 7 z pakietem `image` (`pkg load image`). Na Octave
  zostały uruchomione eksperymenty opisane niżej.

## Szybki start

```matlab
cd PillCounter
PillCounterApp                % aplikacja z interfejsem graficznym
PillCounterApp('foto.jpg')    % od razu analizuje wskazane zdjęcie
demo_pipeline                 % demonstracja etapów krok po kroku
generatePillDataset           % zbiór testowy: 15 scenariuszy x 5 obrazów
results = runExperiments;     % eksperymenty, wyniki w folderze results/
```

Użycie algorytmu we własnym kodzie:

```matlab
addpath('src');
opts = pillDefaultOptions();      % wszystkie parametry z opisem
opts.hFactor = 0.25;              % przykładowa zmiana parametru
R = pillCount(imread('foto.jpg'), opts);
R.count                           % liczba tabletek
[R.typeNames' num2cell(R.typeCounts')]   % liczba tabletek według typu
pillVisualize(R, gca, 'wynik');   % kontury, numery, odrzucone obiekty
pillShowStages(R);                % wszystkie etapy w jednym oknie
```

## Struktura projektu

| Plik | Rola |
|---|---|
| `PillCounterApp.m` | aplikacja GUI: wczytywanie, parametry, podgląd etapów, tabele, histogram, zapis wyników |
| `demo_pipeline.m` | demonstracja działania algorytmu na jednym obrazie |
| `generatePillDataset.m` | generowanie syntetycznego zbioru testowego z prawdą (GT) |
| `runExperiments.m` | eksperymenty: miary, przyczyny błędów, ablacja, zdjęcia rzeczywiste, raport |
| `src/pillCount.m` | **główny potok** (wywołuje kolejne etapy) |
| `src/pillDefaultOptions.m` | parametry algorytmu z komentarzami |
| `src/pillPreprocess.m` | filtracja, model tła (powierzchnia wielomianowa), mapa ΔE, gradient |
| `src/pillSegment.m` | binaryzacja (Lab / Otsu / lokalna), kontury, usuwanie cieni, morfologia |
| `src/pillSplitTouching.m` | rozdzielanie: krawędzie barwne, transformata odległości, h-maksima, watershed, scalanie |
| `src/pillFeatures.m` | cechy kształtu i koloru obiektów |
| `src/pillFilter.m` | eliminacja błędnych detekcji, szacowanie liczności skupisk |
| `src/pillClassify.m`, `src/pillColorName.m` | klasyfikacja kształtu, koloru i rozmiaru |
| `src/pillEvaluate.m` | ocena względem GT: TP/FP/FN, przyczyny błędów |
| `src/pillVisualize.m`, `src/pillShowStages.m`, `src/pillRenderOverlay.m` | wizualizacja |
| `src/pillSynthImage.m`, `src/pillScenarios.m` | generator scen testowych |
| `src/pillRgb2Lab.m`, `src/pillLab2Rgb.m`, `src/pillOtsu.m` | konwersje barw, próg Otsu |

## Opis algorytmu

### 1. Filtracja (`pillPreprocess`)
* **Filtr medianowy** (domyślnie 5×5) na każdym kanale RGB usuwa szum
  impulsowy i drobne plamki, a przy tym zachowuje krawędzie tabletek.
* **Filtr Gaussa** (σ = 1) wygładza szum gaussowski i teksturę podłoża.

### 2. Model tła i korekcja oświetlenia (`pillPreprocess`)
* Obraz jest przeliczany do przestrzeni **CIE L\*a\*b\***, w której odległość
  euklidesowa ΔE odpowiada odczuwanej różnicy barw.
* Wstępny kolor tła to mediana pasa brzegowego kadru.
* Następnie, w kilku iteracjach, do pikseli uznanych za pewne tło
  dopasowywana jest metodą najmniejszych kwadratów **powierzchnia
  wielomianowa 2. stopnia**, osobno dla L, a i b. Obserwacje odstające
  (powyżej 3σ, gdzie σ liczona jest przez MAD) są odrzucane. Model
  odtwarza gradient oświetlenia, winietowanie i przebarwienie tła.
* Mapa cechy `ΔE(x,y) = ‖Lab(x,y) − Lab_tła(x,y)‖` jest niezależna od
  nierównego oświetlenia.

### 3. Segmentacja i binaryzacja (`pillSegment`)
* **Metoda barwna (domyślna):** próg na mapie ΔE wyznaczany ze statystyki
  szumu tła: `T = mediana + k·σ` (k = 6, σ z MAD), nie mniejszy niż
  `minDeltaE`. Metoda Otsu wybierała przy kolorowych tabletkach za wysoki
  próg i gubiła tabletki białe. Próg z szumu tła tego błędu nie ma.
* Metody alternatywne do porównań: **Otsu na jasności** (skala szarości) oraz
  **progowanie lokalne** (różnica od średniej w oknie).
* **Wskazówka krawędziowa:** tabletki o niskim kontraście barwnym (np. białe
  na białym tle) zwykle mają zamknięty kontur w gradiencie Sobela. Wnętrza
  zamkniętych konturów dołączane są do maski.
* **Usuwanie cieni:** cień to piksel ciemniejszy od modelu tła przy
  niezmienionej chromatyczności (`dL < −minΔE`, `Δchroma` małe). Takie
  piksele są usuwane z maski.
* **Morfologia:** otwarcie (dysk r = 2) usuwa szum, wypełnianie dziur
  usuwa odblaski i nadruki, zamknięcie łata szczeliny, `bwareaopen` usuwa
  drobiny.

### 4. Rozdzielanie stykających się i nakładających tabletek (`pillSplitTouching`)
1. **Cięcie po krawędziach barwnych:** silny gradient w Lab wewnątrz
   maski oznacza granicę między tabletkami w różnych kolorach. Jest
   usuwany przed liczeniem transformaty odległości.
2. **Transformata odległości** `D = bwdist(~BW)`, wygładzona.
3. **Normalizacja** D w każdym spójnym obszarze przez jego promień wpisany,
   dzięki której jeden parametr `h` działa dla małych i dużych tabletek.
4. **Markery** to rozszerzone h-maksima (`imextendedmax`, h = 0.2), czyli
   jeden marker na „wybrzuszenie” odpowiadające tabletce.
5. **Watershed** z narzuconymi minimami (`imimposemin`) dzieli obszar
   wzdłuż przewężeń.
6. **Scalanie nadsegmentacji:** sąsiednie fragmenty są łączone, gdy ich
   suma jest wypukła (Solidity ≥ 0.95) i
   * fragmenty mają podobną barwę, a suma ma rozmiar typowej tabletki (np.
     tabletka przecięta rowkiem podziału), albo
   * fragmenty mają różne barwy, a suma ma kształt kapsułki (AR ≥ 1.75).
     Tak są odtwarzane kapsułki dwukolorowe rozcięte w kroku 1.

### 5. Cechy obiektów (`pillFeatures`)
Pole, obwód, okrągłość `4πA/P²`, osie elipsy i współczynnik wydłużenia
AR, mimośród, wypukłość, wypełnienie, średni kolor (RGB/Lab/HSV),
kontrast z tłem (średnie ΔE), siła konturu, barwy obu połówek wzdłuż osi
głównej.

### 6. Eliminacja błędnych detekcji (`pillFilter`)
Typowe pole tabletki to odporna mediana pól obiektów wypukłych. Obiekt jest
odrzucany, gdy spełnia któryś z warunków:

| Warunek | Typowa przyczyna |
|---|---|
| pole < 0.25 · typowe pole | okruchy, pył, szum |
| wypukłość < 0.6 | nieregularne zabrudzenia |
| szerokość < 0.35 · typowa szerokość | włosy, nitki, rysy |
| kontrast ΔE < 8 **i** słaby kontur | cienie, refleksy, plamy |
| dotyka krawędzi kadru (opcja) | tabletki ucięte kadrem |

Obiekt duży (pole > 1.6 · typowe pole) i niewypukły (Solidity < 0.9) to
skupisko, którego nie udało się rozdzielić. Jego liczność jest szacowana
jako `round(pole / typowe pole)`. Na wizualizacji ma żółty, przerywany kontur.

### 7. Klasyfikacja (`pillClassify`)
* Kształt: AR < 1.15 to tabletka **okrągła**, AR < 1.75 **owalna**, w
  pozostałych przypadkach **podłużna** (kapsułka).
* Kolor: nazwa barwy wyznaczana z HSV (biała, żółta, pomarańczowa,
  czerwona, różowa, niebieska, zielona, brązowa, fioletowa, szara, czarna).
  Kapsułki dwukolorowe są rozpoznawane po różnicy ΔE między połówkami.
* Rozmiar: mała, średnia lub duża względem mediany.
* Wynik to liczność każdego typu, np. „okrągła biała: 5”.

## Aplikacja (GUI)

`PillCounterApp` ma trzy kolumny:
* **Sterowanie:** wczytanie zdjęcia, wygenerowanie obrazu testowego
  (scenariusz i ziarno), wszystkie kluczowe parametry. Każda zmiana
  parametru od razu przelicza wynik. Do tego wybór widoku etapu, okno ze
  wszystkimi etapami i zapis wyniku (PNG z oznaczeniami + CSV z cechami
  obiektów i podsumowaniem).
* **Obraz:** wynik albo wybrany etap: oryginał, korekcja oświetlenia,
  mapa ΔE, maska (z zaznaczonymi cieniami), transformata odległości z
  markerami, segmentacja watershed.
* **Wyniki:** liczba tabletek, informacje o analizie, tabela typów, tabela
  obiektów (z odrzuconymi i powodem odrzucenia; kliknięcie wiersza
  podświetla obiekt), histogram pól. Dla obrazów testowych pokazywane jest
  porównanie z prawdą: błąd zliczania, TP/FP/FN, precyzja, czułość i F1, a
  na obrazie pominięte tabletki (niebieskie „+”) i fałszywe detekcje
  (czerwone „O”).

## Eksperymenty

### Dane
`generatePillDataset` tworzy realistyczne sceny syntetyczne o rozmiarze
800×600 ze znaną prawdą. Tabletki są renderowane z antyaliasingiem,
cieniowaniem bryły, odblaskiem powłoki i teksturą. Są trzy kształty
(okrągłe, owalne, kapsułki), 9 kolorów, kapsułki dwukolorowe, różne
rozmiary i tabletki z rowkiem podziału. Rozmieszczenie (rozdzielone,
stykające się, nachodzące, skupiska) uzyskano przez losowanie z
odrzucaniem i „marsz po promieniu” od tabletki-kotwicy. Przy nakładaniu
każda tabletka zachowuje co najmniej 55% widocznej powierzchni.

| Scenariusz | Co sprawdza |
|---|---|
| `separated` | przypadek bazowy |
| `touching`, `overlapping`, `heap` | rozdzielanie stykających się i nakładających tabletek |
| `mixed_sizes` | bardzo różne rozmiary (promień 8–32 px) |
| `scored` | rowek podziału (ryzyko nadsegmentacji) |
| `gradient`, `vignette`, `lowlight` | nierównomierne i słabe oświetlenie, szum |
| `shadows` | cienie rzucane przez tabletki |
| `warm` | przebarwienie (ciepłe światło) |
| `dark_bg`, `color_bg` | różne podłoża |
| `white_on_white` | niski kontrast: białe tabletki na jasnym tle |
| `distractors` | okruchy, włosy, plamy (fałszywe detekcje) |

Własne zdjęcia można dodać do `data/real/` razem z plikiem
`labels.csv` (wiersze `plik;liczba`). `runExperiments` oceni je
automatycznie.

### Miary
* **Dokładność zliczania** `1 − |N_wykr − N_GT| / N_GT`, **MAE**, **MAPE**,
  odsetek obrazów z dokładnie poprawną liczbą, obciążenie (bias).
* **Precyzja, czułość, F1** z dopasowania obiektów: tabletka GT jest
  wykryta, gdy jej punkt wewnętrzny leży w wykrytym obiekcie. Skupisko
  szacowane na n tabletek może dopasować do n punktów GT.
* **Trafność klasyfikacji** kształtu i koloru (dla par 1:1).
* **Przyczyny błędów:** FN dzielą się na złączone (niedosegmentacja),
  odrzucone przez filtr i niewykryte. FP dzielą się na nadsegmentację,
  fałszywe detekcje i zawyżony szacunek skupiska.
* **Badanie ablacyjne:** wyłączanie kolejnych etapów pokazuje ich wpływ.

<!-- WYNIKI -->
