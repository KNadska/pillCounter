function stats = pillFeatures(L, P)
%PILLFEATURES Cechy kształtu i koloru każdego obiektu w mapie etykiet L.
%   Kształt: pole, obwód, okrągłość 4*pi*A/P^2, osie elipsy, współczynnik
%   wydłużenia AR, mimośród, wypukłość (Solidity), wypełnienie (Extent).
%   Kolor:   średnie RGB, Lab, HSV, kontrast z tłem (średnie dE), barwy
%            obu połówek obiektu wzdłuż osi głównej (wykrywanie kapsułek
%            dwukolorowych), kontrast konturu EdgeContrast (90. percentyl
%            gradientu na obwodzie / próg krawędzi).

props = {'Area', 'Centroid', 'BoundingBox', 'MajorAxisLength', 'MinorAxisLength', ...
         'Eccentricity', 'Orientation', 'Perimeter', 'Solidity', 'Extent', ...
         'EquivDiameter', 'PixelIdxList'};
stats = regionprops(L, props{:});
[H, W] = size(L);
J = P.filtered;
Rch = J(:,:,1); Gch = J(:,:,2); Bch = J(:,:,3);
Lc = P.Lab(:,:,1); Ac = P.Lab(:,:,2); Bc = P.Lab(:,:,3);
for k = 1:numel(stats)
    idx = stats(k).PixelIdxList;
    stats(k).Label = k;
    if isempty(idx)
        stats(k).Area = 0;
        stats(k).Circularity = 0; stats(k).AspectRatio = 1;
        stats(k).MeanRGB = [0 0 0]; stats(k).MeanLab = [0 0 0]; stats(k).MeanHSV = [0 0 0];
        stats(k).Contrast = 0; stats(k).EdgeContrast = 0; stats(k).HalfLab = zeros(2, 3); stats(k).HalfRGB = zeros(2, 3);
        stats(k).TouchesBorder = false;
        continue;
    end
    per = max(stats(k).Perimeter, eps);
    stats(k).Circularity = min(1, 4 * pi * stats(k).Area / per^2);
    stats(k).AspectRatio = stats(k).MajorAxisLength / max(stats(k).MinorAxisLength, eps);
    rgb = [mean(Rch(idx)), mean(Gch(idx)), mean(Bch(idx))];
    stats(k).MeanRGB = rgb;
    stats(k).MeanLab = [mean(Lc(idx)), mean(Ac(idx)), mean(Bc(idx))];
    hsv = rgb2hsv(reshape(rgb, 1, 1, 3));
    stats(k).MeanHSV = hsv(:)';
    stats(k).Contrast = mean(P.deltaE(idx));
    % siła krawędzi na obwodzie obiektu (kontrast konturowy)
    bb = stats(k).BoundingBox;
    c1 = max(1, floor(bb(1)) - 1); r1 = max(1, floor(bb(2)) - 1);
    c2 = min(W, ceil(bb(1) + bb(3)) + 1); r2 = min(H, ceil(bb(2) + bb(4)) + 1);
    sub = L(r1:r2, c1:c2) == k;
    per = sub & ~imerode(sub, ones(3));
    per = imdilate(per, ones(5));
    Gs = P.gradL(r1:r2, c1:c2);
    gv = sort(Gs(per));
    stats(k).EdgeContrast = gv(max(1, round(0.9 * numel(gv)))) / P.gradThreshold;

    % połówki wzdłuż osi głównej
    [r, c] = ind2sub([H W], idx);
    th = stats(k).Orientation * pi / 180;
    proj = (c - stats(k).Centroid(1)) * cos(th) - (r - stats(k).Centroid(2)) * sin(th);
    hl = zeros(2, 3); hr = zeros(2, 3);
    halves = {proj < -0.15 * stats(k).MajorAxisLength, proj > 0.15 * stats(k).MajorAxisLength};
    for h = 1:2
        s = idx(halves{h});
        if isempty(s), s = idx; end
        hl(h, :) = [mean(Lc(s)), mean(Ac(s)), mean(Bc(s))];
        hr(h, :) = [mean(Rch(s)), mean(Gch(s)), mean(Bch(s))];
    end
    stats(k).HalfLab = hl;
    stats(k).HalfRGB = hr;
    bb = stats(k).BoundingBox;
    stats(k).TouchesBorder = bb(1) < 1.5 || bb(2) < 1.5 || ...
        bb(1) + bb(3) > W - 0.5 || bb(2) + bb(4) > H - 0.5;
end
end
