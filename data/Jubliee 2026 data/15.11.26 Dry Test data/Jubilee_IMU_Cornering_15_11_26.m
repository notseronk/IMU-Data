%% Jubilee Dry Test 15/11/2026 - IMU Cornering Analysis
%
% Recreates the plots from "Jubilee_Car_Park_IMU_Cornering_Analysis.docx"
% (17/08/2025 test) for the 15/11/2026 dry test log:
%
%   Fig 1 - Session overview: GNSS speed vs time with each run marked
%   Fig 2 - Track line of each run's best lap (from wheel speed + gyro
%           heading, as GNSS position drifts on this test), coloured by lateral g,
%           with corner labels (apex radius and speed)
%   Fig 3 - Lateral g against corner radius, with the 95th-percentile grip
%           envelope and constant-speed lines
%   Fig 4 - Apex speed against corner radius, with constant-lateral-g lines
%           (3-5 m hairpins highlighted)
%   Fig 5 - Lap times for every run (log vs hand times if you add them)
%   Command window - run table, corner-by-corner table, lap-time tables
%
% Needs MATLAB's Vehicle Network Toolbox (for mdfDatastore). No other
% toolboxes are used.
%
% Method (same as the August report, except where marked *):
%   1. Level the IMU: rotate so the gravity vector measured while stationary
%      points straight down, and remove the stationary gyro bias.
%   2. Lateral g = levelled accelerometer lateral axis, 0.3 s moving average.
%   3. Corner radius R = v / yaw rate, only where yaw > 8 deg/s,
%      v > 2 m/s and R < 60 m.
%      * v = rear wheel speed from motor RPM by default (see SPEED_SOURCE);
%        GNSS speed under-reads at hairpin apexes on this test.
%   4. Laps are cut every 360 deg of integrated gyro heading within a run.
%      * Cut placed mid-hairpin, and laps that don't close on themselves
%        (dead-reckoned) are flagged as mis-cut.
%   5. A corner is a run of yaw > 12 deg/s in one direction lasting >= 0.5 s.
%      Apex = point of smallest radius.
%   6. Grip envelope = 95th-percentile |lateral g| in log-spaced radius bands
%      that contain 8 or more samples.
%   * Track map drawn from wheel speed + gyro heading, not GNSS position
%     (GNSS position drifts by tens of metres over a stint on this test).
%   * Corners need >= 0.3 g peak lateral g (drops pit-lane manoeuvres).
%
% NOTE: on this test the CSG10 IMU is mounted with its X axis vertical
% (gravity reads on accel X, yaw is gyro X, lateral is accel Y). Step 1
% handles any mounting angle automatically, so you don't need to change
% anything if it is remounted. The script prints the tilt it found.

clear; clc; close all;

%% ======================= USER SETTINGS ==================================

MF4_FILE = "Jubilee 16.11.26 DryCombined.mf4";

% Channel group numbers in this MF4 (CAN2, CSG10 IMU/GNSS). If the logger
% config changes, run the "list channel groups" section and update these.
GRP_SPEED    = 70;   % CSG10_NAVTX1 : ground_speed (mm/s), heading
GRP_UTC      = 74;   % CSG10_NAVTX2 : utc_hours, utc_minutes, utc_seconds
GRP_ACCEL    = 78;   % CSG10_ACCELTX: acceleration_x/y/z (m/s^2), 100 Hz
GRP_GYRO     = 79;   % CSG10_GYROTX : gyroscope_x/y/z (deg/s), 100 Hz
GRP_INV_LEFT  = 1;   % G0_INVLEFT_TEL_PDO1 : speed_rpm (motor)
GRP_INV_RIGHT = 2;   % G0_INVRIGHT_TEL_PDO1: speed_rpm (motor)

% Speed used for corner radius and apex speed:
%   "wheel" - rear wheel speed from motor RPM (recommended). On this test the
%             GNSS ground speed under-reads badly at the tightest hairpin
%             apexes (~7 km/h where yaw rate and lateral g both say ~20 km/h).
%   "gnss"  - GNSS ground speed, as in the August report.
% GNSS speed is always used to decide when the car is moving.
SPEED_SOURCE  = "wheel";
GEARBOX_RATIO = 14;      % motor : wheel
WHEEL_RADIUS  = NaN;     % m, effective rolling radius. NaN = calibrate against
                         % GNSS on straights (prints the value it finds)

% Run names. Runs are found automatically (the car moving for > 15 s with
% stops shorter than 20 s). Run the script once, look at Figure 1 and the
% run table, then fill these in, e.g. {"Shakedown", "Sprint 1", ...}.
% Leave empty to use "Run 1", "Run 2", ...
RUN_NAMES = {};

% Hand-timed lap times, one row per lap: [run_number, lap_number, time_s]
% run_number matches the run table printed below. Logged lap 1 is the first
% FULL lap (the standing start up to the first lap cut isn't counted), so
% check the logged lap numbers line up with the timing sheet before comparing.
HAND_LAP_TIMES = [
    % 9   1   14.52
    % 9   2   14.10
];

% Analysis thresholds (from the August report)
SMOOTH_S        = 0.3;    % moving-average window for lateral g / yaw (s)
YAW_MIN_RADIUS  = 8;      % deg/s - min yaw rate to compute radius
V_MIN           = 2;      % m/s   - min speed to compute radius
R_MAX           = 60;     % m     - max radius kept
YAW_MIN_CORNER  = 12;     % deg/s - yaw rate that defines a corner
CORNER_MIN_S    = 0.5;    % s     - min corner duration
CORNER_MIN_G    = 0.3;    % g     - min peak lateral g (drops pit-lane / parking manoeuvres)
HAIRPIN_R       = [3 5];  % m     - radius range highlighted as hairpins
LAP_CLOSE_MAX   = 5;      % m     - a lap must close on itself within this to count as valid
CORNER_MATCH_FRAC = 0.08; % -     - max difference in lap-distance fraction to match a corner across laps

%% ======================= LOAD DATA ======================================

ds = mdfDatastore(MF4_FILE);

% List channel groups (handy if the group numbers above need changing)
numbers  = ds.ChannelGroups{:, 1};
comments = string(ds.ChannelGroups{:, 3});
fprintf("~~ Channel groups 60 onwards ~~\n");
disp([numbers(numbers >= 60), comments(numbers >= 60)]);

spd  = readGroup(ds, GRP_SPEED,    ["ground_speed"]);
utc  = readGroup(ds, GRP_UTC,      ["utc_hours", "utc_minutes", "utc_seconds"]);
acc  = readGroup(ds, GRP_ACCEL,    ["acceleration_x", "acceleration_y", "acceleration_z"]);
gyr  = readGroup(ds, GRP_GYRO,     ["gyroscope_x", "gyroscope_y", "gyroscope_z"]);
invL = readGroup(ds, GRP_INV_LEFT,  ["speed_rpm"]);
invR = readGroup(ds, GRP_INV_RIGHT, ["speed_rpm"]);

%% ======================= PROCESS ========================================
% Everything below works on plain arrays (s, m/s, m/s^2, deg/s).

% --- Put everything on the 100 Hz accelerometer timebase ---------------
t   = acc.t;
A   = [acc.acceleration_x, acc.acceleration_y, acc.acceleration_z];
dropout = all(A == 0, 2);                 % logger dropouts read as all-zero
t = t(~dropout);  A = A(~dropout, :);
[gt, iu] = unique(gyr.t);
G = interp1(gt, [gyr.gyroscope_x(iu), gyr.gyroscope_y(iu), gyr.gyroscope_z(iu)], t, 'linear', 0);
fs = 1 / median(diff(t));                 % ~100 Hz

% GNSS speed (10 Hz): mm/s -> m/s. Remove GNSS glitches: samples more than
% 4 m/s from a 4 s running median are replaced by interpolation (there is a
% 1.5 s spike to 92 km/h at ~13:03 that is physically impossible here).
v10  = double(spd.ground_speed) / 1000;
bad  = abs(v10 - movmedian(v10, 41)) > 4;
v10(bad) = interp1(find(~bad), v10(~bad), find(bad), 'linear', 'extrap');
v10  = movmedian(v10, 5);
fprintf("GNSS speed: %d glitch samples replaced\n", nnz(bad));
[st_, iu] = unique(spd.t);
vG = interp1(st_, v10(iu), t, 'linear', 0);   % GNSS speed, m/s

% Clock time from GNSS UTC (UK local time = UTC in November; add 1 h in BST)
utcSec   = double(utc.utc_hours) * 3600 + double(utc.utc_minutes) * 60 + double(utc.utc_seconds);
clockOff = median(utcSec - utc.t);
clk = @(tt) (tt + clockOff) / 86400;      % -> fraction of a day for datestr

% --- 1. Level the IMU ---------------------------------------------------
still = vG < 0.1 & sqrt(sum(G.^2, 2)) < 3;
gMeas = mean(A(still, :), 1);             % specific force at rest points UP
up    = gMeas / norm(gMeas);
gyroBias = mean(G(still, :), 1);
fprintf("\nIMU levelling: %d stationary samples, |g| = %.3f m/s^2\n", nnz(still), norm(gMeas));
fprintf("  Up vector in sensor axes: [%.3f %.3f %.3f]\n", up);
fprintf("  Tilt of sensor X from vertical: %.1f deg, of sensor Z from vertical: %.1f deg\n", ...
    acosd(abs(up(1))), acosd(abs(up(3))));
fprintf("  Gyro bias removed: [%.2f %.2f %.2f] deg/s\n", gyroBias);

% Yaw rate = gyro about the vertical axis (+ve = anticlockwise from above)
yaw = (G - gyroBias) * up';
% Lateral axis = sensor Y projected onto the horizontal plane
ey = [0 1 0] - ([0 1 0] * up') * up;  ey = ey / norm(ey);
latA = A * ey';

nS     = max(1, round(SMOOTH_S * fs));
yawS   = movmean(yaw, nS);
latG   = movmean(latA, nS) / 9.81;

% --- 2b. Vehicle speed ----------------------------------------------------
% Rear wheel speed = mean |motor rpm| / gearbox ratio -> rad/s x radius
[lt_, iu] = unique(invL.t);  wL = interp1(lt_, abs(invL.speed_rpm(iu)), t, 'linear', 0);
[rt_, iu] = unique(invR.t);  wR = interp1(rt_, abs(invR.speed_rpm(iu)), t, 'linear', 0);
wWheel = (wL + wR) / 2 / GEARBOX_RATIO * 2 * pi / 60;          % rad/s
if isnan(WHEEL_RADIUS)
    cal = vG > 5 & abs(yawS) < 5 & wWheel > 1;                 % straights
    WHEEL_RADIUS = median(vG(cal) ./ wWheel(cal));
    fprintf("  Wheel radius calibrated against GNSS on straights: %.3f m (%d samples)\n", WHEEL_RADIUS, nnz(cal));
end
vWheel = wWheel * WHEEL_RADIUS;
if SPEED_SOURCE == "wheel"
    v = vWheel;
else
    v = vG;
end

% Make +lateral g mean "towards the inside of a left turn"
moving = vG > 3 & v > 3;
c = corrcoef(latG(moving), v(moving) .* deg2rad(yawS(moving)));
if c(1, 2) < 0
    latG = -latG;  c = -c;
end
fprintf("  Lateral g vs speed x yaw rate: r = %.2f (August report: 0.97)\n", c(1, 2));

% --- 3. Corner radius -----------------------------------------------------
R = v ./ abs(deg2rad(yawS));
validR = abs(yawS) > YAW_MIN_RADIUS & v > V_MIN & R < R_MAX;
R(~validR) = NaN;

% --- Find runs (car moving, stops < 20 s) ------------------------------
movingIdx = find(vG > 1);
gaps   = find(diff(t(movingIdx)) > 20);
runStartIdx = movingIdx([1; gaps + 1]);
runEndIdx   = movingIdx([gaps; numel(movingIdx)]);
keep = (t(runEndIdx) - t(runStartIdx)) > 15;
runStartIdx = runStartIdx(keep);  runEndIdx = runEndIdx(keep);
nRuns = numel(runStartIdx);
runName = cell(nRuns, 1);
for r = 1:nRuns
    if r <= numel(RUN_NAMES) && strlength(string(RUN_NAMES{r})) > 0
        runName{r} = char(RUN_NAMES{r});
    else
        runName{r} = sprintf('Run %d', r);
    end
end

% --- 4. Laps -------------------------------------------------------------
% Laps are cut every 360 deg of integrated gyro heading (as in the August
% report). GNSS position is NOT used: it drifts by tens of metres over a
% 30 min stint (4-7 satellites), though it is fine within one lap.
%  - cummax: a lap only ends the first time each new 360 deg is reached,
%    because heading wanders back in S-bends.
%  - The cut is placed at the heading of the fastest-turning point (middle
%    of the tightest hairpin), so it can't jump across an S-bend.
% The partial lap from the standing start to the first cut is not counted,
% so logged lap 1 = first full lap.
% laps(k,:) = [run, lap, startIdx, endIdx, lapTime]
laps = zeros(0, 5);
runSel = zeros(size(t));                  % run number of each sample (0 = none)
lapFrac = NaN(size(t));                   % distance fraction along the lap (0-1)
for r = 1:nRuns
    ii = (runStartIdx(r):runEndIdx(r))';
    runSel(ii) = r;
    psi = cumtrapz(t(ii), yaw(ii));
    psi = psi * sign(psi(end));           % lapping direction counts +ve
    if psi(end) < 360, continue; end      % no full lap (e.g. straight-line run)
    pm = max(cummax(psi), 0);
    % heading phase of the hairpin: fastest yaw during the first 360 deg
    first = find(pm < 360);
    [~, j] = max(abs(yawS(ii(first))));
    phase = mod(psi(first(j)), 360);
    turnsDone = floor((pm - phase) / 360);
    edges = ii(find(diff(turnsDone) > 0) + 1);
    for k = 1:numel(edges) - 1
        laps(end + 1, :) = [r, k, edges(k), edges(k + 1), t(edges(k + 1)) - t(edges(k))]; %#ok<AGROW>
        jj = edges(k):edges(k + 1);
        dist = cumtrapz(t(jj), v(jj));
        lapFrac(jj) = dist / dist(end);
    end
end
lapOf = zeros(size(t));
for k = 1:size(laps, 1)
    lapOf(laps(k, 3):laps(k, 4)) = laps(k, 2);
end
% Lap check: draw each lap from wheel speed + gyro heading (dead reckoning)
% and measure the gap between its start and end. A real lap closes to ~1-2 m;
% a lap whose cut point jumped doesn't close, and is flagged as mis-cut
% (excluded from best lap, marked * in the tables, x in Figure 5).
lapClose = zeros(size(laps, 1), 1);
for k = 1:size(laps, 1)
    [xl, yl] = deadReckon(t, v, yaw, laps(k, 3):laps(k, 4));
    lapClose(k) = hypot(xl(end) - xl(1), yl(end) - yl(1));
end
lapValid = lapClose < LAP_CLOSE_MAX;
fprintf("  Laps: %d found, %d close to within %g m (rest flagged as mis-cut)\n", ...
    numel(lapValid), nnz(lapValid), LAP_CLOSE_MAX);

% --- 5. Corners ---------------------------------------------------------
% corners(k,:) = [run, lap, apexIdx, radius, apexSpeed_kmh, apexLatG, peakLatG, direction, cornerNo]
corners = zeros(0, 9);
minLen = round(CORNER_MIN_S * fs);
for dirn = [1 -1]
    inC = dirn * yawS > YAW_MIN_CORNER & v > V_MIN & runSel > 0;
    d = diff([0; inC; 0]);
    s0 = find(d == 1);  s1 = find(d == -1) - 1;
    for k = 1:numel(s0)
        ii = s0(k):s1(k);
        if numel(ii) < minLen || all(isnan(R(ii))) || max(abs(latG(ii))) < CORNER_MIN_G, continue; end
        [rMin, j] = min(R(ii));
        ia = ii(j);
        corners(end + 1, :) = [runSel(ia), lapOf(ia), ia, rMin, v(ia) * 3.6, ...
            abs(latG(ia)), max(abs(latG(ii))), dirn, 0]; %#ok<AGROW>
    end
end
corners = sortrows(corners, 3);           % time order

% Name corners: T1..Tn from each run's best lap, then match the other laps'
% corners by distance along the lap (within CORNER_MATCH_FRAC of a lap)
% and turn direction. Each reference corner is matched at most once per lap.
bestLap = zeros(nRuns, 1);
for r = 1:nRuns
    L = laps(laps(:, 1) == r, :);
    if isempty(L), continue; end
    lt = L(:, 5);  lt(~lapValid(laps(:, 1) == r)) = Inf;  % ignore mis-cut laps
    if all(isinf(lt)), lt = L(:, 5); end
    [~, b] = min(lt);
    bestLap(r) = L(b, 2);
    ref = corners(corners(:, 1) == r & corners(:, 2) == bestLap(r), :);
    for lapNo = L(:, 2)'
        kk = find(corners(:, 1) == r & corners(:, 2) == lapNo);
        if isempty(kk) || isempty(ref), continue; end
        D = abs(lapFrac(corners(kk, 3)) - lapFrac(ref(:, 3))');
        D(corners(kk, 8) ~= ref(:, 8)') = Inf;
        D(D >= CORNER_MATCH_FRAC) = Inf;
        for n = 1:size(ref, 1)
            [dm, j] = min(D(:, n));
            if isfinite(dm)
                corners(kk(j), 9) = n;
                D(j, :) = Inf;
            end
        end
    end
end

% --- 6. Grip envelope (10 Hz samples, like the report) ------------------
step  = max(1, round(fs / 10));
samp  = 1:step:numel(t);
samp  = samp(~isnan(R(samp)) & runSel(samp) > 0);
Rs    = R(samp);  gS = abs(latG(samp));
bandEdges = logspace(log10(2), log10(R_MAX), 16);
envR = [];  envG = [];
for b = 1:numel(bandEdges) - 1
    inB = Rs >= bandEdges(b) & Rs < bandEdges(b + 1);
    if nnz(inB) >= 8
        envR(end + 1) = sqrt(bandEdges(b) * bandEdges(b + 1)); %#ok<AGROW>
        envG(end + 1) = pctile(gS(inB), 95);                 %#ok<AGROW>
    end
end
inCeil   = envR >= 4 & envR <= 10;
gCeiling = max(envG(inCeil));
if isempty(gCeiling), gCeiling = max(envG); end

%% ======================= TABLES (command window) ========================

fprintf("\n~~ Runs ~~\n");
fprintf("%-4s %-16s %-9s %-9s %8s %9s %5s %9s\n", "#", "Name", "Start", "End", "Dur (s)", "Dist (m)", "Laps", "Best (s)");
for r = 1:nRuns
    ii = runStartIdx(r):runEndIdx(r);
    L  = laps(laps(:, 1) == r, :);
    best = NaN;  if bestLap(r) > 0, best = L(L(:, 2) == bestLap(r), 5); end
    fprintf("%-4d %-16s %-9s %-9s %8.0f %9.0f %5d %9.2f\n", r, runName{r}, ...
        datestr(clk(t(ii(1))), 'HH:MM:SS'), datestr(clk(t(ii(end))), 'HH:MM:SS'), ...
        t(ii(end)) - t(ii(1)), trapz(t(ii), v(ii)), size(L, 1), best);
end

fprintf("\n~~ Corner-by-corner results (medians across laps) ~~\n");
fprintf("Corner names follow each run's fastest lap (see Figure 2). Peak lat g = highest %.1f s average in the corner.\n", SMOOTH_S);
fprintf("%-16s %-6s %5s %10s %12s %10s %12s %10s\n", "Run", "Corner", "Laps", "Radius(m)", "Apex(km/h)", "Apex g", "Peak g med", "Peak best");
for r = 1:nRuns
    C = corners(corners(:, 1) == r & corners(:, 9) > 0, :);
    for n = unique(C(:, 9))'
        Cn = C(C(:, 9) == n, :);
        fprintf("%-16s %-6s %5d %10.2f %12.1f %10.2f %12.2f %10.2f\n", runName{r}, sprintf('T%d', n), ...
            size(Cn, 1), median(Cn(:, 4)), median(Cn(:, 5)), median(Cn(:, 6)), median(Cn(:, 7)), max(Cn(:, 7)));
    end
end

fprintf("\n~~ Logged lap times (* = mis-cut lap, doesn't close on itself) ~~\n");
for r = unique(laps(:, 1))'
    k = find(laps(:, 1) == r);
    flag = repmat(' ', numel(k), 1);  flag(~lapValid(k)) = '*';
    txt = sprintf('%5.1f%c ', [laps(k, 5)'; double(flag')]);
    fprintf("%-16s %s\n", runName{r}, txt);
end

if ~isempty(HAND_LAP_TIMES)
    fprintf("\n~~ Lap times: log vs hand timing ~~\n");
    fprintf("%-16s %5s %11s %11s %14s\n", "Run", "Lap", "Hand (s)", "Logged (s)", "Difference (s)");
    for k = 1:size(HAND_LAP_TIMES, 1)
        j = find(laps(:, 1) == HAND_LAP_TIMES(k, 1) & laps(:, 2) == HAND_LAP_TIMES(k, 2), 1);
        if isempty(j)
            fprintf("%-16s %5d %11.2f %11s %14s\n", runName{HAND_LAP_TIMES(k, 1)}, HAND_LAP_TIMES(k, 2), HAND_LAP_TIMES(k, 3), "-", "no lap in log");
        else
            fprintf("%-16s %5d %11.2f %11.1f %+14.2f\n", runName{HAND_LAP_TIMES(k, 1)}, HAND_LAP_TIMES(k, 2), ...
                HAND_LAP_TIMES(k, 3), laps(j, 5), laps(j, 5) - HAND_LAP_TIMES(k, 3));
        end
    end
end

%% ======================= FIGURES ========================================

blue  = [0.17 0.45 0.82];
grey  = [0.75 0.74 0.71];
dashC = [0.45 0.45 0.45];
blues = [linspace(0.87, 0.08, 256)', linspace(0.92, 0.19, 256)', linspace(0.97, 0.42, 256)'];

% ---------- Fig 1: session overview --------------------------------------
figure('Name', 'Session overview', 'Color', 'w');
tPlot = t(1:step:end);
plot(clk(tPlot) * 24, vG(1:step:end) * 3.6, 'Color', [0.3 0.3 0.3]); hold on;
yl = [0, max(vG) * 3.6 * 1.15];
for r = 1:nRuns
    x0 = clk(t(runStartIdx(r))) * 24;  x1 = clk(t(runEndIdx(r))) * 24;
    patch([x0 x1 x1 x0], [yl(1) yl(1) yl(2) yl(2)], blue, 'FaceAlpha', 0.12, 'EdgeColor', 'none');
    text((x0 + x1) / 2, yl(2) * 0.97, runName{r}, 'HorizontalAlignment', 'center', ...
        'VerticalAlignment', 'top', 'FontSize', 8, 'Rotation', 90);
end
ylim(yl);  grid on;
xt = floor(min(clk(t)) * 24 * 4) / 4 : 0.25 : ceil(max(clk(t)) * 24 * 4) / 4;
set(gca, 'XTick', xt, 'XTickLabel', cellstr(datestr(xt / 24, 'HH:MM')));
xlabel('Time of day (GNSS UTC = UK time in November)');  ylabel('GNSS speed (km/h)');
title('Session overview: shaded = detected runs');

% ---------- Fig 2: track line coloured by lateral g ---------------------
% Each lap is drawn by dead reckoning: integrating wheel speed along the
% gyro heading. This is accurate over a 15-20 s lap and doesn't depend on
% the GNSS position, which drifts by tens of metres over a stint and is
% poor in places on this test. Laps are cut at the same heading, so every
% lap starts at the same point facing the same way and they overlay
% directly. The plot is rotated so the track's long axis is vertical.
% Closure = gap between the start and end of the drawn best lap (a check
% on the dead reckoning: a perfect lap closes to 0 m).
runsWithLaps = find(bestLap > 0)';
nP = numel(runsWithLaps);
if nP > 0
    figure('Name', 'Track line by lateral g', 'Color', 'w', 'Position', [50 50 1300 850]);
    nc = ceil(sqrt(nP));  nr = ceil(nP / nc);
    for p = 1:nP
        r = runsWithLaps(p);
        subplot(nr, nc, p);  hold on;
        L  = laps(laps(:, 1) == r, :);
        Lb = L(L(:, 2) == bestLap(r), :);
        [xb, yb] = deadReckon(t, v, yaw, Lb(3):Lb(4));
        % rotate so the long axis is vertical
        cv  = cov([xb, yb]);
        rot = pi/2 - 0.5 * atan2(2 * cv(1, 2), cv(1, 1) - cv(2, 2));
        Rm  = [cos(rot) -sin(rot); sin(rot) cos(rot)];
        % grey = the 3 laps either side of the best lap
        Lv = lapValid(laps(:, 1) == r);
        for k = find(abs(L(:, 2) - bestLap(r)) <= 3 & L(:, 2) ~= bestLap(r) & Lv)'
            [xg, yg] = deadReckon(t, v, yaw, L(k, 3):L(k, 4));
            xy = Rm * [xg'; yg'];
            plot(xy(1, 1:10:end), xy(2, 1:10:end), '.', 'Color', [0.82 0.82 0.82], 'MarkerSize', 3);
        end
        xy = Rm * [xb'; yb'];
        ib = Lb(3):Lb(4);
        scatter(xy(1, :), xy(2, :), 10, abs(latG(ib)), 'filled');
        C = corners(corners(:, 1) == r & corners(:, 2) == bestLap(r), :);
        for k = 1:size(C, 1)
            j = C(k, 3) - Lb(3) + 1;
            plot(xy(1, j), xy(2, j), 'k.', 'MarkerSize', 14);
            text(xy(1, j) + 1.5, xy(2, j), sprintf('T%d\n%.1f m · %.0f km/h', C(k, 9), C(k, 4), C(k, 5)), 'FontSize', 7);
        end
        % 10 m scale bar
        xr = [min(xy(1, :)) max(xy(1, :))];  yr = [min(xy(2, :)) max(xy(2, :))];
        plot(xr(1) + [0 10], (yr(1) - 4) * [1 1], 'k-', 'LineWidth', 2);
        text(xr(1) + 11, yr(1) - 4, '10 m', 'FontSize', 7);
        axis equal off;  caxis([0 1.3]);  colormap(blues);
        closure = hypot(xb(end) - xb(1), yb(end) - yb(1));
        title(sprintf('%s: best lap (%.1f s, closes to %.1f m)', runName{r}, Lb(5), closure), 'FontWeight', 'normal');
    end
    cb = colorbar('southoutside');  cb.Label.String = 'Lateral g (absolute)';
    cb.Position(1) = 0.3; cb.Position(2) = 0.04; cb.Position(3) = 0.4;
    if exist('sgtitle', 'file'), sgtitle('Best-lap line (wheel speed + gyro heading), coloured by lateral g; labels give apex radius and speed'); end
end

% ---------- Fig 3: lateral g vs corner radius ----------------------------
figure('Name', 'Lateral g vs radius', 'Color', 'w');  hold on;
nShow = min(numel(Rs), 3000);
pick  = round(linspace(1, numel(Rs), nShow));
plot(Rs(pick), gS(pick), 'o', 'MarkerSize', 3, 'MarkerFaceColor', grey, 'MarkerEdgeColor', 'none');
Rline = logspace(log10(2), log10(R_MAX), 200);
for kmh = 15:5:35
    gl = (kmh / 3.6)^2 ./ (Rline * 9.81);
    plot(Rline, gl, '--', 'Color', dashC);
    k = find(gl < 1.55, 1);
    if ~isempty(k), text(Rline(k), gl(k), sprintf(' %d km/h', kmh), 'FontSize', 8, 'Color', dashC, 'VerticalAlignment', 'bottom'); end
end
plot(envR, envG, '-o', 'Color', blue, 'LineWidth', 2, 'MarkerFaceColor', blue);
[gm, im] = max(envG);
text(envR(im), gm + 0.06, sprintf('%.2f g at %.1f m', gm, envR(im)), 'FontWeight', 'bold', 'HorizontalAlignment', 'left');
set(gca, 'XScale', 'log', 'XTick', [2 3 5 10 20 30 60], 'XTickLabel', {'2','3','5','10','20','30','60'}, 'XMinorGrid', 'off');
xlim([2 R_MAX]);  ylim([0 1.6]);  grid on;
xlabel('Corner radius (m, log scale)');  ylabel('Lateral g');
title({sprintf('Lateral g against corner radius: grip ceiling about %.2f g from 4 m to 10 m', gCeiling), ...
    'Grey: 0.1 s cornering samples. Blue: 95th percentile per radius band.', 'Dashed: constant speed.'}, ...
    'FontWeight', 'normal');

% ---------- Fig 4: apex speed vs corner radius ---------------------------
figure('Name', 'Apex speed vs radius', 'Color', 'w');  hold on;
Rl = logspace(log10(2.5), log10(15), 100);
for gl = [0.6 0.8 1.0 1.2]
    sp = sqrt(gl * 9.81 * Rl) * 3.6;
    plot(Rl, sp, '--', 'Color', dashC);
    text(Rl(end), sp(end), sprintf(' %.1f g', gl), 'FontSize', 8, 'Color', dashC);
end
Ca  = corners(corners(:, 2) > 0, :);           % corners on complete laps
isH = Ca(:, 4) >= HAIRPIN_R(1) & Ca(:, 4) <= HAIRPIN_R(2);
plot(Ca(~isH, 4), Ca(~isH, 5), 'o', 'MarkerSize', 6, 'MarkerFaceColor', grey, 'MarkerEdgeColor', 'none');
plot(Ca(isH, 4),  Ca(isH, 5),  'o', 'MarkerSize', 6, 'MarkerFaceColor', blue, 'MarkerEdgeColor', 'none');
if any(isH)
    rH = median(Ca(isH, 4));  vH = median(Ca(isH, 5));
    gH = (vH / 3.6)^2 / (rH * 9.81);
    vPot = sqrt(gCeiling * 9.81 * rH) * 3.6;
    plot([rH rH], [vH vPot], 'k-', 'LineWidth', 1);
    plot(rH, vPot, 'k^', 'MarkerFaceColor', 'k');
    text(rH, vPot + 2, {sprintf('Median hairpin: %.1f m at %.1f km/h (%.2f g)', rH, vH, gH), ...
        sprintf('At %.2f g the same radius allows %.1f km/h', gCeiling, vPot)}, 'FontSize', 9, 'VerticalAlignment', 'bottom');
end
set(gca, 'XScale', 'log', 'XTick', [2.5 3 4 5 7 10 15], 'XTickLabel', {'2.5','3','4','5','7','10','15'}, 'XMinorGrid', 'off');
xlim([2.5 15]);  ylim([0 max(45, max(Ca(:, 5)) + 5)]);  grid on;
xlabel('Corner radius at apex (m, log scale)');  ylabel('Apex speed (km/h)');
title({'Apex speed against corner radius', ...
    'Each dot is one corner on one lap at its tightest point.', ...
    sprintf('Blue: %g-%g m hairpins. Dashed: constant lateral g.', HAIRPIN_R)}, ...
    'FontWeight', 'normal');

% ---------- Fig 5: lap times ---------------------------------------------
if ~isempty(laps)
    figure('Name', 'Lap times', 'Color', 'w');  hold on;
    leg = {};
    for r = unique(laps(:, 1))'
        k = find(laps(:, 1) == r);
        kv = k(lapValid(k));
        h = plot(laps(kv, 2), laps(kv, 5), '-o', 'MarkerSize', 4);
        kb = k(~lapValid(k));
        if ~isempty(kb)
            plot(laps(kb, 2), laps(kb, 5), 'x', 'Color', get(h, 'Color'), 'MarkerSize', 7, 'HandleVisibility', 'off');
        end
        leg{end + 1} = runName{r}; %#ok<AGROW>
    end
    if ~isempty(HAND_LAP_TIMES)
        plot(HAND_LAP_TIMES(:, 2), HAND_LAP_TIMES(:, 3), 'kx', 'MarkerSize', 8, 'LineWidth', 1.5);
        leg{end + 1} = 'Hand timing';
    end
    legend(leg, 'Location', 'northeast');  grid on;
    xlabel('Lap number (cut every 360 deg of gyro heading)');  ylabel('Lap time (s)');
    title({'Logged lap times per run (full laps only; standing start not included)', ...
        'x = mis-cut lap (does not close on itself)'}, 'FontWeight', 'normal');
end

%% ======================= LOCAL FUNCTIONS ================================

function S = readGroup(ds, grp, names)
% Read one channel group into a struct of column vectors plus S.t (seconds).
ds.SelectedChannelGroupNumber = grp;
reset(ds);
T = readall(ds);
vars = T.Properties.VariableNames;
for n = names
    if ~ismember(n, vars)
        error("Channel '%s' not found in group %d (it has: %s). Check the group numbers at the top of the script.", ...
            n, grp, strjoin(vars, ", "));
    end
    S.(n) = double(T.(n));
end
if istimetable(T)
    tt = T.Properties.RowTimes;
else
    tt = T.time;
end
if isduration(tt), S.t = seconds(tt); else, S.t = double(tt); end
S.t = S.t(:);
end

function [x, y] = deadReckon(t, v, yaw, jj)
% Track position over samples jj from speed (m/s) and yaw rate (deg/s).
psi = cumtrapz(t(jj), yaw(jj));                 % heading, deg
x = cumtrapz(t(jj), v(jj) .* cosd(psi));
y = cumtrapz(t(jj), v(jj) .* sind(psi));
end

function p = pctile(x, q)
% Percentile by linear interpolation (avoids needing the Statistics Toolbox).
x = sort(x(~isnan(x)));
n = numel(x);
if n == 0, p = NaN; return; end
pos = 1 + (n - 1) * q / 100;
lo = floor(pos);  hi = ceil(pos);
p = x(lo) + (pos - lo) * (x(hi) - x(lo));
end
