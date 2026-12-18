function [laps, runSel, lapFrac] = findLaps(t, yaw, yawS, v, runStart, runEnd, px, py, lineXY, P, lapStarts)
% Cut each run into laps, one of three ways:
%   - skidpad (circles both ways): each full circle (skidpadLaps)
%   - lap line (the run has one, a row of lineXY = [x1 y1 x2 y2] in m, NaN =
%     none, and GNSS position): a new lap each time the car crosses it
%     (lineCrossings). A run that never crosses its line twice is cut from
%     the gyro instead.
%   - otherwise from the gyro (gyroLapEdges), through the first of lapStarts
%     (times, s; optional) that is inside the run, if any
% Returns laps (one row per lap, see columnIndex), the run number of every
% sample (runSel, 0 = parked), and how far round its lap each sample is
% (lapFrac, 0-1 by distance).
laps = zeros(0, 6);
runSel = zeros(size(t));
lapFrac = NaN(size(t));
for r = 1:numel(runStart)
    ii = (runStart(r):runEnd(r))';
    runSel(ii) = r;
    circles = skidpadLaps(t(ii), yaw(ii), v(ii), P);
    k = [];                             % lap line crossings (sample in ii)
    if isempty(circles) && r <= size(lineXY, 1) && isfinite(lineXY(r, 1)) && mean(isfinite(px(ii))) > 0.9
        [k, tEdge] = lineCrossings(t(ii), px(ii), py(ii), reshape(lineXY(r, :), 2, 2)', P.lapMinS);
    end
    if ~isempty(circles)
        from = ii(circles(:, 1));
        to = ii(circles(:, 2));
        tFrom = t(from);
        tTo = t(to);
        src = 3 + (circles(:, 3) < 0);
    elseif numel(k) >= 2
        from = ii(k(1:end - 1));
        to = ii(k(2:end));
        tFrom = tEdge(1:end - 1);
        tTo = tEdge(2:end);
        src = repmat(2, numel(from), 1);
    else
        k0 = [];
        if nargin > 10
            t0 = min(lapStarts(lapStarts >= t(ii(1)) & lapStarts <= t(ii(end))));
            if ~isempty(t0)
                k0 = find(t(ii) >= t0 - 1e-6, 1);
            end
        end
        k = gyroLapEdges(t(ii), yaw(ii), yawS(ii), k0);
        % each lap ends where the next starts
        from = ii(k(1:end - 1));
        to = ii(k(2:end));
        tFrom = t(from);
        tTo = t(to);
        src = ones(numel(from), 1);
    end
    for q = 1:numel(from)
        % row = [run, lap number, start sample, end sample, lap time, how cut]
        laps(end + 1, :) = [r, q, from(q), to(q), tTo(q) - tFrom(q), src(q)]; %#ok<AGROW>
        jj = from(q):to(q);
        dist = cumtrapz(t(jj), v(jj));
        lapFrac(jj) = dist / max(dist(end), eps);
    end
end
end
