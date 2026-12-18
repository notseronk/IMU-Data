% ---- step 1: level the IMU --------------------------------------------------

function [acc, up, gyroBias, still, notes] = levelImu(acc, gyro, vGnss)
% While the car is parked the accelerometer measures only gravity, so its
% average direction is "up" in sensor axes. That works for any mounting
% orientation. The gyro average while parked is its bias.
notes = {};
still = vGnss < 0.1 & sqrt(sum(gyro .^ 2, 2)) < 3;
if nnz(still) < 100
    error('Fewer than 1 s of stationary data - cannot level the IMU.');
end
gMeas = mean(acc(still, :), 1);
if norm(gMeas) < 2                          % logged in g (2025) rather than m/s^2
    acc = acc * 9.81;
    gMeas = gMeas * 9.81;
    notes{end + 1} = 'Accelerometer appears to be in g - converted to m/s^2';
end
up = gMeas / norm(gMeas);                    % specific force at rest points UP
gyroBias = mean(gyro(still, :), 1);
notes{end + 1} = sprintf('IMU levelling: %d stationary samples, |g| = %.3f m/s^2', nnz(still), norm(gMeas));
notes{end + 1} = sprintf('  Up vector in sensor axes [x y z]: [%.3f %.3f %.3f]', up);
notes{end + 1} = sprintf('  Gyro bias removed: [%.2f %.2f %.2f] deg/s', gyroBias);
end
