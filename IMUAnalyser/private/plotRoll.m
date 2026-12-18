function plotRoll(ax, res, r, linesOnly, sets)
% Body roll against lateral g, with the fitted roll gradient.
% r = run number; 0 = all selected runs, each in its own colour with its
% own fitted line (to compare them); -1 = all selected runs as one cloud.
% linesOnly = true: the fitted lines without the dots.
% A run that corners only one way (e.g. a skidpad) can't fix the roll zero
% itself, so its line is fitted through the zero found from all moving
% data in the log (both ways), and drawn dashed.
% sets: what to compare, as in plotGG.
if nargin < 4
    linesOnly = false;
end
if nargin < 5
    sets = [];
end
resetAx(ax);
if all(isnan(res.roll))
    title(ax, {'Roll not available', 'Choose "Roll/pitch corrected" in Settings'}, 'FontWeight', 'normal');
    return;
end
moving = res.vG > 3 & ~isnan(res.roll);
sel = res.runSel > 0 & moving;
if r > 0
    sel = sel & res.runSel == r;
end
% 10 Hz
idx = find(sel);
idx = idx(1:10:end);
if isempty(idx)
    title(ax, 'No moving data');
    return;
end
x = res.latG(idx);
y = res.roll(idx);
% roll zero (deg) from all moving data in the log, for one-sided fits
all10 = find(moving);
all10 = all10(1:10:end);
[~, zeroAll] = fitRollGradient(res.latG(all10), res.roll(all10), true(numel(all10), 1), 30);
zeroTxt = 'zero from the whole log';
if isnan(zeroAll)
    zeroAll = 0;
    zeroTxt = 'zero assumed 0 deg';
end
sets = compareItems(res, unique(res.runSel(idx))', sets);
byRun = r == 0 && numel(sets) > 1;
if byRun
    cols = runColours(numel(sets));
    hl = gobjects(0);
    leg = {};
    for q = 1:numel(sets)
        k = ismember(res.runSel(idx), sets(q).runs);
        col = cols(q, :);
        if ~any(k), continue; end
        if ~linesOnly
            h = scatter(ax, x(k), y(k), 8, col, 'filled', 'MarkerFaceAlpha', 0.3, 'MarkerEdgeColor', 'none');
            addTips(h, 'Item', repmat(string(sets(q).name), nnz(k), 1), 'Run', runOf(res, idx(k)), 'Lat g (g)', x(k), 'Roll (deg)', y(k), ...
                'Speed (km/h)', res.v(idx(k)) * 3.6, 'Lap', res.lapOf(idx(k)), 'Time', tStr(res, res.t(idx(k))));
        end
        [hl(end + 1), txt] = drawRollFit(ax, x(k), y(k), col, zeroAll); %#ok<AGROW>
        leg{end + 1} = sprintf('%s  %s', sets(q).name, txt); %#ok<AGROW>
    end
    legend(ax, hl, leg, 'Location', 'southoutside', 'Interpreter', 'none', 'AutoUpdate', 'off');
    sub = 'Roll gradient per item: solid = fitted from cornering both ways';
    if any(contains(leg, 'one way'))
        sub = sprintf('Dashed = one way only, fitted through the %s (%.2f deg)', zeroTxt, zeroAll);
    end
else
    if ~linesOnly
        h = plot(ax, x, y, '.', 'Color', pal('grey'), 'MarkerSize', 6);
        addTips(h, 'Lat g (g)', x, 'Roll (deg)', y, 'Speed (km/h)', res.v(idx) * 3.6, 'Run', runOf(res, idx), ...
            'Lap', res.lapOf(idx), 'Time', tStr(res, res.t(idx)));
    end
    [~, sub] = drawRollFit(ax, x, y, pal('blue'), zeroAll);
    sub = ['Roll gradient ' sub];
    if contains(sub, 'one way')
        sub = sprintf('%s; %s %.2f deg', sub, zeroTxt, zeroAll);
    end
end
grid(ax, 'on');
xlabel(ax, 'Lateral g (+ = left turn)');
ylabel(ax, 'Roll (deg, + = rolled right)');
nm = 'All selected runs';
if r > 0
    nm = res.runName{r};
elseif byRun
    nm = sprintf('%d compared', numel(sets));
end
title(ax, {sprintf('Body roll - %s', nm), sub}, 'FontWeight', 'normal');
end
