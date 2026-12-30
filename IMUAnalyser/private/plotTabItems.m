function [xItems, xKeys, yItems, yKeys, yGroups] = plotTabItems(res)
% Choices for a plot tab's x axis and y channels (names and keys of
% channelValues): y = the track-map channels, x = time/distance or any of them.
% yGroups: the heading each y channel is listed under ('' = none).
% res = [] lists every channel (no log open yet).
if isempty(res)
    res = struct('vInv', 1, 'roll', 1, 'throttle', 1, 'brake', 1, 'steering', 1, 'vertG', 1, ...
        'gnssSats', 1, 'gnssAcc', 1, 'gnssPdop', 1, 'gnssRaw', 1);
end
[yItems, yKeys, yGroups] = trackColourItems(res);
keep = ~strcmp(yKeys, 'tRun');                   % time belongs on the x axis
yItems = yItems(keep);
yKeys = yKeys(keep);
yGroups = yGroups(keep);
xItems = [{'Time', 'Distance'}, yItems];      % into the run, or into the lap if laps are shown (see plotXY)
xKeys = [{'tRunS', 'dRun'}, yKeys];
end
