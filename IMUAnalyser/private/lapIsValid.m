function valid = lapIsValid(laps, lapClose, lapDist, P)
% Is each lap a proper, correctly cut lap?
%   - gyro laps: the dead-reckoned line must close on itself within the
%     larger of P.lapCloseMax and P.lapClosePct % of the lap length (the
%     tolerance grows with lap length because dead-reckoning error does)
%   - lap line laps: the cut is always in the right place, so instead the
%     lap must be within P.lapLenPct % of the run's median lap length. That
%     catches a missed crossing (a double lap), a trip through the pits, or
%     an off. Runs with fewer than 3 such laps use the median of all of them.
[LAP, ~] = columnIndex();
valid = lapClose < max(P.lapCloseMax, P.lapClosePct / 100 * lapDist);
byLine = laps(:, LAP.src) == 2;
if ~any(byLine), return; end
allMedian = median(lapDist(byLine));
for r = unique(laps(byLine, LAP.run))'
    k = byLine & laps(:, LAP.run) == r;
    ref = allMedian;
    if nnz(k) >= 3
        ref = median(lapDist(k));
    end
    valid(k) = abs(lapDist(k) / ref - 1) <= P.lapLenPct / 100;
end
end
