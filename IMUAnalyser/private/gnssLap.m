function gnssLap(h, ax, res, q, moveView)
% Show one lap (q, row of res.laps) on the GNSS map drawn by plotGnssMap,
% with the rest of its run as a faint line (h.same). The zoom and colour
% scale are the whole run's, so they hold still from lap to lap.
% moveView = false: they are already set (only the lap changes).
if isempty(h.hi) || ~isvalid(h.hi), return; end
[LAP, ~] = columnIndex();
r = res.laps(q, LAP.run);
run = getappdata(h.same, 'run');
if isempty(run) || run.r ~= r
    jj = res.runStart(r):10:res.runEnd(r);
    jj = jj(isfinite(res.posX(jj)));
    x = res.posX(jj);
    y = res.posY(jj);
    v = res.vG(jj) * 3.6;
    run = struct('r', r, 'lim', [], 'clim', []);
    if ~isempty(jj)
        run.lim = [pctile(x, 1), pctile(x, 99), pctile(y, 1), pctile(y, 99)];
        if isfinite(res.runLineXY(r, 1))           % the run's lap line
            P = reshape(res.runLineXY(r, :), 2, 2)';
            run.lim = [min([run.lim(1); P(:, 1)]), max([run.lim(2); P(:, 1)]), min([run.lim(3); P(:, 2)]), max([run.lim(4); P(:, 2)])];
        end
        pad = max(5, 0.05 * max(run.lim([2 4]) - run.lim([1 3])));
        run.lim = run.lim + pad * [-1 1 -1 1];
        run.clim = [pctile(v, 1), pctile(v, 99)];
        x([false; pathBreaks(x, y, res.t(jj))]) = NaN;
    end
    set(h.same, 'XData', x, 'YData', y);
    setappdata(h.same, 'run', run);
end
if nargin < 5
    moveView = true;
end
miscut = '';
if ~res.lapValid(q)
    miscut = ', mis-cut';
end
t = res.t(res.laps(q, [LAP.startIdx, LAP.endIdx]));
gnssHighlight(h, ax, res, [], t(:)', {sprintf('%s lap %d: %.2f s%s', res.runName{r}, res.laps(q, LAP.num), res.laps(q, LAP.time), miscut), ...
    'By speed; green = start of lap'}, true);
if ~moveView, return; end
if ~isempty(run.lim)
    xlim(ax, run.lim(1:2));
    ylim(ax, run.lim(3:4));
end
if ~isempty(run.clim) && diff(run.clim) > 0
    clim(ax, run.clim);
end
end
