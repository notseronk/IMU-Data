function [vGnss, notes] = gnssSpeed(sig, t, P)
% GNSS ground speed in m/s on the IMU clock, with glitches removed.
notes = {};
raw = double(sig.spd.d(:, 1));
scale = P.gnssSpeedScale;
if isnan(scale)
    % 2026 DBC logs mm/s, 2025 decode logs m/s: values above 200 can only be mm/s
    sorted = sort(raw);
    p99 = sorted(max(1, round(0.99 * numel(sorted))));
    if p99 > 200
        scale = 0.001;
    else
        scale = 1;
    end
    notes{end + 1} = sprintf('GNSS speed units: auto-detected x%g to m/s', scale);
end
v = raw * scale;
glitch = abs(v - movmedian(v, 41)) > 4;      % > 4 m/s away from a 4 s median
if any(glitch) && any(~glitch)
    v(glitch) = interp1(find(~glitch), v(~glitch), find(glitch), 'linear', 'extrap');
end
v = movmedian(v, 5);
vGnss = resampleTo(t, sig.spd.t, v);
notes{end + 1} = sprintf('GNSS speed: %d glitch samples replaced, max %.1f km/h', nnz(glitch), max(vGnss) * 3.6);
end
