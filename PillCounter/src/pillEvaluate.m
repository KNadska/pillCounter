function E = pillEvaluate(R, gt)
%PILLEVALUATE Ocena wyniku zliczania względem prawdy (ground truth).
%   E = pillEvaluate(R, gt)
%   Dopasowanie: tabletka GT jest wykryta, jeśli jej punkt wewnętrzny
%   (gt.points) leży w obszarze wykrytego obiektu. Obiekt zawierający m
%   punktów GT i szacowany na n tabletek daje min(m,n) TP; nadmiar GT to FN
%   ("złączone"), nadmiar szacunku to FP.
%   Przyczyny błędów:
%     FN: 'złączone' (niedosegmentacja), 'odrzucone przez filtr', 'niewykryte'
%     FP: 'nadsegmentacja' (fragment tabletki), 'fałszywa detekcja' (tło,
%         cień, zakłócenie), 'zawyżony szacunek skupiska'
%   E zawiera: TP, FP, FN, precision, recall, F1, countErr, absErr,
%   countAcc (=1-|błąd|/N), shapeAcc, colorAcc, listy przyczyn, punkty FP/FN.

pts = gt.points * R.scale;
nGT = size(pts, 1);
[H, W] = size(R.labels);
L = R.labels;
Lr = R.labelsRaw;
nObj = numel(R.objects);
owner = zeros(nGT, 1);        % obiekt zawierający punkt GT
for g = 1:nGT
    owner(g) = labelAt(L, pts(g, :), H, W);
end
TP = 0; FP = 0; FN = 0;
fnCauses = {}; fpCauses = {}; fnPoints = zeros(0, 2); fpPoints = zeros(0, 2);
shapeOK = 0; colorOK = 0; nCls = 0;
for k = 1:nObj
    gIn = find(owner == k);
    m = numel(gIn); n = R.objects(k).EstCount;
    TP = TP + min(m, n);
    if m > n
        FN = FN + (m - n);
        fnCauses(end+1:end+(m-n)) = {'złączone (niedosegmentacja)'}; %#ok<AGROW>
        fnPoints = [fnPoints; pts(gIn(n+1:m), :)]; %#ok<AGROW>
    elseif n > m
        FP = FP + (n - m);
        c = R.objects(k).Centroid;
        if m > 0
            cause = 'zawyżony szacunek skupiska';
        else
            d = sqrt(sum((pts - repmat(c, nGT, 1)).^2, 2));
            near = find(d < 1.25 * gt.majorR(:) * R.scale, 1);
            if ~isempty(near), cause = 'nadsegmentacja (fragment tabletki)';
            else, cause = 'fałszywa detekcja (tło/cień/zakłócenie)'; end
        end
        fpCauses(end+1:end+(n-m)) = {cause}; %#ok<AGROW>
        fpPoints = [fpPoints; repmat(c, n - m, 1)]; %#ok<AGROW>
    end
    if m == 1 && n == 1
        nCls = nCls + 1;
        g = gIn(1);
        shapeOK = shapeOK + strcmp(R.objects(k).Shape, gt.shapes{g});
        colorOK = colorOK + strcmp(R.objects(k).Color, gt.colors{g});
    end
end
miss = find(owner == 0);
for g = miss(:)'
    FN = FN + 1;
    if labelAt(Lr, pts(g, :), H, W) > 0 || inRemoved(R, pts(g, :))
        fnCauses{end+1} = 'odrzucone przez filtr'; %#ok<AGROW>
    else
        fnCauses{end+1} = 'niewykryte (kontrast/segmentacja)'; %#ok<AGROW>
    end
    fnPoints(end+1, :) = pts(g, :); %#ok<AGROW>
end
E.nGT = nGT;
E.count = R.count;
E.TP = TP; E.FP = FP; E.FN = FN;
E.precision = TP / max(TP + FP, 1);
E.recall = TP / max(TP + FN, 1);
E.F1 = 2 * E.precision * E.recall / max(E.precision + E.recall, eps);
E.countErr = R.count - nGT;
E.absErr = abs(E.countErr);
E.countAcc = max(0, 1 - E.absErr / max(nGT, 1));
E.exact = E.countErr == 0;
E.shapeAcc = shapeOK / max(nCls, 1);
E.colorAcc = colorOK / max(nCls, 1);
E.nClassified = nCls;
E.fnCauses = fnCauses; E.fpCauses = fpCauses;
E.fnPoints = fnPoints; E.fpPoints = fpPoints;
end

function l = labelAt(L, p, H, W)
c = round(p(1)); r = round(p(2));
r = min(max(r, 1), H); c = min(max(c, 1), W);
l = L(r, c);
if l == 0
    win = L(max(1, r-1):min(H, r+1), max(1, c-1):min(W, c+1));
    win = win(win > 0);
    if ~isempty(win), l = mode(win(:)); end
end
end

function tf = inRemoved(R, p)
tf = false;
[H, W] = size(R.labels);
idx = sub2ind([H W], min(max(round(p(2)), 1), H), min(max(round(p(1)), 1), W));
for k = 1:numel(R.removed)
    if any(R.removed(k).PixelIdxList == idx), tf = true; return; end
end
end
