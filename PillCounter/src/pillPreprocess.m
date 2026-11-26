function P = pillPreprocess(I, opts)
%PILLPREPROCESS Filtracja i modelowanie tła (korekcja oświetlenia).
%   P = pillPreprocess(I, opts) dla obrazu RGB (double 0..1) zwraca:
%     P.filtered   - obraz po filtracji medianowej i Gaussa
%     P.Lab        - obraz w przestrzeni CIE L*a*b*
%     P.bgModel    - model tła (H x W x 3, Lab) - powierzchnia wielomianowa
%     P.deltaE     - odległość barwna każdego piksela od modelu tła
%     P.dL         - różnica jasności L - L_tła
%     P.dChroma    - różnica chromatyczności sqrt(da^2 + db^2)
%     P.corrected  - obraz RGB po wyrównaniu oświetlenia (do wizualizacji)
%     P.bgMask     - piksele użyte do estymacji tła

[H, W, ~] = size(I);
J = I;

% 1) filtr medianowy - usuwa szum impulsowy, zachowuje krawędzie
m = round(opts.medianSize);
if m >= 3
    if mod(m, 2) == 0, m = m + 1; end
    for c = 1:3
        J(:,:,c) = medfilt2(J(:,:,c), [m m], 'symmetric');
    end
end
% 2) filtr Gaussa - wygładzenie szumu gaussowskiego / tekstury tła
if opts.gaussSigma > 0
    s = opts.gaussSigma;
    g = fspecial('gaussian', 2*ceil(3*s) + 1, s);
    J = imfilter(J, g, 'replicate');
end

Lab = pillRgb2Lab(J);

% 3) wstępny model tła: mediana z pasa brzegowego kadru
b = max(3, round(0.03 * min(H, W)));
border = false(H, W);
border([1:b, H-b+1:H], :) = true;
border(:, [1:b, W-b+1:W]) = true;
model = constantModel(Lab, border);
dE = labDistance(Lab, model);
bgMask = border;

% 4) iteracyjne udoskonalanie: pewne tło -> dopasowanie powierzchni
if opts.illumCorrection, nIter = 3; else, nIter = 2; end
for it = 1:nIter
    T = pillOtsu(dE, opts.minDeltaE);
    cand = dE < 0.6 * T;
    cand = imerode(cand, strel('disk', 3, 0));
    if nnz(cand) < 0.05 * H * W
        break;                         % za mało tła - zostaw poprzedni model
    end
    bgMask = cand;
    if opts.illumCorrection
        model = surfaceModel(Lab, bgMask, opts.illumPolyOrder);
    else
        model = constantModel(Lab, bgMask);
    end
    dE = labDistance(Lab, model);
end

% gradient jasności (Sobel) i próg krawędzi z szumu tła
sob = fspecial('sobel') / 8;
Lc = Lab(:,:,1);
G = sqrt(imfilter(Lc, sob, 'replicate').^2 + imfilter(Lc, sob', 'replicate').^2);
g = G(bgMask);
if numel(g) > 100
    mu = median(g); sg = 1.4826 * median(abs(g - mu));
    Te = max(mu + opts.edgeNoiseK * sg, 0.5);
else
    Te = pillOtsu(G, 0.5);
end
P.gradL = G;
P.gradThreshold = Te;

P.filtered = J;
P.Lab      = Lab;
P.bgModel  = model;
P.deltaE   = dE;
P.dL       = Lab(:,:,1) - model(:,:,1);
P.dChroma  = sqrt((Lab(:,:,2) - model(:,:,2)).^2 + (Lab(:,:,3) - model(:,:,3)).^2);
P.ratioL   = Lab(:,:,1) ./ max(model(:,:,1), 1);
P.bgMask   = bgMask;
P.bgMean   = reshape([mean2(model(:,:,1)), mean2(model(:,:,2)), mean2(model(:,:,3))], 1, 1, 3);
LabC = Lab - model + repmat(P.bgMean, H, W);
P.corrected = pillLab2Rgb(LabC);
end

% ------------------------------------------------------------------------
function model = constantModel(Lab, mask)
[H, W, ~] = size(Lab);
model = zeros(H, W, 3);
for c = 1:3
    ch = Lab(:,:,c);
    model(:,:,c) = median(ch(mask));
end
end

function model = surfaceModel(Lab, mask, order)
% Dopasowanie powierzchni wielomianowej (metoda najmniejszych kwadratów,
% z jednokrotnym odrzuceniem obserwacji odstających) do pikseli tła.
[H, W, ~] = size(Lab);
[X, Y] = meshgrid(linspace(-1, 1, W), linspace(-1, 1, H));
A = designMatrix(X(:), Y(:), order);
idx = find(mask);
step = max(1, floor(numel(idx) / 30000));
idx = idx(1:step:end);
model = zeros(H, W, 3);
for c = 1:3
    ch = Lab(:,:,c);
    v = ch(idx);
    a = A(idx, :) \ v;
    r = v - A(idx, :) * a;
    s = 1.4826 * median(abs(r - median(r))) + eps;
    keep = abs(r) < 3 * s;
    if nnz(keep) > size(A, 2) * 10
        a = A(idx(keep), :) \ v(keep);
    end
    model(:,:,c) = reshape(A * a, H, W);
end
end

function A = designMatrix(x, y, order)
A = ones(numel(x), 1);
for d = 1:order
    for k = 0:d
        A = [A, x.^(d-k) .* y.^k]; %#ok<AGROW>
    end
end
end

function d = labDistance(Lab, model)
d = sqrt(sum((Lab - model).^2, 3));
end
