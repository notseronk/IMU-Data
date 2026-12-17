function T = lapsTable(res, hand)
% One row per lap, with the hand-timed lap (if typed in) and the difference
[LAP, ~] = columnIndex();
Lp = res.laps;
Run = string(res.runName(Lp(:, LAP.run)));  Run = Run(:);
Lap = Lp(:, LAP.num);  Logged_s = round(Lp(:, LAP.time), 2);  Closes_m = round(res.lapClose, 1);
Length_m = round(res.lapDist);
CutBy = repmat("gyro", size(Lp, 1), 1);  CutBy(Lp(:, LAP.src) == 2) = "lap line";
CutBy(Lp(:, LAP.src) == 3) = "skidpad left";  CutBy(Lp(:, LAP.src) == 4) = "skidpad right";
Valid = res.lapValid;  Hand_s = hand(:);  Diff_s = round(Logged_s - Hand_s, 2);
T = table(Run, Lap, Logged_s, Length_m, Closes_m, CutBy, Valid, Hand_s, Diff_s);
end
