function [xItems, xKeys, yItems, yKeys] = plotTabItems(res)
% Choices for a plot tab's x axis and y channels (names and keys of
% channelValues): y = the track-map channels, x = time/distance or any of them.
% res = [] lists every channel (no log open yet).
if isempty(res), res = struct('vInv', 1, 'roll', 1, 'throttle', 1, 'brake', 1, 'steering', 1, 'vertG', 1); end
[yItems, yKeys] = trackColourItems(res);
keep = ~strcmp(yKeys, 'tRun');                   % time belongs on the x axis
yItems = yItems(keep);  yKeys = yKeys(keep);
xItems = [{'Time into run', 'Distance into run', 'Time into lap (laps overlaid)', 'Distance into lap (laps overlaid)'}, yItems];
xKeys = [{'tRunS', 'dRun', 'tLap', 'dLap'}, yKeys];
end
