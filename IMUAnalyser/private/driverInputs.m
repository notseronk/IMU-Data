function [thr, brk, str, notes] = driverInputs(sig, t)
% Throttle pedal (0-100 %), brake (0-100 %) and steering (-100 to 100 % of
% full lock, + = right) on the IMU clock t, as logged by the ECU. NaN where
% there is no data: before and after the signal, and in gaps of more than
% 0.5 s. Only shown in plots: no other result uses them.
thr = NaN(numel(t), 1);  brk = thr;  str = thr;
if ~isfield(sig, 'drv') || isempty(sig.drv)
    notes = {'Driver inputs: no throttle, brake or steering in this log'};
    return;
end
[tu, iu] = unique(sig.drv.t(:));  d = double(sig.drv.d(iu, :));
ok = all(isfinite(d), 2);  tu = tu(ok);  d = d(ok, :);
if numel(tu) < 2
    notes = {'Driver inputs: no usable throttle, brake or steering in this log'};
    return;
end
y = interp1(tu, d, t(:), 'linear', NaN);
for g = find(diff(tu) > 0.5)'
    y(t > tu(g) & t < tu(g + 1), :) = NaN;
end
thr = y(:, 1);  brk = y(:, 2);  str = y(:, 3);
notes = {sprintf('Driver inputs: %.0f Hz, throttle up to %.0f %%, brake up to %.0f %%, steering %.0f to %.0f %%', ...
    1 / median(diff(tu)), max(thr), max(brk), min(str), max(str))};
end
