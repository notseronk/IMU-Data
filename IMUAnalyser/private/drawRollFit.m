function [h, txt] = drawRollFit(ax, x, y, col, zeroAll)
% Fit and draw one roll-gradient line. Cornering both ways (>= 3 s each,
% |lat g| > 0.2): ordinary straight-line fit, solid. One way only (>= 3 s):
% slope through the given roll zero, dashed. Otherwise nothing is drawn
% (h is an empty line, so it can still have a legend entry).
[slope, offset] = fitRollGradient(x, y, true(size(x)), 30);   % 30 samples = 3 s at 10 Hz
style = '-';
txt = sprintf('%.2f deg/g', slope);
if isnan(slope)
    use = abs(x) > 0.2 & ~isnan(y);
    if nnz(use) > 30
        % least squares through the zero
        xu = x(use);
        slope = sum(xu .* (y(use) - zeroAll)) / sum(xu .^ 2);
        offset = zeroAll;
        style = '--';
        txt = sprintf('%.2f deg/g (one way only)', slope);
    else
        txt = 'not fitted: needs >= 3 s of firm cornering';
    end
end
if isnan(slope)
    h = plot(ax, NaN, NaN, '-', 'Color', col, 'LineWidth', 2);
else
    xl = [min([x; 0]) max([x; 0])];                    % through 0 g so the zero shows
    h = plot(ax, xl, slope * xl + offset, style, 'Color', col, 'LineWidth', 2);
    addTips(h, 'Roll gradient (deg/g)', [slope slope], 'Roll at 0 g (deg)', [offset offset]);
end
end
