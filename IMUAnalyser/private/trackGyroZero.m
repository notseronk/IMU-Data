function [gyro, notes] = trackGyroZero(t, gyro, up, gyroBias, still, fs, P)
% The gyro's zero (bias) drifts slowly with temperature, so one average over
% a long log is wrong at the start and end. Here the zero about the vertical
% axis is re-measured every minute from the parked periods within +/- the
% tracking window (P.gyroBiasWinMin) and the difference from the overall
% average is removed. Heading errors build up from this: 0.02 deg/s is
% about 0.8 deg over a 40 s lap, which makes a 485 m lap miss closing by
% about 7 m. Logs shorter than the window, or whose zero varies by less
% than 0.02 deg/s, are left unchanged.
notes = {};
if ~(P.gyroBiasWinMin > 0), return; end
halfWin = P.gyroBiasWinMin * 60;
n = numel(t);
z = gyro * up';                                 % raw rate about the vertical axis, deg/s
z(~still) = 0;                                  % (NaN where the gyro is missing)
cs = [0; cumsum(z .* still)];                   % running sums over parked samples only
cn = [0; cumsum(double(still))];
tg = (t(1):60:t(end))';
if tg(end) < t(end)
    tg(end + 1) = t(end);
end
idx = @(x) min(max(round(interp1(t, (1:n)', x, 'nearest', 'extrap')), 1), n);
i0 = idx(tg - halfWin);
i1 = idx(tg + halfWin);
cnt = cn(i1 + 1) - cn(i0);
local = (cs(i1 + 1) - cs(i0)) ./ max(cnt, 1);
local(cnt < 30 * fs) = NaN;                     % need >= 30 s parked in the window
if all(isnan(local)), return; end
local = fillmissing(local, 'nearest');
overall = gyroBias * up';
largest = max(abs(local - overall));
% Small drifts do nothing useful (0.02 deg/s is about 0.8 deg over a 40 s lap,
% under 1% of the lap length) and would only nudge where laps are cut.
minUseful = 0.02;                               % deg/s
if largest < minUseful
    notes = {sprintf('Gyro zero is steady (varies by at most %.3f deg/s): no drift correction needed', largest)};
    return;
end
delta = interp1(tg, local - overall, t, 'linear', 'extrap');
gyro = gyro - delta .* up;                      % shifts the rate about "up" only
notes = {sprintf(['Gyro zero drifts, so it was tracked in +/-%g min windows of parked time: %.3f to %.3f deg/s ', ...
    '(overall average %.3f), largest correction %.3f deg/s'], P.gyroBiasWinMin, min(local), max(local), overall, largest)};
end
