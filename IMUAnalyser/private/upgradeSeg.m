function seg = upgradeSeg(seg)
% A seg from an older splits file or session had one lap line for the whole
% log (seg.lapLine, 2 x 2 [lat lon; lat lon]). Now each run has its own
% (seg.runLine, one row [lat1 lon1 lat2 lon2] per run, NaN = none): the old
% line becomes every run's line. Also makes sure runLine has a row per run.
n = 0;
if isfield(seg, 'runs')
    n = size(seg.runs, 1);
end
if ~isfield(seg, 'runLine') || size(seg.runLine, 1) ~= n
    seg.runLine = NaN(n, 4);
end
if isfield(seg, 'lapLine')
    if numel(seg.lapLine) == 4
        seg.runLine = repmat(reshape(seg.lapLine', 1, 4), n, 1);
    end
    seg = rmfield(seg, 'lapLine');
end
end
