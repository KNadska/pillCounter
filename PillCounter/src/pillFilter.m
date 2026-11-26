function [kept, removed, L, typ] = pillFilter(stats, L, opts)
%PILLFILTER Eliminacja błędnych detekcji i szacowanie liczności skupisk.
%   [kept, removed, L, typ] = pillFilter(stats, L, opts)
%   Obiekt jest odrzucany, gdy:
%     - pole < max(minAreaAbs, minAreaFrac * typowe pole)   (okruchy, szum)
%     - wypukłość < minSolidity                               (nieregularne zakłócenia)
%     - szerokość < minWidthFrac * typowa szerokość           (włosy, nitki, rysy)
%     - średni kontrast z tłem < minContrast i słaby kontur   (cienie, refleksy)
%     - dotyka krawędzi kadru (opcjonalnie)
%   Typowe pole wyznaczane jest odpornie: mediana pól obiektów wypukłych.
%   Obiekty duże i niewypukłe (skupiska, których nie udało się rozdzielić)
%   dostają EstCount = round(pole / typowe pole).

typ = struct('area', 0, 'width', 0);
if isempty(stats)
    kept = stats; removed = stats; return;
end
for k = 1:numel(stats)
    stats(k).EstCount = 1;
    stats(k).Reason = '';
    stats(k).IsCluster = false;
end
A = [stats.Area];
sol = [stats.Solidity];
wid = [stats.MinorAxisLength];
con = [stats.Contrast];
good = A >= opts.minAreaAbs & sol > 0.9 & (con >= opts.minContrast | [stats.EdgeContrast] >= opts.minEdgeContrast);
if nnz(good) < 3, good = A >= opts.minAreaAbs; end
if ~any(good), good = true(size(A)); end
% typowe pole: mediana pól "dobrych" obiektów, ale obcięta od dołu, aby
% liczne okruchy nie zaniżały wartości
ag = sort(A(good));
typ.area = median(ag(ag >= 0.3 * ag(end)));
typ.width = median(wid(good & A >= 0.3 * max(A(good))));

keep = true(size(A));
for k = 1:numel(stats)
    reason = '';
    if A(k) < max(opts.minAreaAbs, opts.minAreaFrac * typ.area)
        reason = 'za mały';
    elseif sol(k) < opts.minSolidity
        reason = 'nieregularny kształt';
    elseif wid(k) < opts.minWidthFrac * typ.width
        reason = 'zbyt cienki';
    elseif con(k) < opts.minContrast && stats(k).EdgeContrast < opts.minEdgeContrast
        reason = 'niski kontrast';
    elseif opts.removeBorder && stats(k).TouchesBorder
        reason = 'na krawędzi kadru';
    end
    if ~isempty(reason)
        keep(k) = false;
        stats(k).Reason = reason;
        stats(k).EstCount = 0;
    elseif opts.estimateClusters && A(k) > opts.clusterAreaFrac * typ.area && ...
            sol(k) < opts.clusterMaxSolidity
        stats(k).EstCount = max(2, round(A(k) / typ.area));
        stats(k).IsCluster = true;
        stats(k).Reason = sprintf('skupisko ~%d', stats(k).EstCount);
    end
end
kept = stats(keep);
removed = stats(~keep);

% nowa mapa etykiet: tylko zaakceptowane obiekty, numeracja 1..N
Lnew = zeros(size(L));
for k = 1:numel(kept)
    Lnew(kept(k).PixelIdxList) = k;
    kept(k).Label = k;
end
L = Lnew;
end
