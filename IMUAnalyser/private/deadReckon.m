function [x, y] = deadReckon(t, v, yaw, jj)
% Position (m) over samples jj from speed (m/s) and yaw rate (deg/s). NaN
% from the first gap in the data on: where the car went is not known.
heading = cumtrapz(t(jj), yaw(jj));
x = cumtrapz(t(jj), v(jj) .* cosd(heading));
y = cumtrapz(t(jj), v(jj) .* sind(heading));
g = find(diff(t(jj)) > maxGap(), 1);
if ~isempty(g)
    x(g + 1:end) = NaN;
    y(g + 1:end) = NaN;
end
end
