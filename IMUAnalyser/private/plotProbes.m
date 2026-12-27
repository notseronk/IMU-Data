function h = plotProbes(axs, at, kind)
% Draw a plot tab's probes on its axes (axs, one per panel): a line at each
% x in at, labelled along the line (so close ones don't overlap) on the top panel. kind: see probeAxis. Returns the lines,
% one row per probe and one column per panel.
h = gobjects(numel(at), numel(axs));
for p = 1:numel(axs)
    for k = 1:numel(at)
        h(k, p) = xline(axs(p), at(k), '-', 'Color', pal('probe'), 'LineWidth', 1.3, 'FontSize', 9, ...
            'HandleVisibility', 'off', 'PickableParts', 'none', 'LabelOrientation', 'aligned', 'LabelVerticalAlignment', 'bottom');
        if p == 1
            h(k, p).Label = probeText(at(k), kind);
        end
    end
end
end
