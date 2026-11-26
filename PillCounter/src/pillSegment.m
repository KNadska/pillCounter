function [BW, S] = pillSegment(P, opts)
%PILLSEGMENT Binaryzacja + operacje morfologiczne.
%   [BW, S] = pillSegment(P, opts), gdzie P pochodzi z pillPreprocess.
%   Metody (opts.segMethod):
%     'color'    - próg na mapie odległości barwnej dE od modelu tła; próg
%                  wyznaczany ze statystyki szumu tła (mediana + k*sigma,
%                  opts.thresholdMode='noise') lub metodą Otsu ('otsu')
%     'otsu'     - próg Otsu na różnicy jasności |L - L_tła| (skala szarości)
%     'adaptive' - progowanie lokalne (różnica od średniej lokalnej jasności)
%   S zawiera mapę cech, próg, maskę cieni i maski pośrednie.

[H, W] = size(P.deltaE);
switch lower(opts.segMethod)
    case 'color'
        D = P.deltaE;
        T = chooseThreshold(D, P.bgMask, opts, opts.minDeltaE);
    case 'otsu'
        D = abs(P.dL);
        T = pillOtsu(D, 0.8 * opts.minDeltaE) * opts.thresholdScale;
    case 'adaptive'
        G = P.Lab(:,:,1);
        w = opts.adaptiveWindow;
        if w <= 0, w = round(min(H, W) / 5); end
        w = w + (mod(w, 2) == 0);
        M = imfilter(G, ones(w) / w^2, 'replicate');
        D = abs(G - M) + 0.5 * P.dChroma;
        T = pillOtsu(D, 0.6 * opts.minDeltaE) * opts.thresholdScale;
    otherwise
        error('pillSegment:method', 'Nieznana metoda segmentacji: %s', opts.segMethod);
end
BW0 = D > T;

% wskazówka krawędziowa: obiekty o niskim kontraście barwnym (np. białe
% tabletki na jasnym tle) mają zwykle zamknięty kontur - wypełniamy go
edgeObj = false(H, W);
if opts.useEdgeCue
    G = P.gradL; Te = P.gradThreshold;
    Ed = bwareaopen(G > Te, 15);
    Ed = imclose(Ed, strel('disk', 1, 0));
    filled = imfill(Ed, 'holes');
    edgeObj = imopen(filled & ~Ed, strel('disk', 2, 0));
    edgeObj = imdilate(edgeObj, strel('disk', 1, 0)) & filled;
    BW0 = BW0 | edgeObj;
end

% usuwanie cieni: piksele ciemniejsze od tła, ale o tej samej chromatyczności
shadow = false(H, W);
if opts.suppressShadows && ~strcmpi(opts.segMethod, 'adaptive')
    shadow = P.dL < -opts.minDeltaE & P.ratioL > 0.30 & ...
             P.dChroma < max(6, 0.25 * abs(P.dL));
    BW0 = BW0 & ~shadow;
end

% operacje morfologiczne
BW = BW0;
if opts.openRadius > 0,  BW = imopen(BW, strel('disk', opts.openRadius, 0)); end
BW = imfill(BW, 'holes');
if opts.closeRadius > 0, BW = imclose(BW, strel('disk', opts.closeRadius, 0)); end
BW = imfill(BW, 'holes');
BW = bwareaopen(BW, max(1, round(opts.minAreaAbs / 2)));

S.featureMap = D;
S.threshold  = T;
S.rawMask    = D > T;
S.shadowMask = shadow;
S.edgeObjects = edgeObj;
S.mask       = BW;
end

function T = chooseThreshold(D, bgMask, opts, floorValue)
if strcmpi(opts.thresholdMode, 'otsu') || nnz(bgMask) < 100
    T = pillOtsu(D, floorValue);
else
    v = D(bgMask);
    mu = median(v);
    sigma = 1.4826 * median(abs(v - mu));
    T = max(mu + opts.noiseK * sigma, floorValue);
end
T = T * opts.thresholdScale;
end
