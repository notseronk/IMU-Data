function C = skidpadLaps(t, yaw, v, P)
% Laps of a skidpad run: every full circle the car drives, as rows of [start
% sample, end sample, direction (1 = left, -1 = right)]. Empty if the run
% isn't a skidpad, which takes steady circling in BOTH directions: at least
% P.skidTurns circles without the yaw rate dropping below P.skidYaw. (On a
% track it drops on every straight. Circles one way only are cut well enough
% by gyroLapEdges, which can't cope with the change of direction.)
% The driving between the circles is in no lap. A stretch of circling is a
% little more than whole circles (driving in and out), so the spare is left
% half at each end.
t = t(:);
yaw = yaw(:);
v = v(:);
C = zeros(0, 3);
yawS = movmean(yaw, max(1, round(1 / median(diff(t)))));       % over 1 s
turning = sign(yawS) .* (abs(yawS) > P.skidYaw & v > P.vMin);
turning(isnan(turning)) = 0;                                   % gyro missing
from = [1; find(diff(turning) ~= 0) + 1];
to = [from(2:end) - 1; numel(t)];
S = zeros(0, 3);                                               % stretches of circling
for k = find(turning(from) ~= 0)'
    a = from(k);
    b = to(k);
    d = turning(a);
    % out to where it starts and stops turning that way, at most 1 s
    while a > 1 && d * yawS(a - 1) > 0 && v(a - 1) > P.vMin && t(from(k)) - t(a - 1) < 1
        a = a - 1;
    end
    while b < numel(t) && d * yawS(b + 1) > 0 && v(b + 1) > P.vMin && t(b + 1) - t(to(k)) < 1
        b = b + 1;
    end
    if b - a < 2 || any(diff(t(a:b)) > maxGap()), continue; end       % logger off in between
    if d * trapz(t(a:b), yaw(a:b)) >= 360 * P.skidTurns
        S(end + 1, :) = [a, b, d]; %#ok<AGROW>
    end
end
if ~any(S(:, 3) > 0) || ~any(S(:, 3) < 0), return; end
for k = 1:size(S, 1)
    j = S(k, 1):S(k, 2);
    turned = cummax(S(k, 3) * cumtrapz(t(j), yaw(j)));         % degrees, counting forward only
    n = floor(turned(end) / 360 + 0.1);                        % 2.9 circles is three, cut a little short
    spare = max((turned(end) - 360 * n) / 2, 0);
    cut = arrayfun(@(q) find(turned >= min(spare + 360 * q, turned(end)), 1), 0:n)';
    C = [C; j(cut(1:end - 1))', j(cut(2:end))', repmat(S(k, 3), n, 1)]; %#ok<AGROW>
end
end
