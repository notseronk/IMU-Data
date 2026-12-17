function [c, lbl, unit] = channelValues(res, key, jj, r)
% One channel of run r at samples jj, with its axis label and unit. Used by
% the track map colours and the plot tabs: add a channel here and in
% trackColourItems and both can show it. The last keys are only used
% as x axes (see plotTabItems).
switch key
    case 'lat',    c = res.latG(jj);                         lbl = 'Lateral g (+ = left turn)';                unit = 'g';
    case 'latAbs', c = abs(res.latG(jj));                    lbl = 'Lateral g (absolute)';                     unit = 'g';
    case 'lon',    c = res.lonG(jj);                         lbl = 'Long g (+ = accelerating)';                unit = 'g';
    case 'vert',   c = res.vertG(jj);                        lbl = 'Vertical g (1 = parked)';                  unit = 'g';
    case 'comb',   c = hypot(res.latG(jj), res.lonG(jj));    lbl = 'Combined g';                               unit = 'g';
    case 'speed',  c = res.v(jj) * 3.6;                      lbl = 'Speed used in the analysis (km/h)';        unit = 'km/h';
    case 'gnss',   c = res.vG(jj) * 3.6;                     lbl = 'GNSS speed (km/h)';                        unit = 'km/h';
    case 'inv',    c = res.vInv(jj) * 3.6;                   lbl = 'Inverter (rear wheel) speed (km/h)';       unit = 'km/h';
    case 'slip',   c = (res.vInv(jj) - res.vG(jj)) * 3.6;    lbl = 'Wheel speed - GNSS speed (km/h, + = wheelspin)'; unit = 'km/h';
    case 'radius', c = res.R(jj);                            lbl = 'Corner radius (m; gaps = straight)';       unit = 'm';
    case 'yaw',    c = res.yaw(jj);                          lbl = 'Yaw rate (deg/s, + = left)';               unit = 'deg/s';
    case 'roll',   c = res.roll(jj);                         lbl = 'Roll (deg, + = rolled right)';             unit = 'deg';
    case 'pitch',  c = res.pitch(jj);                        lbl = 'Pitch (deg)';                              unit = 'deg';
    case 'thr',    c = res.throttle(jj);                     lbl = 'Throttle (%)';                             unit = 'pct';
    case 'brk',    c = res.brake(jj);                        lbl = 'Brake (%)';                                unit = 'pct';
    case 'str',    c = res.steering(jj);                     lbl = 'Steering (% of full lock, + = right)';     unit = 'pct';
    case 'lapNo',  c = res.lapOf(jj);  c(c == 0) = NaN;      lbl = 'Lap number (gaps = not on a lap)';         unit = 'lap';
    case 'tRun',   c = (res.t(jj) - res.t(res.runStart(r))) / 60;  lbl = 'Time into run (min)';                unit = 'min';
    case 'tRunS',  c = res.t(jj) - res.t(res.runStart(r));   lbl = 'Time since run start (s)';                 unit = 's';
    case 'dRun',   c = runDistance(res, r, jj);              lbl = 'Distance since run start (m)';             unit = 'm';
    case 'tLap',   c = sinceLapStart(res, r, jj, res.t(res.runStart(r):res.runEnd(r)));  lbl = 'Time into lap (s)';  unit = 's';
    case 'dLap',   c = sinceLapStart(res, r, jj, runDistance(res, r, []));  lbl = 'Distance into lap (m)';     unit = 'm';
    otherwise,     error('Unknown channel "%s"', key);
end
c = double(c(:));
end

function d = runDistance(res, r, jj)
% Distance driven since the start of run r (analysis speed integrated; time
% the logger was off adds nothing), at samples jj ([] = every sample)
ii = res.runStart(r):res.runEnd(r);
v = res.v(ii);  v = v(:);  v(~isfinite(v)) = 0;
dt = diff(res.t(ii));  dt = dt(:);  dt(dt > 1) = 0;
d = [0; cumsum(dt .* (v(1:end - 1) + v(2:end)) / 2)];
if ~isempty(jj), d = d(jj - ii(1) + 1); end
end

function y = sinceLapStart(res, r, jj, q)
% Quantity q (one value per sample of run r) counted from the start of the
% lap each sample is in; NaN when not on a lap
[LAP, ~] = columnIndex();
ii = res.runStart(r):res.runEnd(r);
q = q(:);  y = NaN(numel(ii), 1);  lapOf = res.lapOf(ii);
L = res.laps(res.laps(:, LAP.run) == r, :);
for k = 1:size(L, 1)
    on = lapOf == L(k, LAP.num);
    y(on) = q(on) - q(L(k, LAP.startIdx) - ii(1) + 1);
end
y = y(jj - ii(1) + 1);
end
