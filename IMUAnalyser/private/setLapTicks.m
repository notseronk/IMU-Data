function setLapTicks(ax, res, sel)
% Lap numbers under the bars of plotLapBars, spaced to suit the zoom
[LAP, ~] = columnIndex();
L = res.laps(ismember(res.laps(:, LAP.run), sel), :);
x = (tToX(res, res.t(L(:, LAP.startIdx))) + tToX(res, res.t(L(:, LAP.endIdx)))) / 2;
in = x(:) >= ax.XLim(1) & x(:) <= ax.XLim(2);
steps = [1 2 5 10 20 50 100 200];
step = steps(find(nnz(in) ./ steps <= 16, 1));
if isempty(step)
    step = steps(end);
end
in = in & (mod(L(:, LAP.num), step) == 0 | L(:, LAP.num) == 1);
% no overlapping numbers where laps are bunched up (skidpad)
k = find(in);
keep = false(size(k));
last = -Inf;
for q = 1:numel(k)
    if x(k(q)) - last >= 0.035 * diff(ax.XLim)
        keep(q) = true;
        last = x(k(q));
    end
end
k = k(keep);
set(ax, 'XTick', x(k), 'XTickLabel', compose('%d', L(k, LAP.num)), 'XTickLabelRotation', 0);
end
