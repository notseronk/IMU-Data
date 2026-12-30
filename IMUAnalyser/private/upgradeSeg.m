function seg = upgradeSeg(seg)
% Makes sure seg.runLine (each run's lap line, one row [lat1 lon1 lat2 lon2]
% per run, NaN = none) has a row per run. A seg from an older splits file or
% session may also have seg.lapLine, one 2 x 2 [lat lon; lat lon] line for
% the whole log: that is left for imuSegment, which keeps it only on the runs
% that cross it (and runSegment then drops lapLine).
% Anything else added since (e.g. lapStarts) starts empty.
new = emptySeg();
for f = reshape(setdiff(fieldnames(new), fieldnames(seg)), 1, [])
    seg.(f{1}) = new.(f{1});
end
n = 0;
if isfield(seg, 'runs')
    n = size(seg.runs, 1);
end
if ~isfield(seg, 'runLine') || size(seg.runLine, 1) ~= n
    seg.runLine = NaN(n, 4);
end
end
