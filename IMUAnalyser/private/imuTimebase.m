% ---- step 0: timebase and GNSS --------------------------------------------

function [t, acc, gyro, fs, notes] = imuTimebase(sig)
% Use the accelerometer's timestamps (100 Hz) as the clock for everything.
t = sig.acc.t(:);
acc = sig.acc.d;
dropout = all(acc == 0, 2);                  % logger dropouts read as all-zero
t = t(~dropout);
acc = acc(~dropout, :);
[t, iu] = unique(t);
acc = acc(iu, :);
got = ~all(sig.gyr.d == 0, 2);               % the gyro's dropouts are all-zero too
gyro = resampleTo(t, sig.gyr.t(got), sig.gyr.d(got, :));
fs = 1 / median(diff(t));
notes = {sprintf('IMU: %d samples at %.0f Hz, %.0f min of log', numel(t), fs, (t(end) - t(1)) / 60), ...
    sprintf('Missing readings left out: %d accelerometer, %d gyro; %.1f s of the log has no gyro data', ...
    nnz(dropout), nnz(~got), nnz(isnan(gyro(:, 1))) / fs)};
end
