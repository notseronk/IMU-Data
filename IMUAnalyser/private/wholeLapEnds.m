function [rng, kept, n] = wholeLapEnds(res, prep, P, lapLine, rng)
% Ends of a crop that keeps just the valid laps inside rng ([start end],
% logger time, s): n = how many there are, kept = how many are left once
% the cropped run is cut into laps again.
% Cut from the gyro, laps start at the hardest turn of the run's first lap,
% so a run that starts elsewhere can be cut in other places and lose laps.
% So up to 5 s of slack is tried at each end, and the least that keeps the
% same laps is used (if none does, the one that keeps the most).
% n = 0, and rng as it was, if there is no valid lap inside.
[LAP, ~] = columnIndex();
t0 = res.t(res.laps(:, LAP.startIdx));  t1 = res.t(res.laps(:, LAP.endIdx));
in = res.lapValid(:) > 0 & t0(:) >= rng(1) - 0.02 & t1(:) <= rng(2) + 0.02;
n = nnz(in);  kept = 0;
if n == 0, return; end
want = t0(in);  want = want(:);  ends = [min(want), max(t1(in))];  full = rng;
seg = emptySeg();  seg.manual = true;  seg.lapLine = lapLine;  seg.runName = {''};  seg.group = {''};
for slack = [0.1 0.5 1 2 3 4 5]
    try1 = [max(full(1), ends(1) - slack), min(full(2), ends(2) + slack)];
    seg.runs = try1;
    cut = imuSegment(prep, seg, P);
    got = cut.t(cut.laps(cut.lapValid(:) > 0, LAP.startIdx));
    if numel(got) > kept || kept == 0, kept = numel(got);  rng = try1; end
    if numel(got) == n && max(abs(got(:) - want)) < 0.05, kept = n;  rng = try1;  return; end
end
end
