function R = pillCount(I, opts)
%PILLCOUNT Pełny potok wykrywania i zliczania tabletek na obrazie.
%   R = pillCount(I)         - obraz RGB / w skali szarości (dowolny typ)
%   R = pillCount(I, opts)   - z parametrami (patrz pillDefaultOptions)
%
%   Etapy:
%     1. filtracja (mediana, Gauss)                      -> pillPreprocess
%     2. model tła i korekcja oświetlenia               -> pillPreprocess
%     3. binaryzacja + morfologia + usuwanie cieni      -> pillSegment
%     4. rozdzielanie stykających się tabletek          -> pillSplitTouching
%     5. cechy kształtu i koloru                        -> pillFeatures
%     6. eliminacja błędnych detekcji, skupiska         -> pillFilter
%     7. klasyfikacja typu tabletki                     -> pillClassify
%
%   Wynik R:
%     R.count        - liczba tabletek (z uwzględnieniem szacunku skupisk)
%     R.objects      - struktura z cechami zaakceptowanych obiektów
%     R.removed      - obiekty odrzucone (z polem Reason)
%     R.labels       - mapa etykiet zaakceptowanych obiektów
%     R.typeNames / R.typeCounts - zestawienie liczności według typu
%     R.image, R.P, R.S, R.split - obraz roboczy i wyniki pośrednie

if nargin < 2 || isempty(opts), opts = pillDefaultOptions(); end
t0 = tic;
I = im2double(I);
if size(I, 3) == 1, I = repmat(I, [1 1 3]); end
if size(I, 3) > 3, I = I(:,:,1:3); end
scale = 1;
if opts.workMaxSize > 0 && max(size(I, 1), size(I, 2)) > opts.workMaxSize
    scale = opts.workMaxSize / max(size(I, 1), size(I, 2));
    I = min(max(imresize(I, scale), 0), 1);
end
% parametry wyrażone w pikselach skaluje się proporcjonalnie do obrazu
P = pillPreprocess(I, opts);
[BW, S] = pillSegment(P, opts);
[L0, split] = pillSplitTouching(BW, opts, P);
stats = pillFeatures(L0, P);
[kept, removed, L, typ] = pillFilter(stats, L0, opts);
kept = pillClassify(kept, opts);

R.image    = I;
R.scale    = scale;
R.opts     = opts;
R.P        = P;
R.S        = S;
R.split    = split;
R.labelsRaw = L0;
R.labels   = L;
R.objects  = kept;
R.removed  = removed;
R.typical  = typ;
if isempty(kept)
    R.count = 0; R.typeNames = {}; R.typeCounts = [];
else
    R.count = sum([kept.EstCount]);
    [R.typeNames, ~, j] = unique({kept.Type});
    R.typeCounts = accumarray(j(:), [kept.EstCount]', [numel(R.typeNames) 1])';
    [R.typeCounts, o] = sort(R.typeCounts, 'descend');
    R.typeNames = R.typeNames(o);
end
R.time = toc(t0);
end
