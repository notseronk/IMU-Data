function gnssHighlight(h, ax, res, sel, rng, ttl0, keepView)
% Recolour the GNSS map drawn by plotGnssMap for a new selection (sel, run
% numbers) or tool preview (rng, rows of [start end] logger times),
% without redrawing the rest (ttl0: title for a preview; keepView: leave the zoom and colour limits). Also re-fits the zoom to what is highlighted,
% and shows the lap lines of the runs highlighted (of every run when none is).
if isempty(h.hi) || ~isvalid(h.hi), return; end
% samples to draw; first one of each piece
jj = zeros(1, 0);
first = zeros(1, 0);
if ~isempty(rng)
    for q = 1:size(rng, 1)
        k = find(res.t >= rng(q, 1) & res.t <= rng(q, 2));
        [jj, first] = addPiece(res, jj, first, k(1:10:end)');
    end
    name = 'Preview';
else
    for r = sel(:)'
        [jj, first] = addPiece(res, jj, first, res.runStart(r):10:res.runEnd(r));
    end
    if isscalar(sel)
        name = res.runName{sel};
    else
        name = sprintf('%d runs', numel(sel));
    end
end
if nargin < 7
    keepView = false;
end
box = h.all;
ttl = 'GNSS position (grey = all driving)';
if isempty(jj)
    set(h.hi, 'XData', NaN, 'YData', NaN, 'CData', NaN);
    set([h.edge, h.start], 'XData', NaN, 'YData', NaN);
    set(h.arrows, 'Vertices', NaN(3, 2), 'Faces', [1 2 3]);
    h.grey.Color = [0.7 0.7 0.7];
    h.cb.Visible = 'off';
else
    set(h.hi, 'XData', res.posX(jj), 'YData', res.posY(jj), 'CData', res.vG(jj) * 3.6);
    addTips(h.hi, 'Time', tStr(res, res.t(jj)), 'GNSS speed (km/h)', res.vG(jj) * 3.6, 'Lap', res.lapOf(jj));
    h.cb.Visible = 'on';
    lim = [pctile(res.vG(jj) * 3.6, 1), pctile(res.vG(jj) * 3.6, 99)];      % so a GNSS speed spike doesn't wash the colours out
    if keepView
    elseif diff(lim) > 0
        clim(ax, lim);
    else
        clim(ax, 'auto');
    end
    box = [res.posX(jj), res.posY(jj)];
    h.grey.Color = [0.4 0.4 0.4];                        % dimmed, so the selected runs stand out
    % outline broken between runs, at gaps and at jumps
    xe = box(:, 1);
    xe([false; pathBreaks(box(:, 1), box(:, 2), res.t(jj))]) = NaN;
    set(h.edge, 'XData', xe, 'YData', box(:, 2));
    set(h.start, 'XData', res.posX(first), 'YData', res.posY(first));
    sz = max(2, 0.03 * max([pctile(box(:, 1), 99) - pctile(box(:, 1), 1), pctile(box(:, 2), 99) - pctile(box(:, 2), 1)]));
    [V, F] = directionArrows(box(:, 1), box(:, 2), res.t(jj), 10, sz);
    set(h.arrows, 'Vertices', V, 'Faces', F);
    ttl = sprintf('%s (by speed; green = start)', name);
    if nargin > 5 && ~isempty(ttl0)
        ttl = ttl0;
    end
end
shown = unique(res.runSel(jj));
shown = shown(shown > 0);
if isempty(jj)
    shown = 1:numel(res.runName);
end
[L, lineTxt] = drawLines(h.line, ax, res, shown);
% ttl may already be two lines
if ~isempty(lineTxt)
    ttl = [cellstr(ttl), {lineTxt}];
end
if ~isempty(box) && ~keepView
    % 1st-99th percentile, so a few stray fixes far away don't shrink the track
    lo = [pctile(box(:, 1), 1), pctile(box(:, 2), 1)];
    hi = [pctile(box(:, 1), 99), pctile(box(:, 2), 99)];
    if ~isempty(L)
        lo = min([lo; L(:, 1:2); L(:, 3:4)]);
        hi = max([hi; L(:, 1:2); L(:, 3:4)]);
    end
    pad = max(5, 0.08 * max(hi - lo));
    xlim(ax, [lo(1) - pad, hi(1) + pad]);
    ylim(ax, [lo(2) - pad, hi(2) + pad]);
end
title(ax, ttl, 'FontWeight', 'normal');
end

function [L, txt] = drawLines(hLine, ax, res, runs)
% Draw the lap lines of runs (each different line once, rows of
% [x1 y1 x2 y2]), labelled; txt = how many laps they cut, for the title
[LAP, ~] = columnIndex();
L = res.runLineXY(runs, :);
L = unique(L(isfinite(L(:, 1)), :), 'rows', 'stable');
delete(getappdata(hLine, 'labels'));
n = size(L, 1);
set(hLine, 'XData', reshape([L(:, [1 3]), NaN(n, 1)]', [], 1), 'YData', reshape([L(:, [2 4]), NaN(n, 1)]', [], 1));
labels = gobjects(n, 1);
for q = 1:n
    labels(q) = text(ax, L(q, 3), L(q, 4), '  lap line', 'Color', pal('lapLine'), 'FontWeight', 'bold', 'HitTest', 'off');
end
setappdata(hLine, 'labels', labels);
txt = '';
if n > 0
    txt = sprintf('Lap line: %d laps', nnz(res.laps(:, LAP.src) == 2 & ismember(res.laps(:, LAP.run), runs)));
end
end

function [jj, first] = addPiece(res, jj, first, k)
% Add one run's samples (those with a GNSS position), and note its start
k = k(isfinite(res.posX(k)));
if isempty(k), return; end
jj = [jj, k];
first = [first, k(1)];
end
