% ---- small plotting helpers -------------------------------------------------

function resetAx(ax)
% Clear the axes and turn on probing: click a point for a data tip; the
% default toolbar has data cursor, zoom, pan and reset view. (A custom
% toolbar used to be built here on every redraw; that cost ~1 s each time.)
legend(ax, 'off');
colorbar(ax, 'off');
cla(ax, 'reset');
hold(ax, 'on');
try
    enableDefaultInteractivity(ax);
catch
end
end
