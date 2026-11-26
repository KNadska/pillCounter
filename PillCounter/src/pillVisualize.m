function pillVisualize(R, ax, view, highlight)
%PILLVISUALIZE Wizualizacja wyników na osiach ax.
%   pillVisualize(R, ax, view)
%   view: 'wynik' (domyślnie), 'oryginal', 'korekcja', 'cechy', 'maska',
%         'odleglosc', 'watershed'
%   highlight - (opcjonalnie) numer obiektu do wyróżnienia
if nargin < 2 || isempty(ax), figure; ax = gca; end
if nargin < 3 || isempty(view), view = 'wynik'; end
if nargin < 4, highlight = []; end
cla(ax);
switch lower(view)
    case 'oryginal'
        imshow(R.image, 'Parent', ax); title(ax, 'Obraz wejściowy');
    case 'korekcja'
        imshow(R.P.corrected, 'Parent', ax); title(ax, 'Po filtracji i korekcji oświetlenia');
    case 'cechy'
        imshow(mat2gray(R.S.featureMap), 'Parent', ax);
        title(ax, sprintf('Mapa różnicy od tła (próg = %.1f)', R.S.threshold));
    case 'maska'
        M = double(cat(3, R.S.mask, R.S.mask, R.S.mask));
        M(:,:,1) = max(M(:,:,1), 0.8 * R.S.shadowMask);
        imshow(M, 'Parent', ax); title(ax, 'Maska binarna po morfologii (czerwony = usunięty cień)');
    case 'odleglosc'
        imshow(R.split.dist, [], 'Parent', ax); hold(ax, 'on');
        [r, c] = find(bwmorph(R.split.markers, 'shrink', Inf));
        plot(ax, c, r, 'r+', 'MarkerSize', 6, 'LineWidth', 1);
        hold(ax, 'off');
        title(ax, 'Znormalizowana transformata odległości + markery h-maksimów');
    case 'watershed'
        imshow(labelColors(R.labelsRaw), 'Parent', ax);
        title(ax, sprintf('Segmentacja watershed (%d obszarów)', max(R.labelsRaw(:))));
    otherwise
        imshow(R.image, 'Parent', ax); hold(ax, 'on');
        types = R.typeNames;
        cmap = typeColormap(max(1, numel(types)));
        for k = 1:numel(R.objects)
            o = R.objects(k);
            ti = find(strcmp(types, o.Type), 1);
            B = bwboundaries(R.labels == k, 8, 'noholes');
            for b = 1:numel(B)
                if o.IsCluster, ls = '--'; col = [1 1 0]; else, ls = '-'; col = cmap(ti, :); end
                lw = 1.5; if ~isempty(highlight) && highlight == k, lw = 3.5; end
                plot(ax, B{b}(:,2), B{b}(:,1), ls, 'Color', col, 'LineWidth', lw);
            end
            txt = sprintf('%d', k);
            if o.IsCluster, txt = sprintf('%d (x%d)', k, o.EstCount); end
            text(ax, o.Centroid(1), o.Centroid(2), txt, 'Color', 'w', 'FontSize', 8, ...
                'FontWeight', 'bold', 'HorizontalAlignment', 'center', ...
                'BackgroundColor', [0 0 0], 'Margin', 0.5);
        end
        for k = 1:numel(R.removed)
            c = R.removed(k).Centroid;
            plot(ax, c(1), c(2), 'rx', 'MarkerSize', 8, 'LineWidth', 1.5);
        end
        hold(ax, 'off');
        title(ax, sprintf('Wykryto tabletek: %d   (odrzucono obiektów: %d)', R.count, numel(R.removed)));
end
end

function C = typeColormap(n)
base = [0 1 0; 0 0.8 1; 1 0.5 0; 1 0 1; 0.6 1 0.2; 0.3 0.5 1; 1 0.85 0.3; ...
        0 1 0.7; 1 0.4 0.6; 0.7 0.7 1; 0.8 0.6 0.2; 0.5 1 1];
C = base(mod(0:n-1, size(base, 1)) + 1, :);
end

function RGB = labelColors(L)
n = max(L(:));
rand('state', 7); %#ok<RAND>
cm = [0 0 0; 0.25 + 0.75 * rand(max(n, 1), 3)];
RGB = reshape(cm(L(:) + 1, :), [size(L) 3]);
end
