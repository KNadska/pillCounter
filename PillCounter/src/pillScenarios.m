function [names, descr] = pillScenarios()
%PILLSCENARIOS Lista scenariuszy eksperymentów (nazwa, opis).
list = {
  'separated',      'Rozdzielone, oświetlenie równomierne (bazowy)'
  'touching',       'Tabletki stykające się'
  'overlapping',    'Tabletki częściowo nakładające się'
  'heap',           'Gęste skupiska (styk + nakładanie)'
  'mixed_sizes',    'Bardzo różne rozmiary tabletek'
  'scored',         'Tabletki z rowkiem podziału'
  'gradient',       'Gradient oświetlenia'
  'vignette',       'Winietowanie (ciemne narożniki)'
  'lowlight',       'Słabe oświetlenie + silny szum'
  'shadows',        'Ostre cienie rzucane przez tabletki'
  'warm',           'Ciepłe światło (przebarwienie)'
  'dark_bg',        'Ciemne tło'
  'color_bg',       'Kolorowe (niebieskie) tło'
  'white_on_white', 'Białe tabletki na jasnym tle (niski kontrast)'
  'distractors',    'Zakłócenia: okruchy, włos, plamki'
};
names = list(:, 1)';
descr = list(:, 2)';
end
