function h = plotRunEnd(ax, res, rng, k, src)
% Close-up of one end of the range rng (k = 1 start, 2 end) for the Crop and
% Add run tools: speed for 15 s either side, the part that is kept shaded.
% x axis = seconds from the end as it is now (h.t0). Returns the line and
% shading, which the app moves while the end is dragged.
[LAP, ~] = columnIndex();
resetAx(ax);
h.t0 = rng(k);  w = 15;
ii = find(res.t >= h.t0 - w & res.t <= h.t0 + w);
v = res.vG;  if strcmp(src, 'inv') && any(isfinite(res.vInv)), v = res.vInv; end
top = max([20; 1.15 * 3.6 * reshape(v(ii), [], 1)]);
x = res.t(ii) - h.t0;  y = 3.6 * v(ii);
x(find(diff(res.t(ii)) > 1) + 1) = NaN;                 % logger off: leave a gap
h.keep = patch(ax, NaN(1, 4), [0 0 top top], [0.85 0.33 0.1], 'FaceAlpha', 0.22, 'EdgeColor', 'none');
plot(ax, x, y, 'Color', [0.75 0.75 0.75], 'LineWidth', 1.2);
cuts = unique(res.t([res.laps(:, LAP.startIdx); res.laps(:, LAP.endIdx)])) - h.t0;
cuts = cuts(abs(cuts) < w);
if ~isempty(cuts), xline(ax, cuts(:)', ':', 'Color', [0.55 0.55 0.55], 'LineWidth', 1.2); end
h.line = plot(ax, [0 0], [0 top], '-', 'Color', [0.85 0.33 0.1], 'LineWidth', 2.5);
if k == 1, h.keep.XData = [0 w w 0]; else, h.keep.XData = [-w 0 0 -w]; end
xlim(ax, [-w w]);  ylim(ax, [0 top]);  grid(ax, 'on');
name = {'Start', 'End'};
title(ax, sprintf('%s  %s', name{k}, clockStr(res, rng(k))), 'FontWeight', 'normal', 'FontSize', 10);
xlabel(ax, 'Seconds (dotted = lap cut)');  ylabel(ax, 'km/h');
ax.FontSize = 9;
set(ax.Children, 'HitTest', 'off', 'PickableParts', 'none');
try ax.Toolbar.Visible = 'off'; catch, end
disableDefaultInteractivity(ax);
end
