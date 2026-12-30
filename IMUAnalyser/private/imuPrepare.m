function prep = imuPrepare(sig, P)
% Steps 0-3 of the analysis. Each step is a separate function further down,
% in the same order as here.
%
% Inputs
%   sig.<role>.t   time (s, column) and sig.<role>.d data (one column per signal):
%                  spd = GNSS ground speed, utc = [h m s], acc = [x y z],
%                  gyr = [x y z] deg/s, invL / invR = motor speed (rpm).
%                  pos = [latitude longitude] (deg).
%                  drv = [throttle brake steering] (%).
%                  sats, hacc, pdop = GNSS satellites, accuracy estimate, PDOP.
%                  utc, invL, invR, pos, drv and the last three may be empty.
%   P              settings struct (keys from SETTINGS, plus P.speedSource
%                  'wheel'/'gnss' and P.attitude 'corr'/'static')
% Output: per-sample signals (see the list at the end of imuSegment) plus
% yawS (smoothed yaw rate) and posX/posY/posOrigin (GNSS position).
notes = {};    % lines for the Log tab

% Step 0: put everything on the IMU's 100 Hz clock; clean the GNSS speed
[t, acc, gyro, fs, msg]      = imuTimebase(sig);
notes = [notes, msg];
[vGnss, msg, gnssRaw, did]   = gnssSpeed(sig, t, P);
notes = [notes, msg];
[clockOff, clockOK, msg]     = gnssClock(sig, P);
notes = [notes, msg];

% Step 1: which way is up, gyro bias, yaw rate, and the car's lateral axis
[acc, up, gyroBias, still, msg] = levelImu(acc, gyro, vGnss);
notes = [notes, msg];
did.parkedS = nnz(still) / fs;
did.gravity = norm(mean(acc(still, :), 1));
gyroAsRead = gyro;
[gyro, msg]                  = trackGyroZero(t, gyro, up, gyroBias, still, fs, P);
notes = [notes, msg];
gyroDrift = (gyroAsRead - gyro) * up';    % what was taken off the yaw rate, deg/s
did.driftSteady = ~isempty(msg);
vertG = acc * up' / 9.81;                 % vertical g as measured: gravity included (1 g parked), not smoothed or corrected
yaw = (gyro - gyroBias) * up';            % yaw rate, deg/s, + = anticlockwise seen from above
nSmooth = max(1, round(P.smoothS * fs));  % smoothing window in samples
yawS = movmean(yaw, nSmooth);             % smoothed yaw rate
[latAxis, msg]               = findLateralAxis(acc, up, vGnss, yawS, nSmooth);
notes = [notes, msg];

% Step 1b: move the accelerations from the IMU to the centre of gravity
[acc, msg]                   = moveToCoG(t, acc, gyro, gyroBias, up, latAxis, nSmooth, P);
notes = [notes, msg];
latG = movmean(acc * latAxis', nSmooth) / 9.81;   % lateral g, + = towards inside of a left turn

% Step 2: vehicle speed, then (optionally) correct lateral g for body roll/pitch
[v, speedTxt, vInv, msg]     = vehicleSpeed(sig, t, vGnss, P);
notes = [notes, msg];
vAid = v;                                 % steadies the roll/pitch filter only: GNSS speed where wheel speed is missing
vAid(isnan(v)) = vGnss(isnan(v));
[att, msg]                   = correctRollPitch(t, acc, gyro, gyroBias, up, latAxis, latG, vAid, fs, nSmooth, P);
notes = [notes, msg];
notes = [notes, lateralGCheck(att.latG, att.latGstatic, v, vGnss, yawS, speedTxt, att.txt)];
latG = att.latG;

% Step 3: corner radius at every sample
R = cornerRadius(v, yawS, P);

% GNSS position (for the map and the lap line)
[pos, msg]                   = gnssPosition(sig, t);
notes = [notes, msg];

% throttle, brake, steering (for the plots)
[thr, brk, str, msg]         = driverInputs(sig, t);
notes = [notes, msg];

% satellites, accuracy, PDOP (for the plots)
[sats, hAcc, pdop, msg]      = gnssQuality(sig, t);
notes = [notes, msg];

prep = struct('t', t, 'v', v, 'vG', vGnss, 'vInv', vInv, 'yaw', yaw, 'yawS', yawS, 'latG', latG, 'R', R, ...
    'lonG', att.lonG, 'roll', att.roll, 'pitch', att.pitch, 'latGraw', att.latGstatic, 'attTxt', att.txt, ...
    'clockOff', clockOff, 'clockOK', clockOK, 'fs', fs, 'posX', pos.x, 'posY', pos.y, 'posOrigin', pos.origin, ...
    'throttle', thr, 'brake', brk, 'steering', str, 'vertG', vertG, ...
    'gnssSats', sats, 'gnssAcc', hAcc, 'gnssPdop', pdop, ...
    'gnssRaw', gnssRaw, 'gyroDrift', gyroDrift, 'latGunsm', att.latGunsm, 'lonGunsm', att.lonGunsm, ...   % for the Processing tab
    'lonGstatic', att.lonGstatic, 'did', did, ...
    'log', {notes(:)});
end
