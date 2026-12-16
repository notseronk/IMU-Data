function rng = drivingEnds(res, rng)
% [start end] (logger time, s) of the driving within rng: from when the car
% first moves off to when it finally stops, with 0.5 s to spare at each end.
% Moving = over 1 m/s for at least 2 s, so a blip while parked doesn't
% count. Returns rng as it was if the car never moves in it.
ii = find(res.t >= rng(1) & res.t <= rng(2));
mv = [false; reshape(res.vG(ii), [], 1) > 1; false];
from = ii(diff(mv) == 1);  to = ii(find(diff(mv) == -1) - 1);
long = res.t(to) - res.t(from) >= 2;
if ~any(long), return; end
from = from(long);  to = to(long);
rng = [max(rng(1), res.t(from(1)) - 0.5), min(rng(2), res.t(to(end)) + 0.5)];
end
