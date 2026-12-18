function [rng, kept] = safeLapEnds(prep, P, line, want, ends, lim, on)
% Crop ends that keep the laps starting at times want (all valid) when the
% cropped run is cut into laps again. ends = [start end] (logger time, s).
% The cuts stay where they were (seg.lapStarts, or the run's lap line: line,
% [lat1 lon1 lat2 lon2], NaN = none), but
% a cut exactly at an end is missed, so the ends marked in on get a little
% slack (within lim). kept = how many of the laps that leaves.
[LAP, ~] = columnIndex();
kept = -1;
rng = ends;
seg = emptySeg();
seg.manual = true;
seg.runLine = line;
seg.runName = {''};
seg.group = {''};
seg.lapStarts = min(want);
for slack = [0.1 0.25 0.5 1]
    seg.runs = [max(lim(1), ends(1) - slack * on(1)), min(lim(2), ends(2) + slack * on(2))];
    cut = imuSegment(prep, seg, P);
    got = cut.t(cut.laps(cut.lapValid(:) > 0, LAP.startIdx));
    n = 0;
    if ~isempty(got)
        n = nnz(min(abs(want(:) - got(:)'), [], 2) <= 0.1);
    end
    if n > kept
        kept = n;
        rng = seg.runs;
    end
    if kept == numel(want) || ~any(on), return; end
end
end
