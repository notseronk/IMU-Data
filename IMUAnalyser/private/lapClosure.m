function [lapOf, lapClose, lapDist] = lapClosure(t, v, yaw, laps)
% Draw each lap by dead reckoning (speed + heading) and measure how far the
% end is from the start (lapClose, m) and how long the lap is (lapDist, m). A
% correctly cut lap comes back to where it began; a big gap means the lap was
% cut in the wrong place ("mis-cut"). Both are NaN if data is missing in the lap.
[LAP, ~] = columnIndex();
lapOf = zeros(size(t));
lapClose = zeros(size(laps, 1), 1);
lapDist = zeros(size(laps, 1), 1);
for k = 1:size(laps, 1)
    jj = laps(k, LAP.startIdx):laps(k, LAP.endIdx);
    lapOf(jj) = laps(k, LAP.num);
    [x, y] = deadReckon(t, v, yaw, jj);
    lapClose(k) = hypot(x(end) - x(1), y(end) - y(1));
    d = distanceAlong(struct('t', t, 'v', v), jj);
    lapDist(k) = d(end);
end
end
