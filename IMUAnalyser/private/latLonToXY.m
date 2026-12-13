function xy = latLonToXY(ll, origin)
% [lat lon] (deg, one row per point) -> [east north] (m) from origin [lat lon].
% A flat-earth approximation: under 1 mm error over a few km.
R = 6371000;
xy = [deg2rad(ll(:, 2) - origin(2)) * R * cosd(origin(1)), deg2rad(ll(:, 1) - origin(1)) * R];
end
