function plotStep(ax, D, runName)
% Draw a signal before (grey) and after (blue) one processing step: D from
% stepSignals. Gaps in the data are left empty.
resetAx(ax);
if isempty(D.before)
    ax.Visible = 'off';
    text(ax, 0.5, 0.5, D.note, 'Units', 'normalized', 'HorizontalAlignment', 'center');
    return;
end
t = D.t(:);
Y = [D.before(:), D.after(:)];
gap = find(diff(t) > maxGap());
at = [(1:numel(t))'; gap + 0.5];                          % an empty reading in each gap breaks the line
[~, k] = sort(at);
t = [t; t(gap)];
Y = [Y; NaN(numel(gap), 2)];
h1 = plot(ax, t(k), Y(k, 1), 'Color', [0.6 0.6 0.6], 'LineWidth', 0.75);
h2 = plot(ax, t(k), Y(k, 2), 'Color', [0.13 0.55 0.9], 'LineWidth', 1.5);
legend(ax, [h1 h2], {D.beforeName, D.afterName}, 'Location', 'northeast');
title(ax, runName);
xlabel(ax, 'Time into the run (s)');
ylabel(ax, D.label);
grid(ax, 'on');
if t(end) > t(1)
    xlim(ax, [min(t), max(t)]);
end
if ~isnan(D.yMax)
    ylim(ax, [0, max(D.yMax, 1)]);
end
end
