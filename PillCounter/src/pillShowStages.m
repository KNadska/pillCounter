function fig = pillShowStages(R)
%PILLSHOWSTAGES Okno z wszystkimi etapami przetwarzania (do raportu).
fig = figure('Name', 'Etapy przetwarzania', 'NumberTitle', 'off', 'Color', 'w', ...
             'Position', [60 60 1500 760]);
views = {'oryginal', 'korekcja', 'cechy', 'maska', 'odleglosc', 'watershed', 'wynik'};
for k = 1:numel(views)
    ax = subplot(2, 4, k);
    pillVisualize(R, ax, views{k});
    set(get(ax, 'Title'), 'FontSize', 8);
end
ax = subplot(2, 4, 8);
if ~isempty(R.objects)
    hist(ax, [R.objects.Area], 20);
    xlabel(ax, 'pole [px]'); ylabel(ax, 'liczba obiektów');
end
title(ax, sprintf('Rozkład pól (typowe pole = %.0f px)', R.typical.area), 'FontSize', 8);
end
