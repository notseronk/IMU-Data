function k = gyroLapEdges(t, yaw, yawS, k0)
% Laps from the gyro alone: integrate yaw rate to get heading, and start a
% new lap every time the car has turned another 360 degrees.
%   - cummax: heading only counts forward, so wiggling in an S-bend can't
%     cross a 360 degree line twice.
%   - phase: the cut is placed where the car is turning hardest (the
%     hairpin), not wherever the run happened to start. k0 (optional) = a
%     sample a lap is known to start at: cut there instead.
% Returns the index (within the run) of the sample where each lap starts.
k = zeros(0, 1);
heading = cumtrapz(t, yaw);
heading = heading * sign(heading(end));       % count the main direction as positive
if heading(end) < 360, return; end            % not even one full lap
progress = max(cummax(heading), 0);
firstLap = find(progress < 360);
[~, j] = max(abs(yawS(firstLap)));            % hardest turning in the first lap
phase = mod(heading(firstLap(j)), 360);
% the cut fell between these samples
if nargin > 3 && ~isempty(k0)
    phase = mod(mean(heading(max(k0 - 1, 1):k0)), 360);
end
turns = floor((progress - phase) / 360);
k = find(diff(turns) > 0) + 1;
end
