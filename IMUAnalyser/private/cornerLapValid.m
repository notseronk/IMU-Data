function valid = cornerLapValid(res)
% true for corner passes on a complete, correctly cut lap
[LAP, CRN] = columnIndex();
C = res.corners;  valid = false(size(C, 1), 1);
for k = 1:size(C, 1)
    j = find(res.laps(:, LAP.run) == C(k, CRN.run) & res.laps(:, LAP.num) == C(k, CRN.lap), 1);
    valid(k) = ~isempty(j) && res.lapValid(j);
end
end
