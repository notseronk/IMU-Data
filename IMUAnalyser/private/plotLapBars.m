function h = plotLapBars(ax, res, sel)
% Run editor timeline as laps: one bar per lap, height = lap time (orange =
% mis-cut). The x axis is still time, so a bar is as wide as its lap took
% and zooming, cropping and splitting work as on plotRunTimeline. The height
% stops at 1.6 x the selected runs' median lap; longer laps have their time
% written on top. h.patch (one per run), h.cursor and h.now (the bar of the
% lap on the map, see markTimelineLap) are what the editor changes later.
[LAP, ~] = columnIndex();
resetAx(ax);
x = @(k) reshape(tToX(res, res.t(k)), 1, []);
L = res.laps;
T = L(:, LAP.time)';
ok = res.lapValid(:)' > 0;
mine = ismember(L(:, LAP.run)', sel);
ref = T(mine & ok);
if isempty(ref)
    ref = T(mine);
end
m = median(ref);
cap = 1.6 * m;
yTop = 1.25 * cap;
n = numel(res.runName);
h.patch = gobjects(n, 1);
for r = 1:n
    xr = x([res.runStart(r), res.runEnd(r)]);
    on = ismember(r, sel);
    h.patch(r) = patch(ax, xr([1 2 2 1]), [0 0 yTop yTop], pal('blue'), 'FaceAlpha', 0.04 + 0.06 * on, ...
        'EdgeColor', pal('blue'), 'LineWidth', 0.5 + 1.5 * on);
    text(ax, xr(1), yTop * 0.985, [' ' res.runName{r}], 'VerticalAlignment', 'top', 'FontSize', 9, 'Clipping', 'on');
end
a = x(L(:, LAP.startIdx));
b = x(L(:, LAP.endIdx));
g = 0.08 * (b - a);
X = [a + g; b - g; b - g; a + g];
H = min(T, cap);
Y = [0 * H; 0 * H; H; H];
kind = {ok & mine, [0.25 0.52 0.85], 1;  ~ok & mine, [0.95 0.55 0.15], 1;  ~mine, [0.5 0.5 0.5], 0.4};
for q = 1:3
    if any(kind{q, 1})
        patch(ax, X(:, kind{q, 1}), Y(:, kind{q, 1}), kind{q, 2}, 'FaceAlpha', kind{q, 3}, 'EdgeColor', 'none');
    end
end
for q = find(T > cap & mine)
    text(ax, (a(q) + b(q)) / 2, cap, sprintf('%.0f s', T(q)), 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'bottom', 'FontSize', 9, 'Clipping', 'on');
end
xl = x([1 numel(res.t)]);
plot(ax, xl, [m m], ':', 'Color', [0.7 0.7 0.7]);
h.now = patch(ax, NaN(4, 1), NaN(4, 1), 'w', 'EdgeColor', 'k');
h.band = [];
h.isBars = true;
h.cursor = plot(ax, [NaN NaN], [0 yTop], '-', 'Color', [0.85 0.33 0.1]);
set(ax.Children, 'HitTest', 'off', 'PickableParts', 'none');
ylim(ax, [0 yTop]);
xlim(ax, xl);
grid(ax, 'on');
ax.XGrid = 'off';
try
    ax.Toolbar.Visible = 'off';
catch
end
disableDefaultInteractivity(ax);
xlabel(ax, 'Lap');
ylabel(ax, 'Lap time (s)');
name = sprintf('%d runs', numel(sel));
if isscalar(sel)
    name = res.runName{sel};
end
title(ax, {sprintf('%s: %d laps (%d valid), median %.1f s', name, nnz(mine), nnz(mine & ok), m), ...
    'Blue = lap, orange = mis-cut, white = lap on the map'}, 'FontWeight', 'normal');
end
