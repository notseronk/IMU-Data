% IMUAnalyser ===================== 6. PLOTS =========================================
% Every plot function starts with resetAx and draws into the axes it is
% given, so the same function draws in the app and in a popped-out window.
% addTips sets what a data tip shows when a point is clicked.

function plotTrack(ax, res, r, lapNo, cKey)
% One lap drawn by dead reckoning, coloured by cKey (see trackColour;
% default |lateral g|), corners labelled.
% Nearby laps (3 either side) are drawn in grey underneath.
% lapNo = 0: the whole run instead. With GNSS position (most logs) both the
% whole run and single laps are drawn by plotRunTrack; this dead-reckoned
% version is only the fallback for a log without GNSS position.
if nargin < 5
    cKey = 'latAbs';
end
if lapNo == 0 || ~isempty(res.posOrigin)
    plotRunTrack(ax, res, r, cKey, lapNo);
    return;
end
[LAP, CRN] = columnIndex();
resetAx(ax);
rows = find(res.laps(:, LAP.run) == r);
kb = rows(res.laps(rows, LAP.num) == lapNo);          % row of the lap to draw
if isempty(kb)
    title(ax, 'No lap');
    return;
end
Lb = res.laps(kb, :);
jb = Lb(LAP.startIdx):Lb(LAP.endIdx);
[xb, yb] = deadReckon(res.t, res.v, res.yaw, jb);
if any(isnan(xb))
    title(ax, sprintf('%s - lap %d: speed or gyro missing, so it can''t be drawn', res.runName{r}, lapNo));
    return;
end
% rotate so the track's long axis is vertical
cv = cov([xb, yb]);
rot = pi / 2 - 0.5 * atan2(2 * cv(1, 2), cv(1, 1) - cv(2, 2));
Rm = [cos(rot) -sin(rot); sin(rot) cos(rot)];
% neighbouring valid laps in grey
for k = rows(abs(res.laps(rows, LAP.num) - lapNo) <= 3 & res.laps(rows, LAP.num) ~= lapNo & res.lapValid(rows))'
    jg = res.laps(k, LAP.startIdx):res.laps(k, LAP.endIdx);
    [xg, yg] = deadReckon(res.t, res.v, res.yaw, jg);
    xy = Rm * [xg'; yg'];
    jg = jg(1:10:end);
    hg = plot(ax, xy(1, 1:10:end), xy(2, 1:10:end), '.', 'Color', [0.82 0.82 0.82], 'MarkerSize', 4);
    addTips(hg, 'Lap', repmat(res.laps(k, LAP.num), numel(jg), 1), 'Lat g (g)', abs(res.latG(jg)), 'Speed (km/h)', res.v(jg) * 3.6);
end
% the chosen lap: a grey line (shows where the value is missing), then
% dots in the chosen colour
xy = Rm * [xb'; yb'];
plot(ax, xy(1, :), xy(2, :), '-', 'Color', [0.6 0.6 0.6], 'LineWidth', 0.5);
[cv, cLbl, cLim, cMap] = trackColour(res, cKey, jb, r);
hs = scatter(ax, xy(1, :), xy(2, :), 14, cv, 'filled');
dist = distanceAlong(res, jb);
addTips(hs, cLbl, cv, 'Lat g (g)', abs(res.latG(jb)), 'Long g (g)', res.lonG(jb), 'Speed (km/h)', res.v(jb) * 3.6, ...
    'Radius (m)', res.R(jb), 'Into lap (s)', res.t(jb) - res.t(jb(1)), 'Distance (m)', dist, 'Time', tStr(res, res.t(jb)));
% named corners on this lap
C = res.corners(res.corners(:, CRN.run) == r & res.corners(:, CRN.lap) == lapNo & res.corners(:, CRN.turn) > 0, :);
for k = 1:size(C, 1)
    j = C(k, CRN.apexIdx) - Lb(LAP.startIdx) + 1;     % apex position within the lap
    ha = plot(ax, xy(1, j), xy(2, j), 'k.', 'MarkerSize', 16, 'Tag', 'turnMarker');
    addTips(ha, 'Corner', sprintf("T%d", C(k, CRN.turn)), 'Radius (m)', C(k, CRN.radius), 'Apex speed (km/h)', C(k, CRN.apexKmh), ...
        'Apex g (g)', C(k, CRN.apexG), 'Peak g (g)', C(k, CRN.peakG), 'Time', tStr(res, res.t(C(k, CRN.apexIdx))));
    text(ax, xy(1, j) + 1.5, xy(2, j), sprintf('T%d\n%.1f m · %.0f km/h', C(k, CRN.turn), C(k, CRN.radius), C(k, CRN.apexKmh)), 'FontSize', 9, 'Tag', 'turnMarker');
end
% 10 m scale bar
xr = [min(xy(1, :)) max(xy(1, :))];
yr = [min(xy(2, :)) max(xy(2, :))];
plot(ax, xr(1) + [0 10], (yr(1) - 4) * [1 1], 'k-', 'LineWidth', 2);
text(ax, xr(1) + 11, yr(1) - 4, '10 m', 'FontSize', 9);
axis(ax, 'equal');
axis(ax, 'off');
colormap(ax, cMap);
clim(ax, cLim);
cb = colorbar(ax, 'eastoutside');
cb.Label.String = cLbl;
tag = '';
if lapNo == res.bestLap(r)
    tag = 'best lap, ';
end
if ~res.lapValid(kb)
    tag = [tag 'MIS-CUT, '];
end
top = sprintf('%s - lap %d (%s%.1f s, line closes to %.1f m)', ...
    res.runName{r}, lapNo, tag, Lb(LAP.time), res.lapClose(kb));
turnKey = '. Labels: apex radius · speed';
setappdata(ax, 'turnTitles', {[top turnKey], top});     % with and without the turn markers (see showTurnMarkers)
title(ax, [top turnKey], 'FontWeight', 'normal');
end
