function [pos, notes] = gnssPosition(sig, t)
% GNSS position on the IMU clock as x (east) and y (north) in metres from
% the log's median position (pos.origin = [lat lon]). NaN where there is no
% fix: the CSG10 logs 0, 0 before its first fix, and gaps of more than
% maxGap are left empty rather than joined with a straight line. Used for the
% Overview map, the lap line and the Track map tab (whole runs and single
% laps; dead reckoning from wheel speed + gyro is only the fallback for a log
% without GNSS position). Between fixes the position is linear; it is not
% smoothed, so it wanders 1-3 m from lap to lap.
pos = struct('x', NaN(size(t)), 'y', NaN(size(t)), 'origin', []);
if ~isfield(sig, 'pos') || isempty(sig.pos)
    notes = {'No GNSS position in this log: the map and lap line are not available'};
    return;
end
tp = sig.pos.t(:);
lat = double(sig.pos.d(:, 1));
lon = double(sig.pos.d(:, 2));
if median(abs(lat(lat ~= 0))) > 90           % logged as 1e-7 deg rather than deg
    lat = lat * 1e-7;
    lon = lon * 1e-7;
end
fix = isfinite(lat) & isfinite(lon) & lat ~= 0 & lon ~= 0 & abs(lat) <= 90 & abs(lon) <= 180;
if nnz(fix) < 10
    notes = {'GNSS position: no fix in this log, so the map and lap line are not available'};
    return;
end
[tp, iu] = unique(tp(fix));
lat = lat(fix);
lon = lon(fix);
lat = lat(iu);
lon = lon(iu);
pos.origin = [median(lat), median(lon)];
xy = latLonToXY([lat lon], pos.origin);
pos.x = interp1(tp, xy(:, 1), t, 'linear', NaN);
pos.y = interp1(tp, xy(:, 2), t, 'linear', NaN);
for g = find(diff(tp) > maxGap())'
    gap = t > tp(g) & t < tp(g + 1);
    pos.x(gap) = NaN;
    pos.y(gap) = NaN;
end
notes = {sprintf('GNSS position: %d fixes (%.0f%% of the log), area %.0f x %.0f m', numel(tp), ...
    100 * mean(isfinite(pos.x)), max(xy(:, 1)) - min(xy(:, 1)), max(xy(:, 2)) - min(xy(:, 2)))};
end
