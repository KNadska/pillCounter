function opts = pillDefaultOptions()
%PILLDEFAULTOPTIONS Domyślne parametry algorytmu wykrywania i zliczania tabletek.
%   opts = pillDefaultOptions() zwraca strukturę ze wszystkimi parametrami
%   używanymi przez pillCount. Każdy parametr można zmienić przed wywołaniem.

% --- skalowanie ---------------------------------------------------------
opts.workMaxSize        = 1200;   % dłuższy bok obrazu roboczego [px] (0 = bez skalowania)

% --- filtracja wstępna --------------------------------------------------
opts.medianSize         = 5;      % rozmiar okna filtru medianowego (0 = wyłączony)
opts.gaussSigma         = 1.0;    % sigma filtru Gaussa (0 = wyłączony)

% --- korekcja oświetlenia / model tła -----------------------------------
opts.illumCorrection    = true;   % dopasowanie wielomianowej powierzchni tła
opts.illumPolyOrder     = 2;      % stopień wielomianu modelu tła (1..3)

% --- segmentacja / binaryzacja ------------------------------------------
opts.segMethod          = 'color';% 'color' (odległość w Lab od tła), 'otsu' (jasność), 'adaptive'
opts.thresholdMode      = 'noise';% 'noise' (statystyka szumu tła) | 'otsu'
opts.noiseK             = 6;      % próg = mediana(dE tła) + noiseK * sigma(dE tła)
opts.minDeltaE          = 7;      % dolne ograniczenie progu (różnica barwy dE)
opts.thresholdScale     = 1.0;    % mnożnik wyznaczonego progu
opts.adaptiveWindow     = 0;      % okno progowania lokalnego [px] (0 = auto)
opts.useEdgeCue         = true;   % dodatkowa segmentacja krawędziowa (kontury zamknięte)
opts.edgeNoiseK         = 6;      % próg gradientu jasności = mediana + k*sigma (tło)
opts.suppressShadows    = true;   % usuwanie cieni (ciemniejsze, achromatyczne piksele)

% --- operacje morfologiczne ---------------------------------------------
opts.openRadius         = 2;      % promień otwarcia (usuwa drobny szum)
opts.closeRadius        = 2;      % promień zamknięcia (łata szczeliny)

% --- rozdzielanie stykających się obiektów ------------------------------
opts.splitTouching      = true;   % transformata odległości + h-maxima + watershed
opts.hFactor            = 0.20;   % h (ułamek promienia wpisanego obiektu)
opts.useColorEdges      = true;   % cięcie maski wzdłuż krawędzi barwnych (różne kolory)
opts.edgeThreshold      = 6;      % próg gradientu barwy [dE / piksel]
opts.mergeOversegmented = true;   % scalanie nadsegmentowanych fragmentów

% --- eliminacja błędnych detekcji ---------------------------------------
opts.minAreaAbs         = 40;     % bezwzględne minimalne pole [px]
opts.minAreaFrac        = 0.25;   % minimalne pole względem typowego pola tabletki
opts.minSolidity        = 0.60;   % minimalna wypukłość (Solidity)
opts.minWidthFrac       = 0.35;   % minimalna szerokość względem typowej (usuwa włosy, nitki)
opts.minContrast        = 8;      % minimalny średni kontrast obiektu z tłem (dE) ...
opts.minEdgeContrast    = 1.15;   % ... chyba że kontur jest wyraźny (gradient/próg krawędzi)
opts.removeBorder       = false;  % odrzucaj obiekty przecięte krawędzią kadru

% --- skupiska niepodzielone ---------------------------------------------
opts.estimateClusters   = true;   % szacuj liczbę tabletek w nierozdzielonych skupiskach
opts.clusterAreaFrac    = 1.6;    % skupisko: pole > clusterAreaFrac * typowe pole ...
opts.clusterMaxSolidity = 0.90;   % ... i wypukłość mniejsza niż ta wartość

% --- klasyfikacja -------------------------------------------------------
opts.roundMaxAR         = 1.15;   % AR < roundMaxAR -> okrągła
opts.ovalMaxAR          = 1.75;   % AR < ovalMaxAR  -> owalna, w przeciwnym razie podłużna
opts.bicolorDeltaE      = 22;     % różnica barw połówek kapsułki -> dwukolorowa
end
