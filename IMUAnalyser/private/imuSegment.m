function res = imuSegment(prep, seg, P)
% Steps 4-6 of the analysis: runs, laps, corners, roll gradient, envelope.
% prep comes from imuPrepare. seg (optional, may be empty) says how to cut:
%   seg.runs     n x 2 [start end] times of each run (s, logger clock).
%                Empty = one run per stretch the logger was recording
%                (loggedStretches); the user splits them from there.
%   seg.runName  names for those runs (cell; optional). Without seg.runs
%                they are kept only if the number of runs is the same.
%   seg.lapStarts  times (s) a lap starts at (set by Crop; optional)
%   seg.runLine  each run's start/finish line, one row [lat1 lon1 lat2 lon2]
%                per row of seg.runs (NaN = none: laps from the gyro heading).
%                Kept like runName.
%   seg.lapLine  (older files and sessions) one 2 x 2 [lat lon; lat lon] line
%                for the whole log: it becomes the line of the runs that
%                cross it at least twice, and of no other run.
if nargin < 2 || isempty(seg)
    seg = struct();
end
notes = {};
t = prep.t;
v = prep.v;
vGnss = prep.vG;
yaw = prep.yaw;
yawS = prep.yawS;
latG = prep.latG;
R = prep.R;
fs = prep.fs;

% Step 4: runs, laps, and whether each lap is valid
if isfield(seg, 'runs') && ~isempty(seg.runs)
    [runStart, runEnd, used] = runsFromTimes(t, seg.runs);
    runHow = 'set by hand';
else
    [runStart, runEnd] = loggedStretches(t, vGnss);
    used = (1:numel(runStart))';
    runHow = 'one per logged stretch';
end
nRuns = numel(runStart);
runName = arrayfun(@(r) sprintf('Run %d', r), (1:nRuns)', 'UniformOutput', false);
% names: hand-set runs keep theirs; otherwise only if the count matches
given = {};
if isfield(seg, 'runName')
    given = seg.runName(:);
end
if strcmp(runHow, 'set by hand') && numel(given) >= max([used; 0])
    given = given(used);
elseif numel(given) ~= nRuns
    given = {};
end
for r = 1:numel(given)
    if ~isempty(given{r})
        runName{r} = char(given{r});
    end
end
notes{end + 1} = sprintf('Runs: %d, %s', nRuns, runHow);

% lap lines, one per run (NaN = none), kept the same way as the names
runLine = NaN(nRuns, 4);
oldLine = isfield(seg, 'lapLine') && numel(seg.lapLine) == 4;
if oldLine                              % tried on every run; kept below on those that cross it
    runLine = repmat(reshape(seg.lapLine', 1, 4), nRuns, 1);
elseif isfield(seg, 'runLine') && ~isempty(seg.runLine)
    given = seg.runLine;
    if strcmp(runHow, 'set by hand') && size(given, 1) >= max([used; 0])
        runLine = given(used, :);
    elseif size(given, 1) == nRuns
        runLine = given;
    end
end
lineXY = NaN(nRuns, 4);
hasLine = isfinite(runLine(:, 1));
if any(hasLine) && isempty(prep.posOrigin)
    notes{end + 1} = 'Lap line not used: this log has no GNSS position';
elseif any(hasLine)
    for r = find(hasLine)'
        xy = latLonToXY(reshape(runLine(r, :), 2, 2)', prep.posOrigin);
        lineXY(r, :) = reshape(xy', 1, 4);
    end
end
lapStarts = zeros(0, 1);
if isfield(seg, 'lapStarts')
    lapStarts = seg.lapStarts(:);
end
[laps, runSel, lapFrac] = findLaps(t, yaw, yawS, v, runStart, runEnd, prep.posX, prep.posY, lineXY, P, lapStarts);
[lapOf, lapClose, lapDist] = lapClosure(t, v, yaw, laps);
lapValid = lapIsValid(laps, lapClose, lapDist, P);
[LAP, ~] = columnIndex();
if oldLine
    crossed = ismember((1:nRuns)', laps(laps(:, LAP.src) == 2, LAP.run));
    runLine(~crossed, :) = NaN;
    lineXY(~crossed, :) = NaN;
    notes{end + 1} = sprintf('Lap line from an older file: kept on the %d run(s) that cross it', nnz(crossed));
end
byLine = laps(:, LAP.src) == 2;
if any(byLine)
    notes{end + 1} = sprintf(['Laps cut at the lap line: %d, of which %d are within %g%% of their run''s median ', ...
        'lap length (rest flagged mis-cut)'], nnz(byLine), nnz(lapValid & byLine), P.lapLenPct);
end
missed = find(isfinite(lineXY(:, 1)))';
missed = missed(~ismember(missed, laps(laps(:, LAP.src) >= 2, LAP.run)));
if ~isempty(missed)
    notes{end + 1} = sprintf('Lap line not crossed twice in %s (or GNSS position missing for over 10 %% of it): laps cut from the gyro heading instead', ...
        strjoin(runName(missed), ', '));
end
skid = laps(:, LAP.src) >= 3;
if any(skid)
    notes{end + 1} = sprintf('Skidpad laps (full circles in runs that circle both ways): %d left, %d right', ...
        nnz(laps(:, LAP.src) == 3), nnz(laps(:, LAP.src) == 4));
end
byGyro = ~byLine & ~skid;
if any(byGyro) || isempty(laps)
    notes{end + 1} = sprintf(['Laps cut from the gyro heading: %d, of which %d close on themselves within the larger of %g m and ', ...
        '%g%% of the lap length (rest flagged mis-cut)'], nnz(byGyro), nnz(lapValid & byGyro), P.lapCloseMax, P.lapClosePct);
end

% Step 5: corners, named T1, T2... by matching each lap against the run's best lap
% (a run with no valid lap: by where on track each apex is)
corners = findCorners(t, yawS, v, R, latG, runSel, lapOf, fs, P);
bestLap = pickBestLaps(laps, lapValid, nRuns);
corners = nameCorners(corners, laps, lapValid, bestLap, lapFrac, prep.posX, prep.posY, P);
if ~isempty(corners)
    [~, CRN] = columnIndex();
    notes{end + 1} = sprintf('Corner passes: %d, of which %d have no name (not on a lap, or no clear match to the best lap)', ...
        size(corners, 1), nnz(corners(:, CRN.turn) == 0));
end

% Step 6: roll gradient and grip envelope
inRunMoving = runSel > 0 & vGnss > 3;
[rollGrad, rollOffset] = fitRollGradient(latG, prep.roll, inRunMoving, 3 * fs);
if ~isnan(rollGrad)
    notes{end + 1} = sprintf('Roll gradient (all runs): %.2f deg/g (zero offset %.2f deg; ~1 deg uncertainty from the parked reference)', ...
        rollGrad, rollOffset);
end
env = gripEnvelope(R, latG, runSel, fs, P);
notes{end + 1} = sprintf('Grip ceiling (max 95th-pct lat g, 4-10 m): %.2f g', env.gCeiling);
notes = [prep.log(:); notes(:)];

% ---- results ------------------------------------------------------------
% Per-sample signals (one value per IMU sample, 100 Hz):
%   t        time (s, logger clock)          v       vehicle speed used (m/s)
%   vG       GNSS ground speed (m/s)         yaw     yaw rate (deg/s, + = left)
%   latG     lateral g (+ = left turn)       lonG    longitudinal g (+ = accelerating)
%            (both at the CoG if the IMU position settings are set, otherwise at the IMU)
%   vInv     inverter (rear wheel) speed (m/s; NaN if the log has no inverter data)
%   latGraw  lateral g, static levelling     roll    roll (deg, + = rolled right; NaN if not corrected)
%   pitch    pitch (deg, + = nose down)      R       corner radius (m; NaN when not cornering)
%   runSel   run number (0 = parked)         lapOf   lap number (0 = not in a full lap)
%   posX     GNSS position east (m)          posY    GNSS position north (m)
%            (from posOrigin = [lat lon] of the log's median position; NaN without a fix)
%   throttle, brake (0-100 %)              steering (% of full lock, + = right)
%            (NaN where not logged)
%   gnssSats satellites used                 gnssAcc receiver's own accuracy estimate (m; see gnssQuality)
%   gnssPdop PDOP (lower = better)           (all three NaN where not logged)
%   gnssRaw  GNSS speed as logged (m/s): nothing removed or smoothed; plots only
%   vertG    vertical g at the IMU as measured (gravity included, so 1 = parked; not
%            smoothed, not corrected for roll/pitch or moved to the CoG)
% Runs:   runStart, runEnd (sample index), runName, bestLap (lap number per run, 0 = none),
%         runUsed (row of seg.runs each run came from),
%         runsByHand (true if the runs were set in the run editor)
% Laps:   laps (one row per lap, columns in columnIndex), lapClose (m), lapDist (m), lapValid,
%         runLine (each run's start/finish line, one row [lat1 lon1 lat2 lon2] per run,
%         NaN = none), runLineXY (same in m: [x1 y1 x2 y2])
% Corners: corners (one row per corner pass, columns in columnIndex)
% Envelope: sampIdx (10 Hz cornering samples), Rs / gS (their radius and |lat g|),
%           envR / envG (95th-percentile curve), gCeiling (g)
% Other:  fs (Hz), clockOff / clockOK (logger time -> time of day), log, attTxt, rollGrad
for q = {'throttle', 'brake', 'steering', 'vertG', 'gnssSats', 'gnssAcc', 'gnssPdop', 'gnssRaw'}             % a session saved before these were read hasn't got them
    if ~isfield(prep, q{1})
        prep.(q{1}) = NaN(numel(t), 1);
    end
end
res = struct('t', t, 'v', v, 'vG', vGnss, 'vInv', prep.vInv, 'yaw', yaw, 'latG', latG, 'R', R, ...
    'runStart', runStart, 'runEnd', runEnd, 'runName', {runName}, 'runSel', runSel, ...
    'runsByHand', strcmp(runHow, 'set by hand'), 'runUsed', used(:), ...
    'laps', laps, 'lapOf', lapOf, 'lapClose', lapClose, 'lapDist', lapDist, 'lapValid', lapValid, ...
    'runLine', runLine, 'runLineXY', lineXY, ...
    'corners', corners, 'bestLap', bestLap, 'Rs', env.Rs, 'gS', env.gS, 'envR', env.envR, 'envG', env.envG, ...
    'gCeiling', env.gCeiling, 'clockOff', prep.clockOff, 'clockOK', prep.clockOK, 'log', {notes(:)}, 'sampIdx', env.sampIdx(:), ...
    'lonG', prep.lonG, 'roll', prep.roll, 'pitch', prep.pitch, 'latGraw', prep.latGraw, 'attTxt', prep.attTxt, ...
    'rollGrad', rollGrad, 'fs', fs, 'posX', prep.posX, 'posY', prep.posY, 'posOrigin', prep.posOrigin, ...
    'throttle', prep.throttle, 'brake', prep.brake, 'steering', prep.steering, 'vertG', prep.vertG, ...
    'gnssSats', prep.gnssSats, 'gnssAcc', prep.gnssAcc, 'gnssPdop', prep.gnssPdop, 'gnssRaw', prep.gnssRaw);
end
