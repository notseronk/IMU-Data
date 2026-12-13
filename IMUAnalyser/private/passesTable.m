function T = passesTable(res, keep, cValid)
% One row per corner pass (rows of res.corners where keep is true)
[~, CRN] = columnIndex();
C = res.corners(keep, :);  ok = cValid(keep);
n = size(C, 1);
named = C(:, CRN.turn) > 0;
Run = string(res.runName(C(:, CRN.run)));  Run = Run(:);
Lap = C(:, CRN.lap);
Corner = repmat("-", n, 1);  Corner(named) = "T" + string(C(named, CRN.turn));
Dir = repmat("Left", n, 1);  Dir(C(:, CRN.dir) < 0) = "Right";
Time = strings(n, 1);
if n > 0
    if res.clockOK
        Time = hmsStr(res.t(C(:, CRN.apexIdx)) + res.clockOff, 0);
    else
        Time = string(compose('%.0f s', res.t(C(:, CRN.apexIdx))));
    end
end
Radius_m = round(C(:, CRN.radius), 2);  Apex_kmh = round(C(:, CRN.apexKmh), 1);
Apex_g = round(C(:, CRN.apexG), 2);  Peak_g = round(C(:, CRN.peakG), 2);  LapValid = ok(:);
T = table(Run, Lap, Corner, Dir, Time, Radius_m, Apex_kmh, Apex_g, Peak_g, LapValid);
end
