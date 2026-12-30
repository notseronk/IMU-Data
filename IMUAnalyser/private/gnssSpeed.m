function [vGnss, notes, rawV, did] = gnssSpeed(sig, t, P)
% GNSS ground speed in m/s on the IMU clock, with glitches removed. NaN where
% there is no reading: a removed glitch is not replaced, and the 0 the
% receiver sends before its first fix is not a speed.
% rawV: the same as logged, nothing removed or smoothed (for plots only).
% did: how many readings were removed (glitches, noFix).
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
tv = sig.spd.t(:);
rawV = resampleTo(t, tv, v);
noFix = false(size(v));
if isfield(sig, 'pos') && ~isempty(sig.pos) && any(sig.pos.d(:, 1) ~= 0)
    [tp, iu] = unique(sig.pos.t(:));
    noFix = interp1(tp, double(all(sig.pos.d(iu, 1:2) == 0, 2)), tv, 'nearest', 0) > 0;
end
v = v(~noFix);
tv = tv(~noFix);
glitch = abs(v - movmedian(v, 41)) > 4;      % > 4 m/s away from a 4 s median
v = movmedian(v(~glitch), 5);
vGnss = resampleTo(t, tv(~glitch), v);
did = struct('glitches', nnz(glitch), 'noFix', nnz(noFix));
notes{end + 1} = sprintf('GNSS speed: %d glitches and %d readings without a fix removed, max %.1f km/h', nnz(glitch), nnz(noFix), max(vGnss) * 3.6);
end
