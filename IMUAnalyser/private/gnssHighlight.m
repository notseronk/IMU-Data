function gnssHighlight(h, ax, res, sel, rng)
% Recolour the GNSS map drawn by plotGnssMap for a new selection (sel, run
% numbers) or tool preview (rng, rows of [start end] logger times),
% without redrawing the rest. Also re-fits the zoom to what is highlighted.
if isempty(h.hi) || ~isvalid(h.hi), return; end
jj = zeros(1, 0);
if ~isempty(rng)
    for q = 1:size(rng, 1)
        k = find(res.t >= rng(q, 1) & res.t <= rng(q, 2));
        jj = [jj, k(1:10:end)']; %#ok<AGROW>
    end
    name = 'Preview';
else
    for r = sel(:)'
        jj = [jj, res.runStart(r):10:res.runEnd(r)]; %#ok<AGROW>
    end
    if isscalar(sel), name = res.runName{sel}; else, name = sprintf('%d runs', numel(sel)); end
end
jj = jj(isfinite(res.posX(jj)));
box = h.all;  ttl = 'GNSS position (grey = all driving)';
if isempty(jj)
    set(h.hi, 'XData', NaN, 'YData', NaN, 'CData', NaN);
    h.cb.Visible = 'off';
else
    set(h.hi, 'XData', res.posX(jj), 'YData', res.posY(jj), 'CData', res.vG(jj) * 3.6);
    addTips(h.hi, 'Time', tStr(res, res.t(jj)), 'GNSS speed (km/h)', res.vG(jj) * 3.6, 'Lap', res.lapOf(jj));
    h.cb.Visible = 'on';
    box = [res.posX(jj), res.posY(jj)];
    ttl = sprintf('%s (by speed)', name);
end
if ~isempty(h.lineTxt), ttl = {ttl, h.lineTxt}; end
if ~isempty(box)
    % 1st-99th percentile, so a few stray fixes far away don't shrink the track
    lo = [pctile(box(:, 1), 1), pctile(box(:, 2), 1)];  hi = [pctile(box(:, 1), 99), pctile(box(:, 2), 99)];
    if ~isempty(res.lapLineXY), lo = min([lo; res.lapLineXY]);  hi = max([hi; res.lapLineXY]); end
    pad = max(5, 0.08 * max(hi - lo));
    xlim(ax, [lo(1) - pad, hi(1) + pad]);  ylim(ax, [lo(2) - pad, hi(2) + pad]);
end
title(ax, ttl, 'FontWeight', 'normal');
end
