function h = plotPeaks(axs, K, labelled)
% Make the max / min marks of the lines K (peakLines) on a plot tab's axes
% (axs, from plotXY), not placed yet: movePeaks does that. One row per line:
% max mark, min mark and, if labelled, the two values as text.
units = unique({K.unit}, 'stable');
h = gobjects(numel(K), 2 + 2 * labelled);
twoSided = isscalar(axs) && numel(units) == 2;         % left and right y axes
for k = 1:numel(K)
    u = find(strcmp(units, K(k).unit));
    ax = axs(min(u, numel(axs)));                      % a panel per unit, or one plot
    if twoSided
        sides = {'left', 'right'};
        yyaxis(ax, sides{u});
    end
    look = {'Parent', ax, 'HandleVisibility', 'off', 'PickableParts', 'none'};
    dots = {'LineStyle', 'none', 'MarkerSize', 7, 'MarkerFaceColor', K(k).colour, 'MarkerEdgeColor', 'k'};
    h(k, 1) = line(NaN, NaN, 'Marker', '^', dots{:}, look{:});
    h(k, 2) = line(NaN, NaN, 'Marker', 'v', dots{:}, look{:});
    if labelled
        txt = {'FontSize', 9, 'FontWeight', 'bold', 'Color', K(k).colour, 'HorizontalAlignment', 'center'};
        h(k, 3) = text(NaN, NaN, '', 'VerticalAlignment', 'bottom', txt{:}, look{:});
        h(k, 4) = text(NaN, NaN, '', 'VerticalAlignment', 'top', txt{:}, look{:});
    end
end
if twoSided
    yyaxis(axs, 'left');
end
end
