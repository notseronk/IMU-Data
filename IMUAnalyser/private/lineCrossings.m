function [k, tc] = lineCrossings(t, x, y, L, minGap)
% Where the path (x, y) crosses the start/finish line L = [x1 y1; x2 y2]
% (m). Each step of the path between two samples is tested against the
% line segment: solving p + s*d = A + u*e, a crossing has 0 <= s < 1 (on
% this step) and 0 <= u <= 1 (between the line's ends). Only crossings in
% the run's main direction count, so driving back over the line doesn't
% start a lap, and one less than minGap seconds after the last is ignored
% (GNSS jitter while sitting on the line). Returns the nearest sample (k,
% index within the run) and the exact crossing time (tc, interpolated
% between samples, so lap times aren't rounded to the 10 Hz GNSS rate).
d = [diff(x), diff(y)];                       % path steps
w = L(1, :) - [x(1:end - 1), y(1:end - 1)];   % step start -> line start
e = L(2, :) - L(1, :);                        % along the line
den = d(:, 1) * e(2) - d(:, 2) * e(1);        % 2D cross products
s = (w(:, 1) * e(2) - w(:, 2) * e(1)) ./ den;
u = (w(:, 1) .* d(:, 2) - w(:, 2) .* d(:, 1)) ./ den;
hit = find(den ~= 0 & s >= 0 & s < 1 & u >= 0 & u <= 1);
k = zeros(0, 1);
tc = zeros(0, 1);
if isempty(hit), return; end
dirn = sign(den(hit));
mainDir = sign(sum(dirn));
if mainDir == 0
    mainDir = dirn(1);
end
hit = hit(dirn == mainDir);
tHit = t(hit) + s(hit) .* (t(hit + 1) - t(hit));
last = -Inf;
for q = 1:numel(hit)
    if tHit(q) - last < minGap, continue; end
    last = tHit(q);
    k(end + 1, 1) = hit(q) + (s(hit(q)) >= 0.5); %#ok<AGROW>
    tc(end + 1, 1) = tHit(q); %#ok<AGROW>
end
end
