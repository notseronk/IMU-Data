function [runStart, runEnd, used] = runsFromTimes(t, runs)
% Runs set by hand, as [start end] times (s, logger clock), to the first
% and last sample index of each. Runs are taken in time order, an overlap
% is trimmed off the later run, and runs shorter than 1 s or outside the log
% are dropped. used = the rows of "runs" that were kept, in output order.
runStart = zeros(0, 1);
runEnd = zeros(0, 1);
used = zeros(0, 1);
[~, order] = sort(runs(:, 1));
for k = order(:)'
    i0 = find(t >= runs(k, 1), 1);
    i1 = find(t <= runs(k, 2), 1, 'last');
    if ~isempty(i0) && ~isempty(runEnd)
        i0 = max(i0, runEnd(end) + 1);
    end
    if isempty(i0) || isempty(i1) || i1 <= i0 || t(i1) - t(i0) < 1, continue; end
    runStart(end + 1, 1) = i0; %#ok<AGROW>
    runEnd(end + 1, 1) = i1; %#ok<AGROW>
    used(end + 1, 1) = k; %#ok<AGROW>
end
end
