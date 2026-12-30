function d = distanceAlong(res, ii)
% Distance driven (m) over samples ii (consecutive), from 0 at the first:
% the analysis speed (res.v at res.t) integrated. Where speed is missing or
% the logger was off the distance is unknown, so it is NaN from there on.
v = res.v(ii);
v = v(:);
dt = diff(res.t(ii));
dt = dt(:);
dt(dt > maxGap()) = NaN;
d = [0; cumsum(dt .* (v(1:end - 1) + v(2:end)) / 2)];
end
