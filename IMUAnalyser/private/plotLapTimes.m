function plotLapTimes(ax, res, hand)
% Lap times per run (x = mis-cut), plus hand times if any were typed in
[LAP, ~] = columnIndex();
resetAx(ax);
if isempty(res.laps)
    title(ax, 'No complete laps');
    return;
end
cols = lines(7);
leg = {};
hs = gobjects(0);
runs = unique(res.laps(:, LAP.run))';
for q = 1:numel(runs)
    r = runs(q);
    col = cols(mod(q - 1, 7) + 1, :);
    rows = find(res.laps(:, LAP.run) == r);
    good = rows(res.lapValid(rows));
    bad = rows(~res.lapValid(rows));
    if ~isempty(good)       % (a run whose laps are all mis-cut has no valid laps to draw)
        hs(end + 1) = plot(ax, res.laps(good, LAP.num), res.laps(good, LAP.time), '-o', 'Color', col, 'MarkerSize', 4, 'MarkerFaceColor', col); %#ok<AGROW>
        addTips(hs(end), 'Run', repmat(string(res.runName{r}), numel(good), 1), 'Lap', res.laps(good, LAP.num), 'Lap time (s)', res.laps(good, LAP.time), ...
            'Closes to (m)', res.lapClose(good), 'Start', tStr(res, res.t(res.laps(good, LAP.startIdx))));
        leg{end + 1} = res.runName{r}; %#ok<AGROW>
    end
    if ~isempty(bad)
        hb = plot(ax, res.laps(bad, LAP.num), res.laps(bad, LAP.time), 'x', 'Color', col, 'MarkerSize', 8, 'LineWidth', 1.5);
        addTips(hb, 'Run', repmat(string(res.runName{r}), numel(bad), 1), 'Lap', res.laps(bad, LAP.num), 'Lap time (s)', res.laps(bad, LAP.time), ...
            'Closes to (m)', res.lapClose(bad), 'Status', repmat("MIS-CUT", numel(bad), 1));
        if isempty(good)    % the crosses stand in for the run in the legend
            hs(end + 1) = hb; %#ok<AGROW>
            leg{end + 1} = res.runName{r}; %#ok<AGROW>
        end
    end
end
hasHand = ~isnan(hand(:));
if any(hasHand)
    hs(end + 1) = plot(ax, res.laps(hasHand, LAP.num), hand(hasHand), 'ks', 'MarkerSize', 7, 'LineWidth', 1.2);
    addTips(hs(end), 'Run', string(res.runName(res.laps(hasHand, LAP.run))), 'Lap', res.laps(hasHand, LAP.num), 'Hand time (s)', hand(hasHand), ...
        'Logged (s)', res.laps(hasHand, LAP.time), 'Difference (s)', res.laps(hasHand, LAP.time) - hand(hasHand));
    leg{end + 1} = 'Hand timing';
end
legend(ax, hs, leg, 'Location', 'northeast');
grid(ax, 'on');
xlabel(ax, 'Lap number (full laps; standing start not counted)');
ylabel(ax, 'Lap time (s)');
title(ax, {'Logged lap times per run', 'x = mis-cut lap (does not close on itself). Type hand times into the table to compare.'}, 'FontWeight', 'normal');
end
