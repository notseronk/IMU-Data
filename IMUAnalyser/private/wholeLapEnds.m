function [rng, kept, n] = wholeLapEnds(res, prep, P, line, rng)
% Ends of a crop that keeps just the valid laps inside rng ([start end],
% logger time, s): n = how many there are, kept = how many are left once
% the cropped run is cut into laps again (see safeLapEnds; line = the
% run's lap line).
% n = 0, and rng as it was, if there is no valid lap inside.
[want, t1] = lapsInside(res, rng);
n = numel(want);
kept = 0;
if n > 0
    [rng, kept] = safeLapEnds(prep, P, line, want, [min(want), max(t1)], rng, [true true]);
end
end
