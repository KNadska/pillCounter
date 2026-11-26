function name = pillColorName(rgb)
%PILLCOLORNAME Nazwa barwy (po polsku) dla średniego koloru RGB (0..1).
hsv = rgb2hsv(reshape(double(rgb), 1, 1, 3));
h = hsv(1) * 360; s = hsv(2); v = hsv(3);
if v < 0.18
    name = 'czarna';
elseif s < 0.20
    if v > 0.62, name = 'biała';
    elseif v < 0.28, name = 'czarna';
    else, name = 'szara';
    end
elseif h < 15 || h >= 335
    if s < 0.50 && v > 0.65, name = 'różowa';
    elseif v < 0.45, name = 'brązowa';
    else, name = 'czerwona';
    end
elseif h < 45
    if v < 0.62, name = 'brązowa'; else, name = 'pomarańczowa'; end
elseif h < 70
    name = 'żółta';
elseif h < 165
    name = 'zielona';
elseif h < 255
    name = 'niebieska';
elseif h < 295
    name = 'fioletowa';
else
    name = 'różowa';
end
end
