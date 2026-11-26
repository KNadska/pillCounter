function results = runExperiments(nPerScenario, nAblation)
%RUNEXPERIMENTS Eksperymenty oceniające skuteczność zliczania tabletek.
%   results = runExperiments()             - 5 obrazów / scenariusz, ablacja na 2
%   results = runExperiments(n, nAbl)      - nAbl = 0 wyłącza badanie ablacyjne
%
%   1. Generuje (jeśli brak) syntetyczny zbiór 15 scenariuszy: kształty,
%      rozmiary, kolory, oświetlenie, rozmieszczenie, zakłócenia.
%   2. Uruchamia pełny algorytm i liczy miary:
%        - błąd zliczania (MAE, MAPE, % obrazów z dokładną liczbą),
%        - dokładność zliczania 1-|N_det-N_gt|/N_gt,
%        - precyzja, czułość, F1 (dopasowanie obiektów do GT),
%        - trafność klasyfikacji kształtu i koloru.
%   3. Klasyfikuje przyczyny błędów (FN/FP) dla każdego scenariusza.
%   4. Badanie ablacyjne - wpływ poszczególnych etapów algorytmu.
%   5. (opcjonalnie) zdjęcia rzeczywiste: data/real/labels.csv (plik;liczba).
%   Wyniki: folder results/ (CSV, obrazy błędów, wykresy, raport .md).

if nargin < 1 || isempty(nPerScenario), nPerScenario = 5; end
if nargin < 2 || isempty(nAblation), nAblation = 2; end
root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));
if exist('OCTAVE_VERSION', 'builtin'), pkg load image; end
dataDir = fullfile(root, 'data', 'synthetic');
outDir = fullfile(root, 'results');
errDir = fullfile(outDir, 'bledy');
if ~exist(outDir, 'dir'), mkdir(outDir); end
if ~exist(errDir, 'dir'), mkdir(errDir); end

if ~exist(fullfile(dataDir, 'dataset.mat'), 'file')
    generatePillDataset(dataDir, nPerScenario);
end
S = load(fullfile(dataDir, 'dataset.mat'));
ds = S.dataset;
[scNames, scDescr] = pillScenarios();

%% 1) Eksperyment główny ---------------------------------------------------
fprintf('\n=== Eksperyment główny: %d obrazów ===\n', numel(ds));
opts = pillDefaultOptions();
[rows, E] = evaluateSet(ds, dataDir, opts, errDir);
writePerImage(fullfile(outDir, 'wyniki_obrazy.csv'), rows);
summary = summarize(rows, E, scNames, scDescr);
writeSummary(fullfile(outDir, 'wyniki_scenariusze.csv'), summary);
causes = errorCauses(rows, E, scNames);
writeCauses(fullfile(outDir, 'przyczyny_bledow.csv'), causes);
printSummary(summary);

%% 2) Badanie ablacyjne ------------------------------------------------------
abl = [];
if nAblation > 0
    variants = {
        'Pełny algorytm',                  {}
        'Bez korekcji oświetlenia',        {'illumCorrection', false}
        'Bez rozdzielania (watershed)',    {'splitTouching', false}
        'Bez cięcia po krawędziach barw',  {'useColorEdges', false}
        'Bez scalania fragmentów',         {'mergeOversegmented', false}
        'Bez wskazówki krawędziowej',      {'useEdgeCue', false}
        'Bez usuwania cieni',              {'suppressShadows', false}
        'Bez filtracji błędnych detekcji', {'minAreaFrac', 0, 'minSolidity', 0, 'minWidthFrac', 0, 'minContrast', 0, 'minEdgeContrast', 0}
        'Bez szacowania skupisk',          {'estimateClusters', false}
        'Segmentacja: Otsu (jasność)',     {'segMethod', 'otsu'}
        'Segmentacja: progowanie lokalne', {'segMethod', 'adaptive'}
    };
    sub = [];
    for s = 1:numel(scNames)
        idx = find(strcmp({ds.scenario}, scNames{s}));
        sub = [sub, idx(1:min(nAblation, numel(idx)))]; %#ok<AGROW>
    end
    fprintf('\n=== Badanie ablacyjne: %d wariantów x %d obrazów ===\n', size(variants, 1), numel(sub));
    for v = 1:size(variants, 1)
        o = pillDefaultOptions();
        pv = variants{v, 2};
        for q = 1:2:numel(pv), o.(pv{q}) = pv{q+1}; end
        [r, ~] = evaluateSet(ds(sub), dataDir, o, '');
        abl(v).name = variants{v, 1}; %#ok<AGROW>
        abl(v).MAE = mean([r.absErr]);
        abl(v).countAcc = mean([r.countAcc]);
        abl(v).exact = mean([r.exact]);
        abl(v).precision = sum([r.TP]) / max(sum([r.TP]) + sum([r.FP]), 1);
        abl(v).recall = sum([r.TP]) / max(sum([r.TP]) + sum([r.FN]), 1);
        abl(v).F1 = 2 * abl(v).precision * abl(v).recall / max(abl(v).precision + abl(v).recall, eps);
        fprintf('%-34s MAE=%5.2f  dokł.zlicz.=%5.1f%%  F1=%5.3f\n', abl(v).name, ...
            abl(v).MAE, 100 * abl(v).countAcc, abl(v).F1);
    end
    fid = fopen(fullfile(outDir, 'ablacja.csv'), 'w', 'n', 'UTF-8');
    fprintf(fid, 'wariant;MAE;dokladnosc_zliczania;dokladna_liczba;precyzja;czulosc;F1\n');
    for v = 1:numel(abl)
        fprintf(fid, '%s;%.3f;%.4f;%.4f;%.4f;%.4f;%.4f\n', abl(v).name, abl(v).MAE, ...
            abl(v).countAcc, abl(v).exact, abl(v).precision, abl(v).recall, abl(v).F1);
    end
    fclose(fid);
end

%% 3) Zdjęcia rzeczywiste (opcjonalnie) ------------------------------------
real = evaluateReal(fullfile(root, 'data', 'real'), opts, outDir);

%% 4) Wykresy i raport ---------------------------------------------------------
makePlots(summary, abl, outDir);
writeReport(fullfile(outDir, 'RAPORT_WYNIKI.md'), summary, causes, abl, real, rows);

results.perImage = rows;
results.summary = summary;
results.causes = causes;
results.ablation = abl;
results.real = real;
save(fullfile(outDir, 'wyniki.mat'), 'results');
fprintf('\nWyniki zapisano w: %s\n', outDir);
end

% =========================================================================
function [rows, E] = evaluateSet(ds, dataDir, opts, errDir)
rows = struct([]);
E = cell(1, numel(ds));
worst = containers.Map();
for k = 1:numel(ds)
    I = imread(fullfile(dataDir, ds(k).file));
    R = pillCount(I, opts);
    e = pillEvaluate(R, ds(k).gt);
    E{k} = e;
    r.file = ds(k).file; r.scenario = ds(k).scenario;
    r.nGT = e.nGT; r.count = e.count; r.countErr = e.countErr; r.absErr = e.absErr;
    r.countAcc = e.countAcc; r.exact = e.exact;
    r.TP = e.TP; r.FP = e.FP; r.FN = e.FN;
    r.precision = e.precision; r.recall = e.recall; r.F1 = e.F1;
    r.shapeAcc = e.shapeAcc; r.colorAcc = e.colorAcc; r.nClassified = e.nClassified;
    r.time = R.time;
    if isempty(rows), rows = r; else, rows(k) = r; end %#ok<AGROW>
    if ~isempty(errDir)
        nerr = e.FP + e.FN;
        key = ds(k).scenario;
        if ~isKey(worst, key) || worst(key) < nerr
            worst(key) = nerr;
            imwrite(pillRenderOverlay(R, e), fullfile(errDir, [key '.png']));
        end
        fprintf('[%3d/%3d] %-26s GT=%2d wykryto=%2d  TP=%2d FP=%d FN=%d  (%.2fs)\n', ...
            k, numel(ds), ds(k).file, e.nGT, e.count, e.TP, e.FP, e.FN, R.time);
    end
end
end

function summary = summarize(rows, E, scNames, scDescr)
summary = struct([]);
groups = [scNames, {'RAZEM'}];
for s = 1:numel(groups)
    if s <= numel(scNames)
        m = strcmp({rows.scenario}, groups{s});
        d = scDescr{s};
    else
        m = true(1, numel(rows));
        d = 'Wszystkie scenariusze';
    end
    if ~any(m), continue; end
    r = rows(m);
    TP = sum([r.TP]); FP = sum([r.FP]); FN = sum([r.FN]);
    x.scenario = groups{s};
    x.description = d;
    x.nImages = numel(r);
    x.nGT = sum([r.nGT]);
    x.nDet = sum([r.count]);
    x.MAE = mean([r.absErr]);
    x.MAPE = 100 * mean([r.absErr] ./ max([r.nGT], 1));
    x.bias = mean([r.countErr]);
    x.countAcc = mean([r.countAcc]);
    x.exact = mean([r.exact]);
    x.precision = TP / max(TP + FP, 1);
    x.recall = TP / max(TP + FN, 1);
    x.F1 = 2 * x.precision * x.recall / max(x.precision + x.recall, eps);
    nc = [r.nClassified];
    x.shapeAcc = sum([r.shapeAcc] .* nc) / max(sum(nc), 1);
    x.colorAcc = sum([r.colorAcc] .* nc) / max(sum(nc), 1);
    x.time = mean([r.time]);
    x.TP = TP; x.FP = FP; x.FN = FN;
    if isempty(summary), summary = x; else, summary(end+1) = x; end %#ok<AGROW>
end
end

function causes = errorCauses(rows, E, scNames)
cats = {'złączone (niedosegmentacja)', 'odrzucone przez filtr', 'niewykryte (kontrast/segmentacja)', ...
        'nadsegmentacja (fragment tabletki)', 'fałszywa detekcja (tło/cień/zakłócenie)', 'zawyżony szacunek skupiska'};
causes.categories = cats;
causes.scenarios = [scNames, {'RAZEM'}];
causes.counts = zeros(numel(causes.scenarios), numel(cats));
for k = 1:numel(rows)
    s = find(strcmp(scNames, rows(k).scenario));
    all = [E{k}.fnCauses, E{k}.fpCauses];
    for c = 1:numel(all)
        j = find(strcmp(cats, all{c}));
        causes.counts(s, j) = causes.counts(s, j) + 1;
    end
end
causes.counts(end, :) = sum(causes.counts(1:end-1, :), 1);
end

function writePerImage(file, rows)
fid = fopen(file, 'w', 'n', 'UTF-8');
fprintf(fid, 'plik;scenariusz;N_gt;N_wykryte;blad;TP;FP;FN;precyzja;czulosc;F1;traf_ksztalt;traf_kolor;czas_s\n');
for k = 1:numel(rows)
    r = rows(k);
    fprintf(fid, '%s;%s;%d;%d;%d;%d;%d;%d;%.4f;%.4f;%.4f;%.4f;%.4f;%.3f\n', r.file, r.scenario, ...
        r.nGT, r.count, r.countErr, r.TP, r.FP, r.FN, r.precision, r.recall, r.F1, ...
        r.shapeAcc, r.colorAcc, r.time);
end
fclose(fid);
end

function writeSummary(file, S)
fid = fopen(file, 'w', 'n', 'UTF-8');
fprintf(fid, 'scenariusz;opis;obrazy;N_gt;N_wykryte;MAE;MAPE_proc;bias;dokladnosc_zliczania;dokladna_liczba;precyzja;czulosc;F1;traf_ksztalt;traf_kolor;czas_s\n');
for k = 1:numel(S)
    x = S(k);
    fprintf(fid, '%s;%s;%d;%d;%d;%.3f;%.2f;%.3f;%.4f;%.4f;%.4f;%.4f;%.4f;%.4f;%.4f;%.3f\n', ...
        x.scenario, x.description, x.nImages, x.nGT, x.nDet, x.MAE, x.MAPE, x.bias, ...
        x.countAcc, x.exact, x.precision, x.recall, x.F1, x.shapeAcc, x.colorAcc, x.time);
end
fclose(fid);
end

function writeCauses(file, C)
fid = fopen(file, 'w', 'n', 'UTF-8');
fprintf(fid, 'scenariusz');
fprintf(fid, ';%s', C.categories{:});
fprintf(fid, '\n');
for s = 1:numel(C.scenarios)
    fprintf(fid, '%s', C.scenarios{s});
    fprintf(fid, ';%d', C.counts(s, :));
    fprintf(fid, '\n');
end
fclose(fid);
end

function printSummary(S)
fprintf('\n%-16s %5s %5s %6s %7s %7s %7s %7s %7s %7s\n', 'scenariusz', 'N_gt', 'N_det', ...
    'MAE', 'dokł.%', 'dokł=', 'prec', 'czuł', 'F1', 'kolor');
for k = 1:numel(S)
    x = S(k);
    fprintf('%-16s %5d %5d %6.2f %7.1f %7.2f %7.3f %7.3f %7.3f %7.2f\n', x.scenario, x.nGT, ...
        x.nDet, x.MAE, 100 * x.countAcc, x.exact, x.precision, x.recall, x.F1, x.colorAcc);
end
end

function real = evaluateReal(dirReal, opts, outDir)
% Zdjęcia rzeczywiste: data/real/labels.csv z wierszami "plik;liczba"
real = struct('file', {}, 'nGT', {}, 'count', {}, 'err', {});
f = fullfile(dirReal, 'labels.csv');
if ~exist(f, 'file'), return; end
fprintf('\n=== Zdjęcia rzeczywiste ===\n');
fid = fopen(f, 'r', 'n', 'UTF-8');
line = fgetl(fid);
odir = fullfile(outDir, 'rzeczywiste');
if ~exist(odir, 'dir'), mkdir(odir); end
while ischar(line)
    parts = regexp(strtrim(line), '[;,]', 'split');
    if numel(parts) >= 2 && ~isnan(str2double(parts{2}))
        I = imread(fullfile(dirReal, parts{1}));
        R = pillCount(I, opts);
        k = numel(real) + 1;
        real(k).file = parts{1};
        real(k).nGT = str2double(parts{2});
        real(k).count = R.count;
        real(k).err = R.count - real(k).nGT;
        imwrite(pillRenderOverlay(R), fullfile(odir, parts{1}));
        fprintf('%-30s GT=%3d wykryto=%3d błąd=%+d\n', parts{1}, real(k).nGT, R.count, real(k).err);
    end
    line = fgetl(fid);
end
fclose(fid);
end

function makePlots(S, abl, outDir)
try
    if exist('OCTAVE_VERSION', 'builtin') && isempty(getenv('DISPLAY'))
        return;   % Octave bez środowiska graficznego - pomijamy wykresy
    end
    s = S(1:end-1);
    f = figure('Visible', 'off', 'Position', [100 100 1100 450]);
    subplot(1, 2, 1);
    barh([[s.F1]', [s.countAcc]']);
    set(gca, 'YTick', 1:numel(s), 'YTickLabel', {s.scenario}, 'YDir', 'reverse');
    xlim([0 1.05]); grid on; legend({'F1', 'dokładność zliczania'}, 'Location', 'southwest');
    title('Skuteczność w scenariuszach');
    subplot(1, 2, 2);
    barh([s.MAE]); set(gca, 'YTick', 1:numel(s), 'YTickLabel', {s.scenario}, 'YDir', 'reverse');
    grid on; title('Średni błąd bezwzględny liczby tabletek (MAE)');
    saveas(f, fullfile(outDir, 'wykres_scenariusze.png')); close(f);
    if ~isempty(abl)
        f = figure('Visible', 'off', 'Position', [100 100 900 450]);
        barh([abl.F1]); set(gca, 'YTick', 1:numel(abl), 'YTickLabel', {abl.name}, 'YDir', 'reverse');
        xlim([min([abl.F1]) - 0.05, 1]); grid on; title('Badanie ablacyjne - F1');
        saveas(f, fullfile(outDir, 'wykres_ablacja.png')); close(f);
    end
catch err
    fprintf('Pominięto wykresy: %s\n', err.message);
end
end

function writeReport(file, S, C, abl, real, rows)
fid = fopen(file, 'w', 'n', 'UTF-8');
fprintf(fid, '# Wyniki eksperymentów - zliczanie tabletek\n\n');
fprintf(fid, 'Wygenerowano: %s, liczba obrazów: %d\n\n', datestr(now, 'yyyy-mm-dd HH:MM'), numel(rows));
fprintf(fid, '## Skuteczność w scenariuszach\n\n');
fprintf(fid, '| Scenariusz | Opis | N (GT) | N (wykryte) | MAE | Dokładność zliczania | Obrazy z dokładną liczbą | Precyzja | Czułość | F1 | Traf. kształtu | Traf. koloru |\n');
fprintf(fid, '|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|\n');
for k = 1:numel(S)
    x = S(k);
    fprintf(fid, '| %s | %s | %d | %d | %.2f | %.1f%% | %.0f%% | %.3f | %.3f | %.3f | %.0f%% | %.0f%% |\n', ...
        x.scenario, x.description, x.nGT, x.nDet, x.MAE, 100 * x.countAcc, 100 * x.exact, ...
        x.precision, x.recall, x.F1, 100 * x.shapeAcc, 100 * x.colorAcc);
end
fprintf(fid, '\n## Przyczyny błędów (liczba przypadków)\n\n| Scenariusz |');
fprintf(fid, ' %s |', C.categories{:});
fprintf(fid, '\n|---|%s\n', repmat('---:|', 1, numel(C.categories)));
for s = 1:numel(C.scenarios)
    if sum(C.counts(s, :)) == 0 && s < numel(C.scenarios), continue; end
    fprintf(fid, '| %s |', C.scenarios{s});
    fprintf(fid, ' %d |', C.counts(s, :));
    fprintf(fid, '\n');
end
if ~isempty(abl)
    fprintf(fid, '\n## Badanie ablacyjne\n\n| Wariant | MAE | Dokładność zliczania | Precyzja | Czułość | F1 |\n|---|---:|---:|---:|---:|---:|\n');
    for v = 1:numel(abl)
        fprintf(fid, '| %s | %.2f | %.1f%% | %.3f | %.3f | %.3f |\n', abl(v).name, abl(v).MAE, ...
            100 * abl(v).countAcc, abl(v).precision, abl(v).recall, abl(v).F1);
    end
end
if ~isempty(real)
    fprintf(fid, '\n## Zdjęcia rzeczywiste\n\n| Plik | N (GT) | N (wykryte) | Błąd |\n|---|---:|---:|---:|\n');
    for k = 1:numel(real)
        fprintf(fid, '| %s | %d | %d | %+d |\n', real(k).file, real(k).nGT, real(k).count, real(k).err);
    end
end
fprintf(fid, '\nObrazy najgorszych przypadków: folder `bledy/` (zielony kontur = wykryta tabletka, żółty = skupisko, czerwony X = obiekt odrzucony przez filtr, niebieski krzyżyk = tabletka pominięta (FN), czerwony okrąg = fałszywa detekcja (FP)).\n');
fclose(fid);
end
