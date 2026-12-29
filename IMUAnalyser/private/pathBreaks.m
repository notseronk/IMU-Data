function cut = pathBreaks(x, y, t)
% true between points k and k + 1 of a GNSS path that should not be joined
% by a line: data is missing (> maxGap), or the position jumped (faster than
% 40 m/s = 144 km/h, which is the GNSS correcting itself, not the car)
x = x(:);
y = y(:);
t = t(:);
cut = diff(t) > maxGap() | hypot(diff(x), diff(y)) > 40 * diff(t);
end
