function markTimelineLap(h, res, q)
% Mark lap q (row of res.laps; 0 = none) on the Overview timeline: on the lap
% bars (plotLapBars) its bar turns white; on the speed view (plotRunTimeline)
% a white band covers its time. Only moves h.now: nothing is redrawn.
if isempty(h) || ~isfield(h, 'now') || ~isvalid(h.now), return; end
if q == 0
    set(h.now, 'XData', NaN(4, 1), 'YData', NaN(4, 1));
    return;
end
[LAP, ~] = columnIndex();
x = tToX(res, res.t(res.laps(q, [LAP.startIdx, LAP.endIdx])));
yTop = h.cursor.YData(2);
top = yTop;
% same cap as the other bars
if h.isBars
    top = min(res.laps(q, LAP.time), yTop / 1.25);
end
set(h.now, 'XData', x([1 2 2 1]), 'YData', [0 0 top top]);
end
