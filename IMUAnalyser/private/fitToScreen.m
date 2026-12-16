function pos = fitToScreen(pos)
% Window position [left bottom width height] shrunk and moved, if needed, to
% fit on the main screen, leaving room for the taskbar and the title bar
scr = get(groot, 'ScreenSize');
side = 10;  taskbar = 60;  titleBar = 45;
pos(3) = min(pos(3), scr(3) - 2 * side);
pos(4) = min(pos(4), scr(4) - taskbar - titleBar);
pos(1) = min(max(pos(1), side), scr(3) - side - pos(3));
pos(2) = min(max(pos(2), taskbar), scr(4) - titleBar - pos(4));
end
