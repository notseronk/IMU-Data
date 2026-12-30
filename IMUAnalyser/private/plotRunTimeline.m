function h = plotRunTimeline(ax, res, sel, src, note)
% Run editor timeline: speed over the whole log, each run shaded (the
% selected runs, sel, darker), ticks at the top for lap cuts (light = mis-cut).
% src = 'gnss' (GNSS ground speed, default), 'inv' (inverter / rear wheel
% speed) or 'both'. Without inverter data it shows GNSS speed.
% note (optional): a line shown in orange above the title, e.g. why the
% speed is shown when lap bars were asked for.
% Nothing here takes clicks: the editor reads the mouse position itself.
% Returns handles the editor moves while dragging: h.patch (one per run),
% h.cursor (vertical line under the pointer), h.band (a new run being drawn),
% h.now (white band over the lap shown on the map, see markTimelineLap).
[LAP, ~] = columnIndex();
resetAx(ax);
if nargin < 4
    src = 'gnss';
end
hasInv = ~isempty(res.vInv) && any(isfinite(res.vInv));
if ~hasInv
    src = 'gnss';
end
x = tToX(res, res.t);
top = max(res.vG);
if hasInv && ~strcmp(src, 'gnss')
    top = max(top, max(res.vInv));
end
yTop = max(top * 3.6 * 1.2, 10);
% stretches with no data (logger off) in grey, and the speed line broken there
gap = find(diff(res.t) > maxGap());
for q = gap(:)'
    patch(ax, x([q q + 1 q + 1 q]), [0 0 yTop yTop], [0.5 0.5 0.5], 'FaceAlpha', 0.18, 'EdgeColor', 'none');
end
ii = 1:10:numel(x);                                   % 10 Hz
br = find(diff(res.t(ii)) > maxGap() + 10 / res.fs);                       % insert NaN breaks at the gaps
[~, o] = sort([(1:numel(ii))'; br + 0.5]);
xs = [reshape(x(ii), [], 1); NaN(numel(br), 1)];
lines = {};
if any(strcmp(src, {'inv', 'both'}))
    lines(end + 1, :) = {res.vInv, [0.85 0.4 0.1], 'Inverter (rear wheel) speed'};
end
% drawn last, on top
if any(strcmp(src, {'gnss', 'both'}))
    lines(end + 1, :) = {res.vG, [0.75 0.75 0.75], 'GNSS speed'};
end
hl = gobjects(size(lines, 1), 1);
for q = 1:size(lines, 1)
    vs = [reshape(lines{q, 1}(ii) * 3.6, [], 1); NaN(numel(br), 1)];
    hl(q) = plot(ax, xs(o), vs(o), 'Color', lines{q, 2});
end
if size(lines, 1) > 1
    legend(ax, hl, lines(:, 3), 'Location', 'northeast', 'AutoUpdate', 'off');
end
n = numel(res.runName);
h.patch = gobjects(n, 1);
for r = 1:n
    x0 = x(res.runStart(r));
    x1 = x(res.runEnd(r));
    isSel = any(r == sel);
    h.patch(r) = patch(ax, [x0 x1 x1 x0], [0 0 yTop yTop], pal('blue'), 'FaceAlpha', 0.12 + 0.22 * isSel, ...
        'EdgeColor', pal('blue'), 'LineWidth', 0.5 + 1.5 * isSel);
    text(ax, x0, yTop * 0.985, [' ' res.runName{r}], 'VerticalAlignment', 'top', 'FontSize', 9, 'Clipping', 'on');
end
% lap cuts as short ticks below the names (start of every lap + end of the last)
for valid = [true false]
    q = find(res.lapValid == valid);
    if isempty(q), continue; end
    cuts = unique([res.laps(q, LAP.startIdx); res.laps(q, LAP.endIdx)]);
    xc = x(cuts);
    yc = repmat([yTop * 0.80; yTop * 0.90; NaN], 1, numel(xc));
    col = [0.2 0.2 0.2];
    if ~valid
        col = [0.85 0.33 0.1];
    end
    plot(ax, reshape([xc(:)'; xc(:)'; NaN(1, numel(xc))], [], 1), yc(:), '-', 'Color', col);
end
h.now = patch(ax, NaN(4, 1), NaN(4, 1), 'w', 'FaceAlpha', 0.55, 'EdgeColor', 'k');
h.isBars = false;
h.band = patch(ax, NaN(1, 4), [0 0 yTop yTop], [0.85 0.33 0.1], 'FaceAlpha', 0.25, 'EdgeColor', [0.85 0.33 0.1]);
h.cursor = plot(ax, [NaN NaN], [0 yTop], '-', 'Color', [0.85 0.33 0.1]);
set(ax.Children, 'HitTest', 'off', 'PickableParts', 'none');
ylim(ax, [0 yTop]);
xlim(ax, [x(1) x(end)]);
grid(ax, 'on');
try
    ax.Toolbar.Visible = 'off';
catch
end
disableDefaultInteractivity(ax);
if res.clockOK
    xlabel(ax, 'Time of day');
else
    xlabel(ax, 'Time from start of log (min)');
end
ylabel(ax, sprintf('%s (km/h)', strjoin(strrep(lines(:, 3)', ' (rear wheel)', ''), ' + ')));
nLine = nnz(res.laps(:, LAP.src) == 2);
how = 'laps cut from the gyro heading';
if nLine > 0
    how = sprintf('%d laps cut at the lap line', nLine);
end
runHow = 'one per logged stretch';
if res.runsByHand
    runHow = 'set by hand';
end
ttl = {sprintf('Session overview: %d runs (%s), %s', n, runHow, how), 'Ticks = lap cuts (orange = mis-cut). Grey = logger off.'};
if nargin >= 5 && ~isempty(note)
    th = title(ax, note, ttl, 'FontWeight', 'normal');      % the note as the title, the usual lines under it
    th.Color = [0.85 0.33 0.1];
else
    title(ax, ttl, 'FontWeight', 'normal');
end
setTimeTicks(ax, res);
end
