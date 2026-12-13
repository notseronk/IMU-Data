function [x, y] = deadReckon(t, v, yaw, jj)
% Position (m) over samples jj from speed (m/s) and yaw rate (deg/s).
heading = cumtrapz(t(jj), yaw(jj));
x = cumtrapz(t(jj), v(jj) .* cosd(heading));
y = cumtrapz(t(jj), v(jj) .* sind(heading));
end
