function d = distanceAlong(res, ii)
% Distance driven (m) over samples ii (consecutive), from 0 at the first:
% the analysis speed integrated. Time the logger was off adds nothing.
v = res.v(ii);
v = v(:);
v(~isfinite(v)) = 0;
dt = diff(res.t(ii));
dt = dt(:);
dt(dt > 1) = 0;
d = [0; cumsum(dt .* (v(1:end - 1) + v(2:end)) / 2)];
end
