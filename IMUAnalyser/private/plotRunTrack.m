function plotRunTrack(ax, res, r, cKey, lapNo)
% The whole of run r (lapNo = 0 or omitted) or one of its laps, coloured
% by cKey (see trackColour). Drawn from GNSS position (dead reckoning
% drifts too far over a whole run); without GNSS position it falls back to
% dead reckoning. Every corner apex is a small dot, and each named corner
% is labelled once with its median radius and speed. A single lap has the
% valid laps 3 either side in grey underneath.
[LAP, CRN] = columnIndex();
resetAx(ax);
if nargin < 5
    lapNo = 0;
end
ii = (res.runStart(r):res.runEnd(r))';
% whole run: 10 Hz is plenty to draw
kb = [];
step = 10;
if lapNo > 0
    rows = find(res.laps(:, LAP.run) == r);
    kb = rows(res.laps(rows, LAP.num) == lapNo);
    if isempty(kb)
        title(ax, 'No lap');
        return;
    end
    ii = (res.laps(kb, LAP.startIdx):res.laps(kb, LAP.endIdx))';
    step = 2;                                         % one lap: denser dots
end
hasPos = ~isempty(res.posOrigin);
if hasPos
    X = res.posX;
    Y = res.posY;
    src = 'GNSS position';
else
    X = NaN(size(res.t));
    Y = X;
    [X(ii), Y(ii)] = deadReckon(res.t, res.v, res.yaw, ii);
    src = 'dead reckoning - no GNSS position in this log, so it drifts over a long run';
end
jj = ii(1:step:end);
jj = jj(isfinite(X(jj)));
if isempty(jj)
    title(ax, sprintf('%s: no position to draw', res.runName{r}));
    return;
end
if ~isempty(kb)                                      % neighbouring valid laps in grey
    for k = rows(abs(res.laps(rows, LAP.num) - lapNo) <= 3 & res.laps(rows, LAP.num) ~= lapNo & res.lapValid(rows))'
        jg = (res.laps(k, LAP.startIdx):5:res.laps(k, LAP.endIdx))';
        hg = plot(ax, X(jg), Y(jg), '.', 'Color', [0.5 0.5 0.5], 'MarkerSize', 4);
        addTips(hg, 'Lap', repmat(res.laps(k, LAP.num), numel(jg), 1), 'Lat g (g)', abs(res.latG(jg)), 'Speed (km/h)', res.v(jg) * 3.6);
    end
end
[cv, cLbl, cLim, cMap] = trackColour(res, cKey, jj, r);
% dark outline underneath, broken at gaps and jumps
xs = X(jj);
ys = Y(jj);
brk = find(pathBreaks(xs, ys, res.t(jj)));
xs = [xs(:); NaN(numel(brk), 1)];
ys = [ys(:); NaN(numel(brk), 1)];
[~, o] = sort([(1:numel(jj))'; brk + 0.5]);
guide(plot(ax, xs(o), ys(o), 'k-', 'LineWidth', 6));
hs = scatter(ax, X(jj), Y(jj), 16 + 8 * ~isempty(kb), cv, 'filled');
addTips(hs, cLbl, cv, 'Lat g (g)', abs(res.latG(jj)), 'Speed (km/h)', res.v(jj) * 3.6, 'Radius (m)', res.R(jj), ...
    'Lap', res.lapOf(jj), 'Time', tStr(res, res.t(jj)));
% direction arrows, and a green dot at the start
sz = max(2, 0.025 * max(pctile(X(jj), 99) - pctile(X(jj), 1), pctile(Y(jj), 99) - pctile(Y(jj), 1)));
[V, F] = directionArrows(X(jj), Y(jj), res.t(jj), 10, sz);
guide(patch(ax, 'Vertices', V, 'Faces', F, 'FaceColor', 'w', 'EdgeColor', 'k'));
guide(plot(ax, X(jj(1)), Y(jj(1)), 'o', 'MarkerSize', 9, 'MarkerFaceColor', pal('start'), 'MarkerEdgeColor', 'k'));
% corner apexes, and one label per named corner
C = res.corners(res.corners(:, CRN.run) == r, :);
if ~isempty(kb)
    C = C(C(:, CRN.lap) == lapNo, :);
end
a = C(:, CRN.apexIdx);
ok = isfinite(X(a));
if any(ok)
    ha = plot(ax, X(a(ok)), Y(a(ok)), '.', 'Color', pal('apex'), 'MarkerSize', 9, 'Tag', 'turnMarker');
    turn = C(ok, CRN.turn);
    nm = repmat("unnamed", nnz(ok), 1);
    nm(turn > 0) = compose("T%d", turn(turn > 0));
    addTips(ha, 'Corner', nm, 'Radius (m)', C(ok, CRN.radius), 'Apex speed (km/h)', C(ok, CRN.apexKmh), ...
        'Peak g (g)', C(ok, CRN.peakG), 'Lap', C(ok, CRN.lap), 'Time', tStr(res, res.t(a(ok))));
end
for n = unique(C(C(:, CRN.turn) > 0, CRN.turn))'
    k = C(:, CRN.turn) == n & ok;
    if ~any(k), continue; end
    cx = median(X(a(k)));
    cy = median(Y(a(k)));
    plot(ax, cx, cy, 'o', 'MarkerSize', 11, 'MarkerEdgeColor', pal('apex'), 'LineWidth', 2, 'Tag', 'turnMarker');
    text(ax, cx + 1.5, cy, sprintf('T%d\n%.1f m · %.0f km/h', n, median(C(k, CRN.radius)), median(C(k, CRN.apexKmh))), ...
        'FontSize', 9, 'FontWeight', 'bold', 'Tag', 'turnMarker');
end
axis(ax, 'equal');
grid(ax, 'on');
% a lap: fit all of it
q = 1;
if ~isempty(kb)
    q = 0;
end
lo = [pctile(X(jj), q), pctile(Y(jj), q)];
hi = [pctile(X(jj), 100 - q), pctile(Y(jj), 100 - q)];
pad = max(5, 0.08 * max(hi - lo));
xlim(ax, [lo(1) - pad, hi(1) + pad]);
ylim(ax, [lo(2) - pad, hi(2) + pad]);
xlabel(ax, 'East (m)');
ylabel(ax, 'North (m)');
colormap(ax, cMap);
clim(ax, cLim);
cb = colorbar(ax, 'eastoutside');
cb.Label.String = cLbl;
setappdata(ax, 'trackDots', struct('h', hs, 'jj', jj, 'cb', cb));     % for recolourTrack
if ~isempty(kb)
    tag = '';
    if lapNo == res.bestLap(r)
        tag = 'best lap, ';
    end
    if ~res.lapValid(kb)
        tag = [tag 'MIS-CUT, '];
    end
    top = sprintf('%s - lap %d (%s%.1f s, line closes to %.1f m)', res.runName{r}, lapNo, tag, ...
        res.laps(kb, LAP.time), res.lapClose(kb));
    key = sprintf('From %s. Grey = 3 valid laps either side; green = start', src);
    turnKey = '; ringed = named corner (radius · speed)';
    setappdata(ax, 'turnTitles', {{top, [key turnKey]}, {top, key}});        % with and without the turn markers (see showTurnMarkers)
    title(ax, {top, [key turnKey]}, 'FontWeight', 'normal');
    return;
end
dur = res.t(res.runEnd(r)) - res.t(res.runStart(r));
top = sprintf('%s - whole run (%s, %d corner passes, %d named corners)', res.runName{r}, durStr(dur), size(C, 1), ...
    numel(unique(C(C(:, CRN.turn) > 0, CRN.turn))));
key = sprintf('From %s. Green = start', src);
turnKey = '; cyan dots = every apex; ringed = named corner (median radius · speed)';
setappdata(ax, 'turnTitles', {{top, [key turnKey]}, {top, key}});
title(ax, {top, [key turnKey]}, 'FontWeight', 'normal');
end
