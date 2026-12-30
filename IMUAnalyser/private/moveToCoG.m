function [acc, notes] = moveToCoG(t, acc, gyro, gyroBias, up, latAxis, nSmooth, P)
% The accelerometer measures acceleration where the IMU is, not at the
% centre of gravity. On a rigid body the two differ by
%     a_IMU = a_CoG + alpha x r + omega x (omega x r)
% r     = IMU position relative to the CoG (imuFwd, imuLeft, imuUp, typed in the Vehicle window)
% omega = angular rate (gyro), alpha = its rate of change.
% The first term is tangential (rotation speeding up or slowing down, e.g.
% turning in); the second is centripetal (always points towards the CoG
% while rotating). Both are subtracted here. The gyro needs no correction:
% angular rate is the same everywhere on a rigid body. Gravity is also the
% same everywhere, so it is not affected.
r = [P.imuFwd, P.imuLeft, P.imuUp];     % m, vehicle axes (x forward, y left, z up)
r(isnan(r)) = 0;
if all(r == 0)
    notes = {'  IMU taken to be at the centre of gravity (IMU position in Vehicle all 0)'};
    return;
end
fwdAxis = cross(latAxis, up);
fwdAxis = fwdAxis / norm(fwdAxis);
Rsv = [fwdAxis; latAxis; up];           % sensor axes -> vehicle axes
omega = deg2rad(movmean(gyro - gyroBias, nSmooth) * Rsv');   % rad/s, smoothed before differentiating
alpha = zeros(size(omega));
% rad/s^2
for k = 1:3
    alpha(:, k) = gradient(omega(:, k), t);
end
rr = repmat(r, size(omega, 1), 1);
lever = cross(alpha, rr, 2) + cross(omega, cross(omega, rr, 2), 2);   % m/s^2, vehicle axes
acc = acc - lever * Rsv;                % back to sensor axes and subtract
leverG = movmean(lever, nSmooth) / 9.81;
notes = {sprintf(['  IMU position from CoG [ahead left above]: [%.2f %.2f %.2f] m. Correction applied: ', ...
    'lateral up to %.3f g (RMS %.3f g), longitudinal up to %.3f g (RMS %.3f g)'], r, ...
    max(abs(leverG(:, 2))), sqrt(mean(leverG(:, 2) .^ 2, 'omitnan')), max(abs(leverG(:, 1))), sqrt(mean(leverG(:, 1) .^ 2, 'omitnan')))};
end
