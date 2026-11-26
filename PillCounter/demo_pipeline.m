%% DEMO_PIPELINE  Demonstracja działania algorytmu krok po kroku.
% Uruchom:  demo_pipeline
% Generuje obraz testowy (lub wczytuje własny), wykonuje analizę,
% pokazuje etapy przetwarzania i drukuje zestawienie wyników.
clear; close all;
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
if exist('OCTAVE_VERSION', 'builtin'), pkg load image; end

% --- obraz: syntetyczny (z prawdą) albo własne zdjęcie -------------------
useOwnImage = '';                 % np. 'moje_tabletki.jpg'
if isempty(useOwnImage)
    [I, gt] = pillSynthImage('heap', 7);
else
    I = imread(useOwnImage); gt = [];
end

% --- analiza ------------------------------------------------------------
opts = pillDefaultOptions();
R = pillCount(I, opts);
fprintf('Wykryto tabletek: %d  (czas %.2f s)\n', R.count, R.time);
for k = 1:numel(R.typeNames)
    fprintf('  %-28s %d\n', R.typeNames{k}, R.typeCounts(k));
end
fprintf('Odrzucone obiekty: %d\n', numel(R.removed));
for k = 1:numel(R.removed)
    fprintf('  #%d  pole=%d  powód: %s\n', k, R.removed(k).Area, R.removed(k).Reason);
end

% --- ocena względem prawdy ------------------------------------------------
if ~isempty(gt)
    E = pillEvaluate(R, gt);
    fprintf('\nPrawda: %d, błąd zliczania: %+d\n', gt.count, E.countErr);
    fprintf('TP=%d FP=%d FN=%d  precyzja=%.3f czułość=%.3f F1=%.3f\n', ...
        E.TP, E.FP, E.FN, E.precision, E.recall, E.F1);
    fprintf('Trafność kształtu: %.0f%%, koloru: %.0f%%\n', 100 * E.shapeAcc, 100 * E.colorAcc);
end

% --- wizualizacja -----------------------------------------------------------
pillShowStages(R);
figure('Name', 'Wynik'); pillVisualize(R, gca, 'wynik');
