function plotSpeedTime(ax, res, r, src)
% Speed against time for one run. src = 'gnss', 'inv' or 'both'.
% Time is seconds from the start of the run; dashed lines mark the lap cuts.
[LAP, ~] = columnIndex();
resetAx(ax);
if ~isnumeric(r) || r < 1 || r > numel(res.runName), title(ax, 'No runs'); return; end
ii = res.runStart(r):res.runEnd(r);
step = max(10, ceil(numel(ii) / 40000));            % ~10 Hz, thinner for very long runs
ii = ii(1:step:end);
tt = res.t(ii) - res.t(res.runStart(r));
haveInv = any(~isnan(res.vInv(ii)));
if ~haveInv && ~strcmp(src, 'gnss')
    text(ax, 0.5, 0.5, 'No inverter speed in this log', 'Units', 'normalized', 'HorizontalAlignment', 'center');
    title(ax, res.runName{r}, 'FontWeight', 'normal');  return;
end
names = {};  hs = [];
if ~strcmp(src, 'inv')
    h = plot(ax, tt, res.vG(ii) * 3.6, '-', 'Color', pal('blue'), 'LineWidth', 1.2);
    addTips(h, 'GNSS speed (km/h)', res.vG(ii) * 3.6, 'Time in run (s)', tt, 'Lap', res.lapOf(ii), 'Time', tStr(res, res.t(ii)));
    hs(end + 1) = h;  names{end + 1} = 'GNSS ground speed'; %#ok<AGROW>
end
if ~strcmp(src, 'gnss')
    h = plot(ax, tt, res.vInv(ii) * 3.6, '-', 'Color', [0.85 0.4 0.1], 'LineWidth', 1.2);
    addTips(h, 'Inverter speed (km/h)', res.vInv(ii) * 3.6, 'Time in run (s)', tt, 'Lap', res.lapOf(ii), 'Time', tStr(res, res.t(ii)));
    hs(end + 1) = h;  names{end + 1} = 'Inverter wheel speed'; %#ok<AGROW>
end
% lap cuts
rows = find(res.laps(:, LAP.run) == r);
yl = ylim(ax);  top = yl(2);
for q = rows(:)'
    x = res.t(res.laps(q, LAP.startIdx)) - res.t(res.runStart(r));
    c = [0.35 0.35 0.35];  if ~res.lapValid(q), c = [0.7 0.7 0.7]; end
    guide(plot(ax, [x x], yl, '--', 'Color', c));
    text(ax, x, top, sprintf(' L%d', res.laps(q, LAP.num)), 'VerticalAlignment', 'top', 'FontSize', 8, 'Color', c, 'PickableParts', 'none');
end
if ~isempty(rows)
    x = res.t(res.laps(rows(end), LAP.endIdx)) - res.t(res.runStart(r));
    guide(plot(ax, [x x], yl, '--', 'Color', [0.35 0.35 0.35]));
end
grid(ax, 'on');  xlim(ax, [0 max(tt)]);  ylim(ax, yl);
xlabel(ax, 'Time since run start (s)');  ylabel(ax, 'Speed (km/h)');
legend(ax, hs, names, 'Location', 'northeast');
ttl = sprintf('%s - speed vs time (max %.0f km/h)', res.runName{r}, max(res.vG(res.runStart(r):res.runEnd(r))) * 3.6);
if strcmp(src, 'inv'), ttl = sprintf('%s - speed vs time (max %.0f km/h)', res.runName{r}, max(res.vInv(res.runStart(r):res.runEnd(r))) * 3.6); end
title(ax, ttl, 'FontWeight', 'normal');
end
