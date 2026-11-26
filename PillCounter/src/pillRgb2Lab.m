function Lab = pillRgb2Lab(I)
%PILLRGB2LAB Konwersja sRGB (double, 0..1) -> CIE L*a*b* (D65).
%   Własna implementacja, aby kod działał bez Image Processing Toolbox
%   w wersji z rgb2lab (oraz w GNU Octave).
I = double(I);
lin = I / 12.92;
m = I > 0.04045;
lin(m) = ((I(m) + 0.055) / 1.055) .^ 2.4;
R = lin(:,:,1); G = lin(:,:,2); B = lin(:,:,3);
X = (0.4124564*R + 0.3575761*G + 0.1804375*B) / 0.95047;
Y = (0.2126729*R + 0.7151522*G + 0.0721750*B);
Z = (0.0193339*R + 0.1191920*G + 0.9503041*B) / 1.08883;
fx = labF(X); fy = labF(Y); fz = labF(Z);
Lab = cat(3, 116*fy - 16, 500*(fx - fy), 200*(fy - fz));
end

function f = labF(t)
d = 6/29;
f = t / (3*d^2) + 4/29;
m = t > d^3;
f(m) = t(m) .^ (1/3);
end
