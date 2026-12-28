function [sats, hAcc, pdop, notes] = gnssQuality(sig, t)
% How good the GNSS fix was, on the IMU clock t: satellites used, the
% receiver's own accuracy estimate hAcc (m) and PDOP (how well the
% satellites are spread out, lower = better). It is not confirmed whether
% hAcc is horizontal or height accuracy: the CSG10 user guide says height,
% but in u-blox receivers hAcc is horizontal. The guide gives no confidence
% level either. The receiver sends each one every 0.6 s: the last value is
% held until the next one, and it is NaN before the first and in gaps of
% more than 2 s. Only shown in plots and on the track map: no other result
% uses them.
sats = held(sig, 'sats', t);
hAcc = held(sig, 'hacc', t);
pdop = held(sig, 'pdop', t);
if median(hAcc, 'omitnan') > 100             % logged in mm rather than m
    hAcc = hAcc / 1000;
end
if ~any(isfinite([sats; hAcc; pdop]))
    notes = {'GNSS quality: no satellites, accuracy or PDOP in this log'};
else
    notes = {sprintf('GNSS quality (medians): %.0f satellites, accuracy %.1f m, PDOP %.1f', ...
        median(sats, 'omitnan'), median(hAcc, 'omitnan'), median(pdop, 'omitnan'))};
end
end

function y = held(sig, field, t)
% Signal sig.(field) at times t: its last value, NaN where there is none
y = NaN(numel(t), 1);
if ~isfield(sig, field) || isempty(sig.(field)), return; end
[tu, iu] = unique(sig.(field).t(:));
d = double(sig.(field).d(iu, 1));
ok = isfinite(d) & isfinite(tu);
tu = tu(ok);
d = d(ok);
if numel(tu) < 2, return; end
y = interp1(tu, d, t(:), 'previous', NaN);
for g = find(diff(tu) > 2)'
    y(t > tu(g) & t < tu(g + 1)) = NaN;
end
end
