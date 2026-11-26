function [I, gt] = pillSynthImage(scenario, seed, imgSize)
%PILLSYNTHIMAGE Syntetyczny obraz tabletek ze znaną prawdą (ground truth).
%   [I, gt] = pillSynthImage(scenario, seed, imgSize)
%   scenario - nazwa z pillScenarios (np. 'touching', 'shadows')
%   seed     - ziarno generatora (powtarzalność)
%   imgSize  - [H W], domyślnie [600 800]
%   gt.count, gt.points (punkt wewnątrz widocznej części każdej tabletki),
%   gt.centers (środki geometryczne), gt.shapes, gt.colors, gt.minorR, gt.majorR
%
%   Tabletki renderowane są z antyaliasingiem, cieniowaniem (wypukłość),
%   odblaskiem, teksturą; scena może zawierać cienie, gradient oświetlenia,
%   przebarwienie, szum i zakłócenia (okruchy, włos).
if nargin < 2, seed = 1; end
if nargin < 3, imgSize = [600 800]; end
setSeed(seed);
H = imgSize(1); W = imgSize(2);
cfg = scenarioConfig(scenario);

% ---------------- tło ---------------------------------------------------
bg = repmat(reshape(cfg.bgColor, 1, 1, 3), H, W);
tex = imfilter(randn(H, W), fspecial('gaussian', 15, 4), 'replicate');
tex = tex / (std(tex(:)) + eps) * 0.012;
bg = bg + repmat(tex, [1 1 3]);

% ---------------- rozmieszczenie tabletek ------------------------------
nTarget = randi(cfg.nRange);
Lmap = zeros(H, W);
pills = struct('patch', {}, 'alpha', {}, 'mask', {}, 'r0', {}, 'c0', {}, ...
               'center', {}, 'shape', {}, 'color', {}, 'minorR', {}, 'majorR', {}, 'area', {});
visible = [];
tries = 0;
while numel(pills) < nTarget && tries < nTarget * 60
    tries = tries + 1;
    p = makePill(cfg);
    mode = pickMode(cfg, numel(pills));
    [ok, r0, c0, lost] = placePill(p, mode, pills, Lmap, visible, H, W, cfg);
    if ~ok, continue; end
    k = numel(pills) + 1;
    p.r0 = r0; p.c0 = c0;
    p.center = [c0 + p.cx - 1, r0 + p.cy - 1];
    sub = Lmap(r0:r0+size(p.mask,1)-1, c0:c0+size(p.mask,2)-1);
    for q = 1:size(lost, 1), visible(lost(q,1)) = visible(lost(q,1)) - lost(q,2); end %#ok<AGROW>
    sub(p.mask) = k;
    Lmap(r0:r0+size(p.mask,1)-1, c0:c0+size(p.mask,2)-1) = sub;
    visible(k) = nnz(p.mask); %#ok<AGROW>
    p = orderfields(rmfield(p, {'cx', 'cy'}), pills);
    pills(k) = p; %#ok<AGROW>
end

% ---------------- cienie -------------------------------------------------
if cfg.shadow > 0
    sh = double(Lmap > 0);
    d = cfg.shadowOffset;
    sh = circshift(sh, d);
    sh = imfilter(sh, fspecial('gaussian', 13, 2.5), 'replicate');
    bg = bg .* repmat(1 - cfg.shadow * sh, [1 1 3]);
end
img = bg;

% ---------------- zakłócenia pod tabletkami (plamki) --------------------
if cfg.distractors
    img = addDistractors(img, cfg);
end

% ---------------- malowanie tabletek ------------------------------------
for k = 1:numel(pills)
    p = pills(k);
    rr = p.r0:p.r0+size(p.mask,1)-1; cc = p.c0:p.c0+size(p.mask,2)-1;
    a = repmat(p.alpha, [1 1 3]);
    img(rr, cc, :) = img(rr, cc, :) .* (1 - a) + p.patch .* a;
end
if cfg.distractors
    img = addHair(img);
end

% ---------------- oświetlenie --------------------------------------------
[X, Y] = meshgrid(linspace(-1, 1, W), linspace(-1, 1, H));
switch cfg.lighting
    case 'gradient'
        th = rand * 2 * pi;
        g = 0.5 * (X * cos(th) + Y * sin(th));
        illum = 1.0 + 0.45 * g;              % ok. +/- 45% między krawędziami
    case 'vignette'
        illum = 1.08 - 0.5 * (X.^2 + Y.^2) / 2;
    case 'low'
        illum = 0.42 * ones(H, W);
    otherwise
        illum = ones(H, W);
end
img = img .* repmat(illum, [1 1 3]);
img = img .* repmat(reshape(cfg.tint, 1, 1, 3), H, W);

% ---------------- optyka i szum ------------------------------------------
img = imfilter(img, fspecial('gaussian', 5, 0.7), 'replicate');
img = img + cfg.noise * randn(size(img));
I = im2uint8(min(max(img, 0), 1));

% ---------------- ground truth ------------------------------------------
n = numel(pills);
gt.scenario = scenario;
gt.count = n;
gt.points = zeros(n, 2);
gt.centers = zeros(n, 2);
gt.shapes = cell(1, n); gt.colors = cell(1, n);
gt.minorR = zeros(1, n); gt.majorR = zeros(1, n); gt.visibleFrac = zeros(1, n);
for k = 1:n
    p = pills(k);
    gt.centers(k, :) = p.center;
    rr = p.r0:p.r0+size(p.mask,1)-1; cc = p.c0:p.c0+size(p.mask,2)-1;
    vis = Lmap(rr, cc) == k;
    d = bwdist(~padarray(vis, [1 1]));
    d = d(2:end-1, 2:end-1);
    [~, im] = max(d(:));
    [ry, rx] = ind2sub(size(vis), im);
    gt.points(k, :) = [cc(1) + rx - 1, rr(1) + ry - 1];
    gt.shapes{k} = p.shape; gt.colors{k} = p.color;
    gt.minorR(k) = p.minorR; gt.majorR(k) = p.majorR;
    gt.visibleFrac(k) = nnz(vis) / p.area;
end
end

% ========================================================================
function setSeed(seed)
if exist('OCTAVE_VERSION', 'builtin')
    rand('state', seed); randn('state', seed); %#ok<RAND>
else
    rng(seed, 'twister');
end
end

function cfg = scenarioConfig(name)
cfg.nRange = [14 24];
cfg.arrangement = 'separated';     % separated | touching | overlapping | heap
cfg.bgColor = [0.62 0.63 0.65];
cfg.lighting = 'uniform';
cfg.tint = [1 1 1];
cfg.noise = 0.008;
cfg.shadow = 0; cfg.shadowOffset = [9 7];
cfg.shapes = {'okrągła', 'owalna', 'podłużna'};
cfg.colors = {'biała', 'żółta', 'pomarańczowa', 'czerwona', 'różowa', 'niebieska', ...
              'zielona', 'brązowa', 'fioletowa'};
cfg.bicolorProb = 0.4;
cfg.rRange = [13 21];
cfg.scoreProb = 0.15;
cfg.distractors = false;
switch name
    case 'separated'
    case 'touching',    cfg.arrangement = 'touching'; cfg.nRange = [18 28];
    case 'overlapping', cfg.arrangement = 'overlapping'; cfg.nRange = [18 28];
    case 'heap',        cfg.arrangement = 'heap'; cfg.nRange = [28 40];
    case 'mixed_sizes', cfg.rRange = [8 32]; cfg.arrangement = 'touching'; cfg.nRange = [14 22];
    case 'scored',      cfg.scoreProb = 1.0; cfg.shapes = {'okrągła', 'owalna'}; cfg.arrangement = 'touching';
    case 'gradient',    cfg.lighting = 'gradient'; cfg.arrangement = 'touching';
    case 'vignette',    cfg.lighting = 'vignette'; cfg.arrangement = 'touching';
    case 'lowlight',    cfg.lighting = 'low'; cfg.noise = 0.025;
    case 'shadows',     cfg.shadow = 0.5; cfg.bgColor = [0.78 0.78 0.77]; cfg.arrangement = 'touching';
    case 'warm',        cfg.tint = [1.06 0.93 0.70];
    case 'dark_bg',     cfg.bgColor = [0.12 0.12 0.13]; cfg.arrangement = 'touching';
    case 'color_bg',    cfg.bgColor = [0.18 0.36 0.62];
    case 'white_on_white'
        cfg.bgColor = [0.88 0.88 0.87]; cfg.colors = {'biała'}; cfg.bicolorProb = 0;
        cfg.arrangement = 'touching';
    case 'distractors', cfg.distractors = true;
    otherwise
        error('pillSynthImage:scenario', 'Nieznany scenariusz: %s', name);
end
end

function mode = pickMode(cfg, nPlaced)
switch cfg.arrangement
    case 'separated', mode = 'separated';
    case 'touching'
        if nPlaced < 2 || rand < 0.35, mode = 'separated'; else, mode = 'touching'; end
    case 'overlapping'
        if nPlaced < 2 || rand < 0.25, mode = 'separated';
        elseif rand < 0.3, mode = 'touching'; else, mode = 'overlapping'; end
    case 'heap'
        if nPlaced < 3 || rand < 0.1, mode = 'separated';
        elseif rand < 0.55, mode = 'touching'; else, mode = 'overlapping'; end
end
end

function rgb = colorRGB(name)
switch name
    case 'biała',        rgb = [0.96 0.96 0.94];
    case 'żółta',        rgb = [0.95 0.84 0.22];
    case 'pomarańczowa', rgb = [0.95 0.52 0.14];
    case 'czerwona',     rgb = [0.80 0.14 0.14];
    case 'różowa',       rgb = [0.96 0.62 0.72];
    case 'niebieska',    rgb = [0.20 0.40 0.85];
    case 'zielona',      rgb = [0.25 0.66 0.32];
    case 'brązowa',      rgb = [0.48 0.28 0.13];
    case 'fioletowa',    rgb = [0.52 0.28 0.68];
end
rgb = min(1, max(0, rgb + 0.03 * randn(1, 3)));
end

function p = makePill(cfg)
shape = cfg.shapes{randi(numel(cfg.shapes))};
r = cfg.rRange(1) + rand * diff(cfg.rRange);
th = rand * pi;
switch shape
    case 'okrągła',  a = r; b = r;
    case 'owalna',   a = r * (1.3 + 0.2 * rand); b = r;
    case 'podłużna', b = 0.72 * r; hseg = b * (1.0 + 0.5 * rand); a = hseg + b;
end
hs = ceil(a) + 3;
[x, y] = meshgrid(-hs:hs, -hs:hs);
u = x * cos(th) + y * sin(th);
v = -x * sin(th) + y * cos(th);
switch shape
    case 'okrągła',  sd = sqrt(u.^2 + v.^2) - a;
    case 'owalna',   sd = (sqrt((u / a).^2 + (v / b).^2) - 1) * b;
    case 'podłużna', sd = sqrt(max(abs(u) - hseg, 0).^2 + v.^2) - b;
end
alpha = min(max(0.5 - sd, 0), 1);
t = min(max(-sd / b, 0), 1);
shade = 0.80 + 0.20 * sqrt(t);
% kolor: jednolity lub dwukolorowa kapsułka
cname = cfg.colors{randi(numel(cfg.colors))};
c1 = colorRGB(cname); c2 = c1;
if strcmp(shape, 'podłużna') && rand < cfg.bicolorProb
    pairs = {'czerwona', 'biała'; 'niebieska', 'biała'; 'żółta', 'niebieska'; ...
             'zielona', 'żółta'; 'czerwona', 'żółta'};
    pr = pairs(randi(size(pairs, 1)), :);
    c1 = colorRGB(pr{1}); c2 = colorRGB(pr{2});
    pr = sort(pr);
    cname = [pr{1} '/' pr{2}];
end
patch = zeros(size(u, 1), size(u, 2), 3);
side = u < 0;
for c = 1:3
    ch = c2(c) * ones(size(u)); ch(side) = c1(c);
    patch(:,:,c) = ch .* shade;
end
% rowek podziału
if ~strcmp(shape, 'podłużna') && rand < cfg.scoreProb
    groove = abs(u) < 1.0 & t > 0.12;
    patch = patch .* repmat(1 - 0.30 * groove, [1 1 3]);
end
% odblask (powłoka) i tekstura
if rand < 0.6
    spec = 0.20 * exp(-((x + 0.3 * b).^2 + (y + 0.35 * b).^2) / (2 * (0.35 * b)^2));
    patch = patch + repmat(spec, [1 1 3]) .* (1 - patch);
end
patch = patch + 0.012 * repmat(randn(size(u)), [1 1 3]);
mask = alpha > 0.5;
% przycięcie łaty do zawartości
rows = find(any(alpha > 0, 2)); cols = find(any(alpha > 0, 1));
p.patch = patch(rows, cols, :);
p.alpha = alpha(rows, cols);
p.mask  = mask(rows, cols);
p.cx = hs + 1 - cols(1) + 1; p.cy = hs + 1 - rows(1) + 1;
p.r0 = 0; p.c0 = 0; p.center = [0 0];
p.shape = shape; p.color = cname; p.minorR = b; p.majorR = a;
p.area = nnz(p.mask);
end

function [ok, r0, c0, lost] = placePill(p, mode, pills, Lmap, visible, H, W, cfg)
ok = false; r0 = 0; c0 = 0; lost = zeros(0, 2);
[ph, pw] = size(p.mask);
m = 4;
for attempt = 1:40
    if strcmp(mode, 'separated') || isempty(pills)
        r0 = randi([m, H - ph - m]); c0 = randi([m, W - pw - m]);
        sub = Lmap(r0:r0+ph-1, c0:c0+pw-1);
        near = imdilate(sub > 0, ones(9));
        if any(near(p.mask)), continue; end
        ok = true; return;
    end
    % marsz po promieniu od losowej tabletki-kotwicy aż do braku kolizji
    anchor = pills(randi(numel(pills)));
    phi = rand * 2 * pi;
    dvec = [cos(phi), sin(phi)];
    found = false;
    for d = 0:1:200
        cxy = anchor.center + d * dvec;
        r0 = round(cxy(2) - p.cy + 1); c0 = round(cxy(1) - p.cx + 1);
        if r0 < m || c0 < m || r0 + ph - 1 > H - m || c0 + pw - 1 > W - m, break; end
        sub = Lmap(r0:r0+ph-1, c0:c0+pw-1);
        if ~any(sub(p.mask)), found = true; break; end
    end
    if ~found, continue; end
    if strcmp(mode, 'overlapping')
        d = d - (0.25 + 0.35 * rand) * p.minorR;
        cxy = anchor.center + d * dvec;
        r0 = round(cxy(2) - p.cy + 1); c0 = round(cxy(1) - p.cx + 1);
        if r0 < m || c0 < m || r0 + ph - 1 > H - m || c0 + pw - 1 > W - m, continue; end
        sub = Lmap(r0:r0+ph-1, c0:c0+pw-1);
        ids = sub(p.mask); ids = ids(ids > 0);
        if isempty(ids), ok = true; lost = zeros(0, 2); return; end
        u = unique(ids);
        lost = [u(:), arrayfun(@(q) nnz(ids == q), u(:))];
        bad = false;
        for q = 1:size(lost, 1)
            if visible(lost(q,1)) - lost(q,2) < 0.55 * pills(lost(q,1)).area, bad = true; end
        end
        if bad, lost = zeros(0, 2); continue; end
        ok = true; return;
    end
    ok = true; return;           % touching
end
end

function img = addDistractors(img, cfg)
[H, W, ~] = size(img);
[X, Y] = meshgrid(1:W, 1:H);
n = 12 + randi(10);
for k = 1:n
    cx = rand * W; cy = rand * H; r = 1.2 + 2.5 * rand;
    a = min(max(r + 0.5 - sqrt((X - cx).^2 + (Y - cy).^2), 0), 1);
    col = colorRGB(cfg.colors{randi(numel(cfg.colors))});
    if rand < 0.4, col = [0.25 0.22 0.2]; end
    for c = 1:3, img(:,:,c) = img(:,:,c) .* (1 - a) + col(c) * a; end
end
% większe, rozmyte plamy (zabrudzenia tła)
for k = 1:3
    cx = rand * W; cy = rand * H; r = 8 + 10 * rand;
    a = 0.25 * exp(-((X - cx).^2 + (Y - cy).^2) / (2 * r^2));
    img = img .* repmat(1 - a, [1 1 3]);
end
end

function img = addHair(img)
[H, W, ~] = size(img);
for k = 1:2
    p0 = [rand * W, rand * H]; p1 = p0 + (rand(1, 2) - 0.5) * 300; pc = (p0 + p1) / 2 + (rand(1, 2) - 0.5) * 120;
    t = linspace(0, 1, 600)';
    pts = (1 - t).^2 * p0 + 2 * (1 - t) .* t * pc + t.^2 * p1;
    M = false(H, W);
    ok = pts(:,1) >= 1 & pts(:,1) <= W & pts(:,2) >= 1 & pts(:,2) <= H;
    M(sub2ind([H W], round(pts(ok, 2)), round(pts(ok, 1)))) = true;
    a = 0.85 * imfilter(double(imdilate(M, ones(2))), fspecial('gaussian', 3, 0.5));
    img = img .* repmat(1 - a, [1 1 3]) + 0.15 * repmat(a, [1 1 3]);
end
end
