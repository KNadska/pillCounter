function app = PillCounterApp(imageFile)
%PILLCOUNTERAPP Aplikacja do automatycznego wykrywania i zliczania tabletek.
%   PillCounterApp                 - uruchamia aplikację
%   PillCounterApp('zdjecie.jpg')  - uruchamia i od razu analizuje obraz
%
%   Funkcje:
%     * wczytanie zdjęcia lub wygenerowanie obrazu testowego (z prawdą),
%     * regulacja parametrów: filtracja, metoda segmentacji, korekcja
%       oświetlenia, rozdzielanie stykających się tabletek, usuwanie cieni,
%       eliminacja błędnych detekcji,
%     * podgląd każdego etapu przetwarzania,
%     * liczba tabletek ogółem i w podziale na typy (kształt + kolor),
%     * tabela cech każdego obiektu, histogram pól, podświetlanie obiektu,
%     * porównanie z prawdą (dla obrazów testowych): TP / FP / FN,
%     * zapis wyniku (PNG z oznaczeniami + CSV z cechami obiektów).
%
%   Wymaga MATLAB R2020b+ oraz Image Processing Toolbox.

root = fileparts(mfilename('fullpath'));
addpath(fullfile(root, 'src'));

S.I = [];            % obraz wejściowy
S.R = [];            % wynik analizy
S.gt = [];           % prawda (tylko obrazy syntetyczne)
S.E = [];            % ocena
S.name = '';
S.highlight = [];

[scNames, scDescr] = pillScenarios();
viewItems = {'Wynik', 'Oryginał', 'Po filtracji i korekcji oświetlenia', ...
             'Mapa różnicy od tła', 'Maska binarna', 'Transformata odległości + markery', ...
             'Segmentacja watershed'};
viewData  = {'wynik', 'oryginal', 'korekcja', 'cechy', 'maska', 'odleglosc', 'watershed'};

% ======================= INTERFEJS =========================================
fig = uifigure('Name', 'Licznik tabletek - analiza obrazu', 'Position', [40 40 1500 860]);
main = uigridlayout(fig, [1 3]);
main.ColumnWidth = {290, '1x', 400};

% ---------------- panel sterowania ----------------------------------------
pnl = uipanel(main, 'Title', 'Sterowanie');
nRows = 31;
g = uigridlayout(pnl, [nRows 2]);
g.RowHeight = repmat({24}, 1, nRows);
g.ColumnWidth = {'1x', 95};
g.RowSpacing = 4;
g.Scrollable = 'on';
r = 0;

r = r + 1; b = uibutton(g, 'Text', 'Wczytaj obraz...', 'ButtonPushedFcn', @onLoad);
place(b, r, [1 2]);
r = r + 1; lbl(g, 'Obraz testowy (scenariusz):', r, [1 2], true);
r = r + 1; ddScen = uidropdown(g, 'Items', scDescr, 'ItemsData', scNames, 'Value', 'heap');
place(ddScen, r, [1 2]);
r = r + 1; lbl(g, 'Ziarno losowania:', r, 1);
spSeed = uispinner(g, 'Limits', [1 9999], 'Value', 1, 'RoundFractionalValues', 'on'); place(spSeed, r, 2);
r = r + 1; b = uibutton(g, 'Text', 'Generuj obraz testowy', 'ButtonPushedFcn', @onSynth);
place(b, r, [1 2]);

r = r + 1; lbl(g, 'Filtracja', r, [1 2], true);
r = r + 1; lbl(g, 'Filtr medianowy [px]:', r, 1);
spMed = uispinner(g, 'Limits', [0 15], 'Step', 2, 'Value', 5, 'ValueChangedFcn', @onParam); place(spMed, r, 2);
r = r + 1; lbl(g, 'Filtr Gaussa (sigma):', r, 1);
spGauss = uispinner(g, 'Limits', [0 5], 'Step', 0.5, 'Value', 1, 'ValueChangedFcn', @onParam); place(spGauss, r, 2);
r = r + 1; cbIllum = uicheckbox(g, 'Text', 'Korekcja oświetlenia (model tła)', 'Value', true, 'ValueChangedFcn', @onParam);
place(cbIllum, r, [1 2]);

r = r + 1; lbl(g, 'Segmentacja', r, [1 2], true);
r = r + 1; lbl(g, 'Metoda:', r, 1);
ddSeg = uidropdown(g, 'Items', {'Kolor (Lab)', 'Otsu (jasność)', 'Lokalna (adapt.)'}, ...
    'ItemsData', {'color', 'otsu', 'adaptive'}, 'Value', 'color', 'ValueChangedFcn', @onParam);
place(ddSeg, r, 2);
r = r + 1; lbl(g, 'Czułość progu (k*sigma):', r, 1);
spK = uispinner(g, 'Limits', [2 20], 'Step', 1, 'Value', 6, 'ValueChangedFcn', @onParam); place(spK, r, 2);
r = r + 1; lbl(g, 'Min. różnica barwy dE:', r, 1);
spDE = uispinner(g, 'Limits', [2 40], 'Step', 1, 'Value', 7, 'ValueChangedFcn', @onParam); place(spDE, r, 2);
r = r + 1; cbEdge = uicheckbox(g, 'Text', 'Wskazówka krawędziowa (słaby kontrast)', 'Value', true, 'ValueChangedFcn', @onParam);
place(cbEdge, r, [1 2]);
r = r + 1; cbShadow = uicheckbox(g, 'Text', 'Usuwanie cieni', 'Value', true, 'ValueChangedFcn', @onParam);
place(cbShadow, r, [1 2]);

r = r + 1; lbl(g, 'Rozdzielanie stykających się', r, [1 2], true);
r = r + 1; cbSplit = uicheckbox(g, 'Text', 'Watershed (transformata odległości)', 'Value', true, 'ValueChangedFcn', @onParam);
place(cbSplit, r, [1 2]);
r = r + 1; lbl(g, 'Parametr h (0.05-0.6):', r, 1);
spH = uispinner(g, 'Limits', [0.05 0.6], 'Step', 0.05, 'Value', 0.2, 'ValueChangedFcn', @onParam); place(spH, r, 2);
r = r + 1; cbColEdge = uicheckbox(g, 'Text', 'Cięcie po krawędziach barwnych', 'Value', true, 'ValueChangedFcn', @onParam);
place(cbColEdge, r, [1 2]);
r = r + 1; cbMerge = uicheckbox(g, 'Text', 'Scalanie fragmentów (nadsegmentacja)', 'Value', true, 'ValueChangedFcn', @onParam);
place(cbMerge, r, [1 2]);

r = r + 1; lbl(g, 'Eliminacja błędnych detekcji', r, [1 2], true);
r = r + 1; lbl(g, 'Min. pole (x typowe):', r, 1);
spArea = uispinner(g, 'Limits', [0 1], 'Step', 0.05, 'Value', 0.25, 'ValueChangedFcn', @onParam); place(spArea, r, 2);
r = r + 1; lbl(g, 'Min. wypukłość:', r, 1);
spSol = uispinner(g, 'Limits', [0 1], 'Step', 0.05, 'Value', 0.6, 'ValueChangedFcn', @onParam); place(spSol, r, 2);
r = r + 1; lbl(g, 'Min. kontrast z tłem (dE):', r, 1);
spCon = uispinner(g, 'Limits', [0 40], 'Step', 1, 'Value', 8, 'ValueChangedFcn', @onParam); place(spCon, r, 2);
r = r + 1; cbBorder = uicheckbox(g, 'Text', 'Odrzucaj obiekty na krawędzi kadru', 'Value', false, 'ValueChangedFcn', @onParam);
place(cbBorder, r, [1 2]);
r = r + 1; cbCluster = uicheckbox(g, 'Text', 'Szacuj liczność skupisk', 'Value', true, 'ValueChangedFcn', @onParam);
place(cbCluster, r, [1 2]);

r = r + 1; lbl(g, 'Widok', r, [1 2], true);
r = r + 1; ddView = uidropdown(g, 'Items', viewItems, 'ItemsData', viewData, 'Value', 'wynik', ...
    'ValueChangedFcn', @(~, ~) redraw());
place(ddView, r, [1 2]);
r = r + 1; b = uibutton(g, 'Text', 'Wszystkie etapy (okno)', 'ButtonPushedFcn', @onStages);
place(b, r, [1 2]);
r = r + 1; b = uibutton(g, 'Text', 'Przywróć domyślne', 'ButtonPushedFcn', @onDefaults);
place(b, r, [1 2]);
r = r + 1; b = uibutton(g, 'Text', 'Zapisz wynik (PNG + CSV)...', 'ButtonPushedFcn', @onSave);
place(b, r, [1 2]);

% ---------------- obraz ----------------------------------------------------
ax = uiaxes(main);
ax.XTick = []; ax.YTick = [];
title(ax, 'Wczytaj obraz lub wygeneruj obraz testowy');
disableDefaultInteractivity(ax);

% ---------------- wyniki ---------------------------------------------------
rp = uipanel(main, 'Title', 'Wyniki analizy');
rg = uigridlayout(rp, [6 1]);
rg.RowHeight = {60, 70, 150, '1x', 150, 22};
lblCount = uilabel(rg, 'Text', 'Liczba tabletek: -', 'FontSize', 26, 'FontWeight', 'bold', ...
    'HorizontalAlignment', 'center');
lblInfo = uilabel(rg, 'Text', '', 'WordWrap', 'on', 'VerticalAlignment', 'top');
tblTypes = uitable(rg, 'ColumnName', {'Typ tabletki', 'Liczba'}, 'ColumnWidth', {'1x', 70}, ...
    'RowName', {});
tblObj = uitable(rg, 'ColumnName', {'Nr', 'Typ', 'Pole', 'Okrągł.', 'AR', 'Wypukł.', 'Kontrast', 'Uwagi'}, ...
    'ColumnWidth', {35, 140, 50, 50, 40, 50, 55, 90}, 'RowName', {}, ...
    'CellSelectionCallback', @onSelectObject);
axH = uiaxes(rg);
title(axH, 'Histogram pól obiektów'); xlabel(axH, 'pole [px]'); ylabel(axH, 'liczba');
lblLegend = uilabel(rg, 'Text', ['zielony/kolor - tabletka, żółty - skupisko, czerwony X - odrzucony, ' ...
    'niebieski + - pominięta (FN), czerwony O - fałszywa (FP)'], 'FontSize', 10, 'WordWrap', 'on'); %#ok<NASGU>

app.figure = fig;
app.analyze = @analyze;
if nargin > 0 && ~isempty(imageFile)
    loadImage(imageFile);
end

% ======================= CALLBACKI =========================================
    function onLoad(~, ~)
        [f, p] = uigetfile({'*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff', 'Obrazy'}, 'Wybierz zdjęcie tabletek');
        figure(fig);
        if isequal(f, 0), return; end
        loadImage(fullfile(p, f));
    end

    function loadImage(file)
        try
            I = imread(file);
        catch err
            uialert(fig, err.message, 'Błąd wczytywania');
            return;
        end
        S.I = I; S.gt = []; S.E = [];
        [~, n, e] = fileparts(file); S.name = [n e];
        analyze();
    end

    function onSynth(~, ~)
        [I, gt] = pillSynthImage(ddScen.Value, spSeed.Value);
        S.I = I; S.gt = gt;
        S.name = sprintf('test_%s_%d', ddScen.Value, spSeed.Value);
        analyze();
    end

    function onParam(~, ~)
        if ~isempty(S.I), analyze(); end
    end

    function onDefaults(~, ~)
        o = pillDefaultOptions();
        spMed.Value = o.medianSize; spGauss.Value = o.gaussSigma; cbIllum.Value = o.illumCorrection;
        ddSeg.Value = o.segMethod; spK.Value = o.noiseK; spDE.Value = o.minDeltaE;
        cbEdge.Value = o.useEdgeCue; cbShadow.Value = o.suppressShadows;
        cbSplit.Value = o.splitTouching; spH.Value = o.hFactor; cbColEdge.Value = o.useColorEdges;
        cbMerge.Value = o.mergeOversegmented; spArea.Value = o.minAreaFrac;
        spSol.Value = o.minSolidity; spCon.Value = o.minContrast;
        cbBorder.Value = o.removeBorder; cbCluster.Value = o.estimateClusters;
        onParam();
    end

    function o = currentOptions()
        o = pillDefaultOptions();
        o.medianSize = spMed.Value;  o.gaussSigma = spGauss.Value;
        o.illumCorrection = cbIllum.Value;
        o.segMethod = ddSeg.Value;   o.noiseK = spK.Value;  o.minDeltaE = spDE.Value;
        o.useEdgeCue = cbEdge.Value; o.suppressShadows = cbShadow.Value;
        o.splitTouching = cbSplit.Value; o.hFactor = spH.Value;
        o.useColorEdges = cbColEdge.Value; o.mergeOversegmented = cbMerge.Value;
        o.minAreaFrac = spArea.Value; o.minSolidity = spSol.Value; o.minContrast = spCon.Value;
        o.removeBorder = cbBorder.Value; o.estimateClusters = cbCluster.Value;
    end

    function analyze()
        if isempty(S.I), return; end
        d = uiprogressdlg(fig, 'Title', 'Analiza', 'Message', 'Przetwarzanie obrazu...', ...
            'Indeterminate', 'on');
        try
            S.R = pillCount(S.I, currentOptions());
            if ~isempty(S.gt), S.E = pillEvaluate(S.R, S.gt); else, S.E = []; end
            S.highlight = [];
        catch err
            close(d);
            uialert(fig, err.message, 'Błąd analizy');
            return;
        end
        close(d);
        updateResults();
        redraw();
    end

    function updateResults()
        R = S.R;
        lblCount.Text = sprintf('Liczba tabletek: %d', R.count);
        info = sprintf('Plik: %s | obiekty: %d, odrzucone: %d, skupiska: %d | próg = %.1f | czas %.2f s', ...
            S.name, numel(R.objects), numel(R.removed), ...
            sum([R.objects.IsCluster]), R.S.threshold, R.time);
        if ~isempty(S.E)
            E = S.E;
            info = sprintf(['%s\nPRAWDA: %d  |  błąd zliczania: %+d  |  TP=%d FP=%d FN=%d\n' ...
                'precyzja %.3f, czułość %.3f, F1 %.3f, kształt %.0f%%, kolor %.0f%%'], info, ...
                E.nGT, E.countErr, E.TP, E.FP, E.FN, E.precision, E.recall, E.F1, ...
                100 * E.shapeAcc, 100 * E.colorAcc);
            if E.countErr == 0, lblCount.FontColor = [0 0.5 0]; else, lblCount.FontColor = [0.8 0 0]; end
        else
            lblCount.FontColor = [0 0 0];
        end
        lblInfo.Text = info;
        tblTypes.Data = [R.typeNames(:), num2cell(R.typeCounts(:))];
        n = numel(R.objects);
        data = cell(n + numel(R.removed), 8);
        for k = 1:n
            o = R.objects(k);
            note = '';
            if o.IsCluster, note = o.Reason; end
            data(k, :) = {k, o.Type, o.Area, round(o.Circularity, 2), round(o.AspectRatio, 2), ...
                round(o.Solidity, 2), round(o.Contrast, 1), note};
        end
        for k = 1:numel(R.removed)
            o = R.removed(k);
            data(n + k, :) = {-k, 'ODRZUCONY', o.Area, round(o.Circularity, 2), ...
                round(o.AspectRatio, 2), round(o.Solidity, 2), round(o.Contrast, 1), o.Reason};
        end
        tblObj.Data = data;
        cla(axH);
        if n > 0
            histogram(axH, [R.objects.Area], 20);
            xline(axH, R.typical.area, 'r--', 'typowe');
        end
    end

    function redraw()
        if isempty(S.R), return; end
        pillVisualize(S.R, ax, ddView.Value, S.highlight);
        if strcmp(ddView.Value, 'wynik') && ~isempty(S.E)
            hold(ax, 'on');
            if ~isempty(S.E.fnPoints)
                plot(ax, S.E.fnPoints(:, 1), S.E.fnPoints(:, 2), 'b+', 'MarkerSize', 16, 'LineWidth', 2.5);
            end
            if ~isempty(S.E.fpPoints)
                plot(ax, S.E.fpPoints(:, 1), S.E.fpPoints(:, 2), 'ro', 'MarkerSize', 18, 'LineWidth', 2.5);
            end
            hold(ax, 'off');
        end
        ax.XTick = []; ax.YTick = [];
    end

    function onSelectObject(~, evt)
        if isempty(evt.Indices) || isempty(S.R), return; end
        k = tblObj.Data{evt.Indices(1, 1), 1};
        if k > 0, S.highlight = k; else, S.highlight = []; end
        ddView.Value = 'wynik';
        redraw();
        if k < 0
            c = S.R.removed(-k).Centroid;
            hold(ax, 'on'); plot(ax, c(1), c(2), 'mo', 'MarkerSize', 25, 'LineWidth', 3); hold(ax, 'off');
        end
    end

    function onStages(~, ~)
        if isempty(S.R), return; end
        pillShowStages(S.R);
    end

    function onSave(~, ~)
        if isempty(S.R), return; end
        [f, p] = uiputfile('*.png', 'Zapisz wynik', [S.name '_wynik.png']);
        figure(fig);
        if isequal(f, 0), return; end
        [~, base] = fileparts(f);
        imwrite(pillRenderOverlay(S.R, S.E), fullfile(p, f));
        R = S.R;
        if ~isempty(R.objects)
            o = R.objects;
            cen = reshape([o.Centroid], 2, [])';
            T = table((1:numel(o))', {o.Type}', {o.Shape}', {o.Color}', [o.Area]', ...
                [o.Perimeter]', [o.Circularity]', [o.AspectRatio]', [o.Solidity]', ...
                [o.Contrast]', [o.EstCount]', cen(:, 1), cen(:, 2), ...
                'VariableNames', {'Nr', 'Typ', 'Ksztalt', 'Kolor', 'Pole', 'Obwod', ...
                'Okraglosc', 'AR', 'Wypuklosc', 'Kontrast', 'Liczba', 'X', 'Y'});
            writetable(T, fullfile(p, [base '_obiekty.csv']), 'Delimiter', ';');
            T2 = table(R.typeNames(:), R.typeCounts(:), 'VariableNames', {'Typ', 'Liczba'});
            writetable(T2, fullfile(p, [base '_podsumowanie.csv']), 'Delimiter', ';');
        end
        uialert(fig, sprintf('Zapisano wynik w folderze:\n%s', p), 'Zapisano', 'Icon', 'success');
    end
end

% ======================= POMOCNICZE ========================================
function place(h, row, col)
h.Layout.Row = row;
h.Layout.Column = col;
end

function h = lbl(parent, txt, row, col, bold)
h = uilabel(parent, 'Text', txt);
if nargin > 4 && bold
    h.FontWeight = 'bold';
    h.FontColor = [0 0.3 0.6];
end
place(h, row, col);
end
