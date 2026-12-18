function plotGG(ax, res, r, outlinesOnly, sets)
% g-g diagram: longitudinal vs lateral g with a 95th-percentile outline.
% r = run number; 0 = compare: each item in "sets" in its own colour with
% its own outline; -1 = all selected runs as one cloud.
% sets = struct array (name, runs) of what to compare, e.g. a split group
% as one item (see compareSets in the app); empty = one item per run.
% outlinesOnly = true: outlines without the dots.
if nargin < 4
    outlinesOnly = false;
end
if nargin < 5
    sets = [];
end
resetAx(ax);
sel = res.runSel > 0 & res.vG > 3;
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
y = res.lonG(idx);
sets = compareItems(res, unique(res.runSel(idx))', sets);
byRun = r == 0 && numel(sets) > 1;
if byRun
    % one colour per item: dots (see-through, so overlaps show), outline and
    % legend entry with that item's limits
    cols = runColours(numel(sets));
    hl = gobjects(0);
    leg = {};
    for q = 1:numel(sets)
        k = ismember(res.runSel(idx), sets(q).runs);
        col = cols(q, :);
        if ~any(k), continue; end
        if ~outlinesOnly
            h = scatter(ax, x(k), y(k), 8, col, 'filled', 'MarkerFaceAlpha', 0.3, 'MarkerEdgeColor', 'none');
            addTips(h, 'Item', repmat(string(sets(q).name), nnz(k), 1), 'Run', runOf(res, idx(k)), 'Lat g (g)', x(k), 'Long g (g)', y(k), ...
                'Combined (g)', hypot(x(k), y(k)), 'Speed (km/h)', res.v(idx(k)) * 3.6, 'Lap', res.lapOf(idx(k)), 'Time', tStr(res, res.t(idx(k))));
        end
        % outline (NaN if an item has too few samples for one: it still gets
        % a legend entry with its limits)
        [ox, oy] = ggOutline(x(k), y(k));
        if isempty(ox)
            ox = NaN;
            oy = NaN;
        end
        hl(end + 1) = plot(ax, ox, oy, '.-', 'Color', col, 'LineWidth', 2, 'MarkerSize', 12); %#ok<AGROW>
        addTips(hl(end), 'Item', repmat(string(sets(q).name), numel(ox), 1), '95th pct combined g', hypot(ox, oy));
        leg{end + 1} = sprintf('%s  (brake %.2f, accel %.2f, lat %.2f g)', sets(q).name, ...
            prctile(-y(k), 99.5), prctile(y(k), 99.5), prctile(abs(x(k)), 99.5)); %#ok<AGROW>
    end
    if ~isempty(hl)
        legend(ax, hl, leg, 'Location', 'southoutside', 'Interpreter', 'none', 'AutoUpdate', 'off');
    end
else
    if ~outlinesOnly
        h = plot(ax, x, y, '.', 'Color', pal('grey'), 'MarkerSize', 6);
        addTips(h, 'Lat g (g)', x, 'Long g (g)', y, 'Combined (g)', hypot(x, y), 'Speed (km/h)', res.v(idx) * 3.6, ...
            'Run', runOf(res, idx), 'Lap', res.lapOf(idx), 'Time', tStr(res, res.t(idx)));
    end
    [ox, oy] = ggOutline(x, y);
    if ~isempty(ox)
        plot(ax, ox, oy, '.-', 'Color', pal('blue'), 'LineWidth', 2, 'MarkerSize', 12);
    end
end
th = linspace(0, 2 * pi, 100);
if ~isnan(res.gCeiling)
    guide(plot(ax, res.gCeiling * cos(th), res.gCeiling * sin(th), '--', 'Color', pal('dash')));
end
axis(ax, 'equal');
grid(ax, 'on');
lim = max(1, ceil(max(abs([x; y])) * 10) / 10);
xlim(ax, [-lim lim]);
ylim(ax, [-lim lim]);
xlabel(ax, 'Lateral g (+ = left turn)');
ylabel(ax, 'Longitudinal g (+ = accelerating)');
nm = 'All selected runs';
if r > 0
    nm = res.runName{r};
elseif byRun
    nm = sprintf('%d compared', numel(sets));
end
title(ax, {sprintf('g-g diagram - %s', nm), sprintf('All shown: brake %.2f g | accel %.2f g | lateral %.2f g (99.5th pct)', ...
    prctile(-y, 99.5), prctile(y, 99.5), prctile(abs(x), 99.5))}, 'FontWeight', 'normal');
end
