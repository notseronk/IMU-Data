% ---- step 4: runs and laps --------------------------------------------------

function [runStart, runEnd] = loggedStretches(t, vGnss)
% Starting runs for a log nobody has split yet: one per stretch the logger
% was recording (a gap of more than 5 s in the clock = logger off), with
% the parked time at either end trimmed off. Stretches where the car never
% moves (GNSS speed never above 1 m/s) are left out. Nothing is split at
% stops: that is done by hand with the Split tool.
% Returns the first and last sample index of each run.
br = find(diff(t) > 5);
s0 = [1; br + 1];
s1 = [br; numel(t)];
runStart = zeros(0, 1);
runEnd = zeros(0, 1);
for k = 1:numel(s0)
    mv = s0(k) - 1 + find(vGnss(s0(k):s1(k)) > 1);
    if numel(mv) < 2 || t(mv(end)) - t(mv(1)) < 1, continue; end
    runStart(end + 1, 1) = mv(1); %#ok<AGROW>
    runEnd(end + 1, 1) = mv(end); %#ok<AGROW>
end
if isempty(runStart)
    error('The car never moves in this log (GNSS speed < 1 m/s throughout).');
end
end
