function t = answerVehicle(radius, gearbox)
% Fills in the app's Vehicle window whenever it opens, while the tests run:
% this wheel radius (m; NaN = press Cancel), gearbox ratio (default 14) and the
% IMU at the centre of gravity, then Analyse. The app waits for the window, so a
% timer does it: stop and delete t afterwards.
if nargin < 2, gearbox = 14; end
values = struct('wheelRadius', radius, 'gearbox', gearbox, 'imuFwd', 0, 'imuLeft', 0, 'imuUp', 0);
t = timer('ExecutionMode', 'fixedSpacing', 'Period', 0.2, 'TimerFcn', @(~, ~) fill());
start(t);
    function fill()
        d = findall(groot, 'Type', 'figure', 'Name', 'IMU Analyser - Vehicle', 'Visible', 'on');
        if isempty(d), return; end
        name = 'Cancel';
        if ~isnan(radius)
            name = 'Analyse';
            for box = findall(d(1), 'Type', 'uieditfield')'
                box.Value = sprintf('%.15g', values.(box.Tag));
            end
        end
        b = findall(d(1), 'Type', 'uibutton', 'Text', name);
        b.ButtonPushedFcn(b, []);
    end
end
