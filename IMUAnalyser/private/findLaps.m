function [laps, runSel, lapFrac] = findLaps(t, yaw, yawS, v, runStart, runEnd, px, py, lineXY, P, lapStarts)
% Cut each run into laps, one of two ways:
%   - lap line (lineXY set and the run has GNSS position): a new lap each
%     time the car crosses the start/finish line (lineCrossings)
%   - otherwise from the gyro (gyroLapEdges), through the first of lapStarts
%     (times, s; optional) that is inside the run, if any
% Returns laps (one row per lap, see columnIndex), the run number of every
% sample (runSel, 0 = parked), and how far round its lap each sample is
% (lapFrac, 0-1 by distance).
laps = zeros(0, 6);
runSel = zeros(size(t));  lapFrac = NaN(size(t));
for r = 1:numel(runStart)
    ii = (runStart(r):runEnd(r))';
    runSel(ii) = r;
    if ~isempty(lineXY) && mean(isfinite(px(ii))) > 0.9
        [k, tEdge] = lineCrossings(t(ii), px(ii), py(ii), lineXY, P.lapMinS);
        src = 2;
    else
        k0 = [];
        if nargin > 10
            t0 = min(lapStarts(lapStarts >= t(ii(1)) & lapStarts <= t(ii(end))));
            if ~isempty(t0), k0 = find(t(ii) >= t0 - 1e-6, 1); end
        end
        k = gyroLapEdges(t(ii), yaw(ii), yawS(ii), k0);
        tEdge = t(ii(k));
        src = 1;
    end
    edges = ii(k);                                % sample where each lap starts
    for q = 1:numel(edges) - 1
        % row = [run, lap number, start sample, end sample, lap time, how cut]
        laps(end + 1, :) = [r, q, edges(q), edges(q + 1), tEdge(q + 1) - tEdge(q), src]; %#ok<AGROW>
        jj = edges(q):edges(q + 1);
        dist = cumtrapz(t(jj), v(jj));
        lapFrac(jj) = dist / max(dist(end), eps);
    end
end
end
