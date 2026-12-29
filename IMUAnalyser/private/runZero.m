function s = runZero(res, r, start)
% Sample where time and distance count from (0) when a plot tab shows run r
% whole. NaN if the run has no such moment.
%   start = 'run'     the start of the run
%   start = a number  that speed (km/h) being reached from below. A run can do
%                     this more than once: the time that leads to the highest
%                     speed before dropping back below is used.
% Where the speed is missing it is not counted as reached.
% Speed = the one used in the analysis.
s = res.runStart(r);
if strcmp(start, 'run'), return; end
v = res.v(s:res.runEnd(r));
fast = v(:) >= start / 3.6;
up = find(diff(fast) == 1) + 1;         % first sample at or above the speed
up = up(isfinite(v(up - 1)));
down = [find(diff(fast) == -1); numel(v)];
top = zeros(size(up));
for q = 1:numel(up)
    top(q) = max(v(up(q):down(find(down >= up(q), 1))));
end
[~, q] = max(top);
if isempty(q)
    s = NaN;
else
    s = s + up(q) - 1;
end
end
