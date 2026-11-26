function O = pillRenderOverlay(R, E)
%PILLRENDEROVERLAY Rastrowa nakładka wyników (bez użycia okien graficznych).
%   O = pillRenderOverlay(R)    - kontury wykrytych tabletek (zielone),
%                                 skupisk (żółte), odrzuconych obiektów (czerwone X)
%   O = pillRenderOverlay(R, E) - dodatkowo wyniki oceny (pillEvaluate):
%                                 FN = niebieski krzyżyk, FP = czerwony okrąg
O = R.image;
if ~isempty(R.objects)
    per = R.labels > 0 & imdilate(R.labels, ones(3)) ~= imerode(R.labels, ones(3));
    per = imdilate(per, ones(2));
    clusterMask = ismember(R.labels, find([R.objects.IsCluster]));
    O = paint(O, per & ~clusterMask, [0 1 0]);
    O = paint(O, per & clusterMask, [1 1 0]);
end
[H, W, ~] = size(O);
for k = 1:numel(R.removed)
    O = paint(O, crossMask(H, W, R.removed(k).Centroid, 5, true), [1 0 0]);
end
if nargin > 1 && ~isempty(E)
    for k = 1:size(E.fnPoints, 1)
        O = paint(O, crossMask(H, W, E.fnPoints(k, :), 9, false), [0 0.3 1]);
    end
    for k = 1:size(E.fpPoints, 1)
        O = paint(O, ringMask(H, W, E.fpPoints(k, :), 12), [1 0 0]);
    end
end
end

function O = paint(O, M, col)
for c = 1:3
    ch = O(:,:,c); ch(M) = col(c); O(:,:,c) = ch;
end
end

function M = crossMask(H, W, p, s, diag)
M = false(H, W);
for t = -s:s
    for w = -1:1
        if diag
            pts = [p(1) + t, p(2) + t + w; p(1) + t, p(2) - t + w];
        else
            pts = [p(1) + t, p(2) + w; p(1) + w, p(2) + t];
        end
        pts = round(pts);
        ok = pts(:,1) >= 1 & pts(:,1) <= W & pts(:,2) >= 1 & pts(:,2) <= H;
        M(sub2ind([H W], pts(ok, 2), pts(ok, 1))) = true;
    end
end
end

function M = ringMask(H, W, p, r)
[X, Y] = meshgrid(1:W, 1:H);
d = sqrt((X - p(1)).^2 + (Y - p(2)).^2);
M = abs(d - r) < 1.5;
end
