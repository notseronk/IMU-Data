% ---- step 5: corners --------------------------------------------------------

function corners = findCorners(t, yawS, v, R, latG, runSel, lapOf, fs, P)
% A corner is a stretch turning one way faster than P.yawMinCorner for at
% least P.cornerMinS seconds, reaching at least P.cornerMinG. Its apex is
% the sample with the smallest radius. One row per corner pass (see
% columnIndex). A pass that runs into missing data is left out: its tightest
% point may be in the part that wasn't recorded. The corner name (turn) is filled in by nameCorners.
corners = zeros(0, 9);
minLen = round(P.cornerMinS * fs);
n = numel(t);
lost = ~isfinite(v) | ~isfinite(yawS);
for dirn = [1 -1]                                 % 1 = left, -1 = right
    inCorner = dirn * yawS > P.yawMinCorner & v > P.vMin & runSel > 0;
    d = diff([0; inCorner; 0]);
    cStart = find(d == 1);
    cEnd = find(d == -1) - 1;
    for k = 1:numel(cStart)
        ii = cStart(k):cEnd(k);
        if numel(ii) < minLen || all(isnan(R(ii))) || max(abs(latG(ii))) < P.cornerMinG, continue; end
        near = max(ii(1) - 1, 1):min(ii(end) + 1, n);
        if any(lost(near)) || any(diff(t(near)) > maxGap()), continue; end
        [rMin, j] = min(R(ii));
        apex = ii(j);
        % row = [run, lap, apex sample, radius, apex km/h, apex g, peak g, direction, turn]
        corners(end + 1, :) = [runSel(apex), lapOf(apex), apex, rMin, v(apex) * 3.6, ...
            abs(latG(apex)), max(abs(latG(ii))), dirn, 0]; %#ok<AGROW>
    end
end
corners = sortrows(corners, 3);                   % in time order
end
