function h = plotGnssMap(ax, res, sel, rng)
% GNSS position: all driving in dim grey, the selected runs (sel, run
% numbers; empty = none) coloured by speed on top, with a green dot at each
% start and arrows for the direction, and the lap line in red. rng
% (optional, rows of [start end] logger times) colours those stretches
% instead: the preview of a run tool. h.marker is the dot the editor moves
% to show where the car was at the time under the pointer. A later change
% of selection only needs gnssHighlight(h, ...), not a full redraw.
[LAP, ~] = columnIndex();
resetAx(ax);
h.marker = plot(ax, NaN, NaN);
h.hi = [];
h.grey = [];
h.same = [];
if isempty(res.posOrigin)
    text(ax, 0.5, 0.5, {'No GNSS position in this log', '(latitude/longitude, CAN ID 0xD1)'}, 'Units', 'normalized', ...
        'HorizontalAlignment', 'center');
    axis(ax, 'off');
    return;
end
ii = 1:10:numel(res.t);
ii = ii(res.vG(ii) > 1 & isfinite(res.posX(ii)));
h.grey = plot(ax, res.posX(ii), res.posY(ii), '.', 'MarkerSize', 3);
h.all = [res.posX(ii), res.posY(ii)];                 % for the zoom when nothing is highlighted
h.same = plot(ax, NaN, NaN, '-', 'Color', [0.5 0.5 0.5 0.45], 'LineWidth', 0.5);   % the other laps of the run (gnssLap)
h.edge = plot(ax, NaN, NaN, 'k-', 'LineWidth', 7);     % dark outline of the selected runs
h.hi = scatter(ax, NaN, NaN, 22, NaN, 'filled');
h.arrows = patch(ax, 'Vertices', NaN(3, 2), 'Faces', [1 2 3], 'FaceColor', 'w', 'EdgeColor', 'k');
h.start = plot(ax, NaN, NaN, 'o', 'MarkerSize', 9, 'MarkerFaceColor', pal('start'), 'MarkerEdgeColor', 'k');
guide([h.same; h.edge; h.start]);
guide(h.arrows);
colormap(ax, pal('heat'));
h.cb = colorbar(ax, 'southoutside');          % below: the map needs the width
  h.cb.Label.String = 'Speed (km/h)';
h.lineTxt = '';
if ~isempty(res.lapLineXY)
    L = res.lapLineXY;
    plot(ax, L(:, 1), L(:, 2), '-', 'Color', [0.85 0.1 0.1], 'LineWidth', 3);
    text(ax, L(2, 1), L(2, 2), '  lap line', 'Color', [0.85 0.1 0.1], 'FontWeight', 'bold');
    h.lineTxt = sprintf('Lap line: %d laps', nnz(res.laps(:, LAP.src) == 2));
end
h.marker = plot(ax, NaN, NaN, 'o', 'MarkerSize', 11, 'MarkerFaceColor', 'w', 'MarkerEdgeColor', 'k', 'LineWidth', 1.5);
set(h.marker, 'HitTest', 'off', 'PickableParts', 'none');
axis(ax, 'equal');
grid(ax, 'on');
xlabel(ax, 'East (m)');
ylabel(ax, 'North (m)');
if nargin < 4
    rng = zeros(0, 2);
end
gnssHighlight(h, ax, res, sel, rng);
end
