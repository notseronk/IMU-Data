function C = plotCurves(res, runs, laps, start)
% The curves a plot tab draws, at every sample (the plot itself is thinned),
% for its probes. runs and laps as in plotXY; start as in runZero (whole runs
% only). One element per curve: run, lap (0 = whole run), name, jj (samples),
% t (s) and d (m) from the start of the run (or of start) or lap.
[LAP, ~] = columnIndex();
C = struct('run', {}, 'lap', {}, 'name', {}, 'jj', {}, 't', {}, 'd', {});
if any(laps > 0)
    runs = runs(laps > 0);
    laps = laps(laps > 0);
end
for q = 1:numel(runs)
    r = runs(q);
    if laps(q) == -1
        nums = reshape(res.laps(res.laps(:, LAP.run) == r, LAP.num), 1, []);
    else
        nums = laps(q);
    end
    for n = nums
        name = char(res.runName{r});
        if n > 0
            jj = (res.runStart(r):res.runEnd(r))';
            jj = jj(res.lapOf(jj) == n);
            name = sprintf('%s lap %d', name, n);
        else
            jj = (runZero(res, r, start):res.runEnd(r))';       % empty if it has no such start
        end
        if isempty(jj) || any(isnan(jj)), continue; end
        C(end + 1) = struct('run', r, 'lap', n, 'name', name, 'jj', jj, ...
            't', reshape(res.t(jj) - res.t(jj(1)), [], 1), 'd', distanceAlong(res, jj)); %#ok<AGROW>
    end
end
end
