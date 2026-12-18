function setTimeTicks(ax, res)
% Time-of-day tick labels on a timeline, spaced to suit the zoom
if ~res.clockOK, return; end
xl = ax.XLim;
span = diff(xl) * 3600;                               % seconds shown
steps = [1 2 5 10 15 30 60 120 300 600 900 1800 3600 7200];
step = steps(find(span ./ steps <= 10, 1));
if isempty(step)
    step = steps(end);
end
xt = (ceil(xl(1) * 3600 / step) : floor(xl(2) * 3600 / step)) * step / 3600;
fmt = 'HH:MM';
if step < 60
    fmt = 'HH:MM:SS';
end
set(ax, 'XTick', xt, 'XTickLabel', cellstr(datestr(xt / 24, fmt)));
end
