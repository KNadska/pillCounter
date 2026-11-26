function stats = pillClassify(stats, opts)
%PILLCLASSIFY Klasyfikacja kształtu, koloru i rozmiaru wykrytych tabletek.
%   Kształt (współczynnik wydłużenia AR = oś główna / oś mała):
%     AR < roundMaxAR -> 'okrągła', AR < ovalMaxAR -> 'owalna', inaczej 'podłużna'.
%   Kolor: nazwa barwy średniej; dla obiektów podłużnych porównywane są
%   połówki - jeśli dE między nimi > bicolorDeltaE, kapsułka jest dwukolorowa.
%   Typ = kształt + kolor, np. 'okrągła biała', 'podłużna czerwona/biała'.
if isempty(stats), return; end
areas = [stats.Area];
single = ~[stats.IsCluster];
if any(single), med = median(areas(single)); else, med = median(areas); end
for k = 1:numel(stats)
    ar = stats(k).AspectRatio;
    if stats(k).IsCluster
        shape = 'skupisko';
    elseif ar < opts.roundMaxAR
        shape = 'okrągła';
    elseif ar < opts.ovalMaxAR
        shape = 'owalna';
    else
        shape = 'podłużna';
    end
    color = pillColorName(stats(k).MeanRGB);
    if ar >= opts.ovalMaxAR && ~stats(k).IsCluster
        hl = stats(k).HalfLab;
        if sqrt(sum((hl(1,:) - hl(2,:)).^2)) > opts.bicolorDeltaE
            c = sort({pillColorName(stats(k).HalfRGB(1,:)), pillColorName(stats(k).HalfRGB(2,:))});
            if ~strcmp(c{1}, c{2}), color = [c{1} '/' c{2}]; end
        end
    end
    rel = stats(k).Area / med;
    if rel < 0.6, sz = 'mała'; elseif rel > 1.6, sz = 'duża'; else, sz = 'średnia'; end
    stats(k).Shape = shape;
    stats(k).Color = color;
    stats(k).SizeClass = sz;
    stats(k).Type = [shape ' ' color];
end
end
