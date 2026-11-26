function T = pillOtsu(D, floorValue, mask)
%PILLOTSU Próg Otsu dla mapy o dowolnym zakresie wartości (np. dE).
%   T = pillOtsu(D, floorValue, mask) - próg nie mniejszy niż floorValue,
%   wyznaczany z pikseli wskazanych maską (domyślnie wszystkie).
if nargin < 2, floorValue = 0; end
if nargin < 3 || isempty(mask), v = D(:); else, v = D(mask); end
v = v(isfinite(v));
if isempty(v), T = floorValue; return; end
v = sort(v);
vmax = v(max(1, round(0.995 * numel(v))));   % odporne maksimum (99.5 percentyl)
if vmax <= 0, T = floorValue; return; end
% histogram 256 przedziałów i maksymalizacja wariancji międzyklasowej
x = min(v / vmax, 1);
nb = 256;
h = accumarray(min(floor(x * (nb - 1)) + 1, nb), 1, [nb 1]);
p = h / sum(h);
w0 = cumsum(p);
mu = cumsum(p .* (0:nb-1)');
muT = mu(end);
sb = (muT * w0 - mu).^2 ./ max(w0 .* (1 - w0), eps);
[~, k] = max(sb);
level = (k - 1) / (nb - 1);
T = max(level * vmax, floorValue);
end
