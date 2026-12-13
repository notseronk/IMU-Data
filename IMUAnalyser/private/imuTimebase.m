% ---- step 0: timebase and GNSS --------------------------------------------

function [t, acc, gyro, fs, notes] = imuTimebase(sig)
% Use the accelerometer's timestamps (100 Hz) as the clock for everything.
t = sig.acc.t(:);  acc = sig.acc.d;
dropout = all(acc == 0, 2);                  % logger dropouts read as all-zero
t = t(~dropout);  acc = acc(~dropout, :);
[t, iu] = unique(t);  acc = acc(iu, :);
gyro = resampleTo(t, sig.gyr.t, sig.gyr.d);
fs = 1 / median(diff(t));
notes = {sprintf('IMU: %d samples at %.0f Hz, %.0f min of log', numel(t), fs, (t(end) - t(1)) / 60)};
end
