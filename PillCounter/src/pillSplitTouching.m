function [L, info] = pillSplitTouching(BW, opts, P)
%PILLSPLITTOUCHING Rozdzielanie stykających się / nakładających tabletek.
%   [L, info] = pillSplitTouching(BW, opts, P)
%   Algorytm:
%     0. (opcjonalnie, gdy podano P) cięcie maski wzdłuż silnych krawędzi
%        barwnych (gradient w Lab) - rozdziela tabletki o różnych kolorach,
%     1. transformata odległości D = bwdist(~BW) (wygładzona),
%     2. normalizacja D w każdym spójnym obszarze przez jego promień wpisany
%        (dzięki temu próg h działa tak samo dla małych i dużych tabletek),
%     3. markery = rozszerzone h-maksima (imextendedmax) mapy znormalizowanej,
%     4. watershed na -D z narzuconymi minimami w markerach,
%     5. (opcjonalnie) scalanie fragmentów nadsegmentowanych, których suma
%        tworzy wypukły obiekt o typowym rozmiarze tabletki i podobnej barwie
%        (lub kształt kapsułki - kapsułki dwukolorowe).
if nargin < 3, P = []; end
BW = logical(BW);
info = struct('dist', zeros(size(BW)), 'markers', false(size(BW)), 'nMerged', 0, ...
              'edges', false(size(BW)));
if ~any(BW(:)), L = zeros(size(BW)); return; end
if ~opts.splitTouching
    L = bwlabel(BW, 8);
    return;
end

% krawędzie barwne wewnątrz maski
BWc = BW;
if opts.useColorEdges && ~isempty(P)
    sob = fspecial('sobel') / 8;
    G2 = zeros(size(BW));
    for c = 1:3
        ch = P.Lab(:,:,c);
        G2 = G2 + imfilter(ch, sob, 'replicate').^2 + imfilter(ch, sob', 'replicate').^2;
    end
    E = sqrt(G2) > opts.edgeThreshold & imerode(BW, ones(5));
    E = bwareaopen(E, 8);
    info.edges = E;
    BWc = BW & ~E;
    BWc = imopen(BWc, ones(3));
end

D = bwdist(~BWc);
D = imfilter(D, fspecial('gaussian', 7, 1.2), 'replicate');
D(~BWc) = 0;
CC = bwlabel(BWc, 8);
n = max(CC(:));
in = BWc & CC > 0;
rmax = accumarray(CC(in), D(in), [n 1], @max);
Dn = zeros(size(D));
Dn(in) = D(in) ./ max(rmax(CC(in)), eps);

markers = imextendedmax(Dn, opts.hFactor) & BWc;
Lw = watershed(imimposemin(-Dn, markers));
Lw = double(Lw);
Lw(~BW) = 0;
L = relabel(Lw);

% obszary bez linii podziału, które watershed mógł "zgubić" (brak markera)
lost = BW & ~imreconstruct(L > 0, BW);
if any(lost(:))
    Ll = bwlabel(lost, 8);
    L(lost) = Ll(lost) + max(L(:));
end

nMerged = 0;
if opts.mergeOversegmented
    [L, nMerged] = mergeFragments(L, BW, P, opts);
end
info.dist = Dn;
info.markers = markers;
info.nMerged = nMerged;
end

% ------------------------------------------------------------------------
function L = relabel(L)
u = unique(L(:));
u = u(u > 0);
map = zeros(max([u; 0]) + 1, 1);
map(u + 1) = 1:numel(u);
L = map(L + 1);
end

function [L, nMerged] = mergeFragments(L, BW, P, opts)
% Scalanie dwóch sąsiednich fragmentów, jeśli:
%   - wypukłość (Solidity) sumy >= 0.95 (suma wygląda jak jedna tabletka),
%   - fragmenty o podobnej barwie (dE < 18): większy < 0.8 * typowe pole
%     i suma <= 1.3 * typowe pole (np. tabletka przecięta rowkiem),
%   - fragmenty o różnej barwie: suma ma kształt kapsułki (AR >= ovalMaxAR)
%     a fragmenty są porównywalne - połówki kapsułki dwukolorowej.
nMerged = 0;
for pass = 1:10
    st = regionprops(L, 'Area', 'BoundingBox');
    n = numel(st);
    if n < 2, return; end
    areas = [st.Area];
    typ = median(areas(areas > 0));
    used = false(1, n);
    mergedAny = false;
    for i = 1:n
        if used(i) || areas(i) == 0 || areas(i) >= 1.1 * typ, continue; end
        [r1, r2, c1, c2] = bboxRange(st(i).BoundingBox, size(L), 3);
        sub = L(r1:r2, c1:c2);
        mi = sub == i;
        nb = unique(sub(imdilate(mi, ones(5)) & sub > 0 & ~mi));
        best = 0; bestSol = 0;
        for j = nb(:)'
            if used(j) || areas(j) >= 1.1 * typ || areas(i) + areas(j) > 2.2 * typ, continue; end
            [s, dE] = pairProps(L, BW, P, i, j, st);
            if isempty(s), continue; end
            ar = s.MajorAxisLength / max(s.MinorAxisLength, eps);
            ratio = min(areas(i), areas(j)) / max(areas(i), areas(j));
            if dE < 18
                % ta sama barwa: fragment jednej tabletki (np. rowek podziału)
                ok = max(areas(i), areas(j)) < 0.8 * typ && areas(i) + areas(j) <= 1.3 * typ;
            else
                % różne barwy: tylko połówki kapsułki dwukolorowej
                ok = ar >= opts.ovalMaxAR && ar <= 4 && ratio >= 0.35;
            end
            if ~ok, continue; end
            if s.Solidity > bestSol
                bestSol = s.Solidity; best = j;
            end
        end
        if best > 0 && bestSol >= 0.95
            u = mergeMask(L, BW, i, best);
            L(u) = i;
            L(L == best) = i;
            used([i best]) = true;
            nMerged = nMerged + 1;
            mergedAny = true;
        end
    end
    if ~mergedAny, return; end
    L = relabel(L);
end
end

function [s, dE] = pairProps(L, BW, P, i, j, st)
% cechy sumy dwóch fragmentów (liczone w przycięciu do wspólnego prostokąta)
bb = [st(i).BoundingBox; st(j).BoundingBox];
c1 = max(1, floor(min(bb(:,1))) - 2); r1 = max(1, floor(min(bb(:,2))) - 2);
c2 = min(size(L, 2), ceil(max(bb(:,1) + bb(:,3))) + 2);
r2 = min(size(L, 1), ceil(max(bb(:,2) + bb(:,4))) + 2);
Ls = L(r1:r2, c1:c2);
u = mergeMask(Ls, BW(r1:r2, c1:c2), i, j);
s = regionprops(double(u), 'Solidity', 'MajorAxisLength', 'MinorAxisLength');
if isempty(s), return; end
s = s(1);
dE = 0;
if ~isempty(P)
    dE = meanLabDist(P.Lab(r1:r2, c1:c2, :), Ls == i, Ls == j);
end
end

function u = mergeMask(L, BW, i, j)
mi = L == i; mj = L == j;
u = mi | mj | (imdilate(mi, ones(3)) & imdilate(mj, ones(3)) & BW);
end

function [r1, r2, c1, c2] = bboxRange(bb, sz, pad)
c1 = max(1, floor(bb(1)) - pad); r1 = max(1, floor(bb(2)) - pad);
c2 = min(sz(2), ceil(bb(1) + bb(3)) + pad); r2 = min(sz(1), ceil(bb(2) + bb(4)) + pad);
end

function d = meanLabDist(Lab, m1, m2)
v = zeros(2, 3);
for c = 1:3
    ch = Lab(:,:,c);
    v(1, c) = mean(ch(m1)); v(2, c) = mean(ch(m2));
end
d = sqrt(sum((v(1,:) - v(2,:)).^2));
end
