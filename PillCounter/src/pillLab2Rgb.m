function I = pillLab2Rgb(Lab)
%PILLLAB2RGB Konwersja CIE L*a*b* (D65) -> sRGB (double, 0..1, przycięte).
fy = (Lab(:,:,1) + 16) / 116;
fx = fy + Lab(:,:,2) / 500;
fz = fy - Lab(:,:,3) / 200;
X = 0.95047 * labFinv(fx); Y = labFinv(fy); Z = 1.08883 * labFinv(fz);
R =  3.2404542*X - 1.5371385*Y - 0.4985314*Z;
G = -0.9692660*X + 1.8760108*Y + 0.0415560*Z;
B =  0.0556434*X - 0.2040259*Y + 1.0572252*Z;
lin = min(max(cat(3, R, G, B), 0), 1);
I = 12.92 * lin;
m = lin > 0.0031308;
I(m) = 1.055 * lin(m) .^ (1/2.4) - 0.055;
I = min(max(I, 0), 1);
end

function t = labFinv(f)
d = 6/29;
t = 3*d^2 * (f - 4/29);
m = f > d;
t(m) = f(m) .^ 3;
end
