function [V, F] = directionArrows(x, y, t, n, sz)
% About n triangles pointing the way the car went along x, y (m) at times t
% (s), evenly spaced by distance, as Vertices and Faces for a patch. sz =
% their length (m). Each sits just right of the line, so driving up and
% back along the same road shows as two separate rows.
V = NaN(3, 2);
F = [1 2 3];
x = x(:);
y = y(:);
t = t(:);
if numel(x) < 8, return; end
% jumps between runs aren't driving
d = hypot(diff(x), diff(y));
d(diff(t) > 1) = 0;
s = [0; cumsum(d)];
if s(end) < 3 * sz, return; end
at = ((1:n) - 0.5) / n * s(end);
P = zeros(0, 2);
for q = 1:n
    k = find(s >= at(q), 1);
    a = max(k - 2, 1);
    b = min(k + 2, numel(x));
    u = [x(b) - x(a), y(b) - y(a)];
    if norm(u) < 0.2 || t(b) - t(a) > 2, continue; end
    u = u / norm(u);
    right = [u(2), -u(1)];
    c = [x(k), y(k)] + 0.8 * sz * right;
    P = [P; c + 0.5 * sz * u; c - 0.5 * sz * u + 0.35 * sz * right; c - 0.5 * sz * u - 0.35 * sz * right]; %#ok<AGROW>
end
if ~isempty(P)
    V = P;
    F = reshape(1:size(P, 1), 3, [])';
end
end
