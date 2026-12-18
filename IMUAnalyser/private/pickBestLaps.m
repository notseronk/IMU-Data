function bestLap = pickBestLaps(laps, lapValid, nRuns)
% Fastest valid lap of each run (fastest lap of any kind if none are valid).
% 0 = the run has no laps.
[LAP, ~] = columnIndex();
bestLap = zeros(nRuns, 1);
for r = 1:nRuns
    rows = find(laps(:, LAP.run) == r);
    if isempty(rows), continue; end
    lapTimes = laps(rows, LAP.time);
    lapTimes(~lapValid(rows)) = Inf;
    if all(isinf(lapTimes))
        lapTimes = laps(rows, LAP.time);
    end
    [~, b] = min(lapTimes);
    bestLap(r) = laps(rows(b), LAP.num);
end
end
