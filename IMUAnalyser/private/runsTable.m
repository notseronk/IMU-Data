% IMUAnalyser ===================== 5. TABLES ========================================

function T = runsTable(res)
% One row per run: when, how long, how far, top speed (GNSS, and inverter =
% rear wheels), distance (NaN if speed is missing in the run), laps, corners, roll gradient.
[LAP, CRN] = columnIndex();
n = numel(res.runName);
Run = (1:n)';
Name = string(res.runName(:));
Start = strings(n, 1);
Finish = strings(n, 1);
Gap_min = NaN(n, 1);
Dur_s = zeros(n, 1);
Dist_m = zeros(n, 1);
TopGNSS_kmh = zeros(n, 1);
TopInverter_kmh = NaN(n, 1);
Laps = zeros(n, 1);
ValidLaps = zeros(n, 1);
Best_s = NaN(n, 1);
CornerPasses = zeros(n, 1);
MaxPeak_g = NaN(n, 1);
RollGrad_degpg = NaN(n, 1);
for r = 1:n
    ii = res.runStart(r):res.runEnd(r);
    Start(r)  = clockStr(res, res.t(ii(1)));
    Finish(r) = clockStr(res, res.t(ii(end)));
    if r > 1
        Gap_min(r) = round((res.t(ii(1)) - res.t(res.runEnd(r - 1))) / 60, 1);
    end
    Dur_s(r)  = round(res.t(ii(end)) - res.t(ii(1)));
    d = distanceAlong(res, ii);
    Dist_m(r) = round(d(end));
    TopGNSS_kmh(r) = round(max(res.vG(ii)) * 3.6, 1);
    TopInverter_kmh(r) = round(max(res.vInv(ii)) * 3.6, 1);
    inRun = res.laps(:, LAP.run) == r;
    Laps(r) = nnz(inRun);
    ValidLaps(r) = nnz(inRun & res.lapValid);
    if res.bestLap(r) > 0
        Best_s(r) = round(res.laps(inRun & res.laps(:, LAP.num) == res.bestLap(r), LAP.time), 2);
    end
    c = res.corners(:, CRN.run) == r;
    CornerPasses(r) = nnz(c);
    if any(c)
        MaxPeak_g(r) = round(max(res.corners(c, CRN.peakG)), 2);
    end
    RollGrad_degpg(r) = round(fitRollGradient(res.latG, res.roll, res.runSel == r & res.vG > 3, 3 * res.fs), 2);
end
DistShare_pct = round(100 * Dist_m / max(sum(Dist_m), 1, 'includenan'), 1);
T = table(Run, Name, Start, Finish, Gap_min, Dur_s, Dist_m, DistShare_pct, TopGNSS_kmh, TopInverter_kmh, ...
    Laps, ValidLaps, Best_s, CornerPasses, MaxPeak_g, RollGrad_degpg);
end
