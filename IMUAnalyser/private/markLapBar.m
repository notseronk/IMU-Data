function markLapBar(h, res, q)
% Turn the bar of lap q (row of res.laps) white on the plotLapBars plot
[LAP, ~] = columnIndex();
x = tToX(res, res.t(res.laps(q, [LAP.startIdx, LAP.endIdx])));
top = min(res.laps(q, LAP.time), h.cursor.YData(2) / 1.25);       % same cap as the other bars
set(h.now, 'XData', x([1 2 2 1]), 'YData', [0 0 top top]);
end
