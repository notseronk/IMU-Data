% ---- maths used by the steps above -------------------------------------------

function att = attitudeCorrect(t, A, G, gyroBias, up, ey, v, fs, nS, gain)
% Roll/pitch-corrected accelerations from a complementary filter on the
% gravity direction. Plain MATLAB: same method and thresholds as the
% Navigation Toolbox complementaryFilter (matches it to ~0.04 deg roll RMS on
% the Jubilee dry log) but ~60x faster, and no toolbox needed.
% A, G: raw accel (m/s^2) and gyro (deg/s) in sensor axes, N x 3, on timebase t.
% up, ey: vertical and lateral unit vectors (sensor axes) from the static levelling.
% v: vehicle speed (m/s). nS: smoothing window (samples).
% gain: accelerometer gain per 100 Hz sample (small = trust the gyro more).
% Returns roll/pitch (deg) and level-frame lateral/longitudinal acceleration (g).
%
% The filter tracks u = the "up" direction seen from the car (vehicle axes).
% Each step: the car rotates by w*dt, so u turns the other way
% (du/dt = -w x u); then u is pulled a little (gain) towards the measured
% specific force, which at rest or with the manoeuvring acceleration
% removed points straight up. Roll and pitch follow from u, and the level
% frame (x forward along the heading, z up) is built from u directly.
if nargin < 10 || isempty(gain)
    gain = 0.001;
end
ex  = cross(ey, up);
ex = ex / norm(ex);
Rsv = [ex; ey; up];                          % sensor -> vehicle (x fwd, y left, z up)
f = A * Rsv';                                % specific force, vehicle axes (m/s^2)
w = deg2rad((G - gyroBias) * Rsv');          % angular rate, vehicle axes (rad/s)
% Aiding: subtract the known manoeuvring acceleration (dv/dt forwards,
% v x yaw rate sideways) so the accelerometer shows only gravity.
vs = movmean(v, nS);
aK = [gradient(vs, t), vs .* movmean(w(:, 3), nS), zeros(size(vs))];
% Missing data. No gyro: roll and pitch are unknown there (NaN), and the filter
% waits. No speed: the manoeuvring part is unknown, so gyro only.
noGyro = any(~isfinite(w), 2) | any(~isfinite(f), 2);
noAid = noGyro | any(~isfinite(aK), 2);
fIn = f;
fIn(noGyro, :) = 0;
w(noGyro, :) = 0;
aK(noAid, :) = 0;
% Roll/pitch change slowly: run the filter on 4-sample block means (25 Hz
% from 100 Hz) and interpolate back.
dec = max(1, round(fs / 25));
n   = floor(size(f, 1) / dec) * dec;
blk = @(x) squeeze(mean(reshape(x(1:n, :), dec, n / dec, []), 1));
fb = blk(fIn - aK);
blkAny = @(x) any(reshape(x(1:n), dec, []), 1)';
noGyroB = blkAny(noGyro);
noAidB = blkAny(noAid);
wb = blk(w);
tb = mean(reshape(t(1:n), dec, []), 1)';
nb = size(fb, 1);
k  = gain * dec;                             % gain per (25 Hz) step
dt = repmat(dec / fs, nb, 1);                % fixed step: across logger-off gaps the gyro says nothing
% Accelerometer trust falls with how far its reading is from 1 g (full
% within 10 %, none beyond 20 %), as in MATLAB's complementaryFilter.
g0 = 9.80665;
errMag = abs(vecnorm(fb, 2, 2) - g0) / g0;
kAcc = k * min(1, max(0, 2 - 10 * errMag));
kAcc(noAidB) = 0;
% Gyro bias is re-estimated while the car is steady (reading ~1 g and the
% rate not changing), also as in complementaryFilter. The parts of that
% test that don't depend on the running bias are worked out up front.
mAcc = vecnorm(fb, 2, 2);
steady = abs(mAcc - g0) <= 0.1 & all(abs(wb - [0 0 0; wb(1:end - 1, :)]) <= 0.01, 2) & ~noAidB;
an = fb ./ max(mAcc, eps);                   % measured up direction
U  = zeros(nb, 3);
% start level, as complementaryFilter does
u1 = 0;
u2 = 0;
u3 = 1;
% gyro bias (rad/s)
b1 = 0;
b2 = 0;
b3 = 0;
h  = dt(1);
for i = 1:nb
    w1 = wb(i, 1);
    w2 = wb(i, 2);
    w3 = wb(i, 3);
    if steady(i) && abs(w1 - b1) <= 0.2 && abs(w2 - b2) <= 0.2 && abs(w3 - b3) <= 0.2
        b1 = b1 + 0.01 * (w1 - b1);
        b2 = b2 + 0.01 * (w2 - b2);
        b3 = b3 + 0.01 * (w3 - b3);
    end
    % gyro: rotate u by -(w - bias)*dt (Rodrigues, exact for a constant rate)
    t1 = (w1 - b1) * h;
    t2 = (w2 - b2) * h;
    t3 = (w3 - b3) * h;
    a = sqrt(t1 * t1 + t2 * t2 + t3 * t3);
    if a > 0
        k1 = -t1 / a;
        k2 = -t2 / a;
        k3 = -t3 / a;
        c = cos(a);
        s = sin(a);
        d = (k1 * u1 + k2 * u2 + k3 * u3) * (1 - c);
        n1 = u1 * c + (k2 * u3 - k3 * u2) * s + k1 * d;
        n2 = u2 * c + (k3 * u1 - k1 * u3) * s + k2 * d;
        n3 = u3 * c + (k1 * u2 - k2 * u1) * s + k3 * d;
        u1 = n1;
        u2 = n2;
        u3 = n3;
    end
    % accelerometer: pull towards the measured direction
    g = kAcc(i);
    if g > 0
        u1 = (1 - g) * u1 + g * an(i, 1);
        u2 = (1 - g) * u2 + g * an(i, 2);
        u3 = (1 - g) * u3 + g * an(i, 3);
    end
    r = sqrt(u1 * u1 + u2 * u2 + u3 * u3);
    u1 = u1 / r;
    u2 = u2 / r;
    u3 = u3 / r;
    U(i, 1) = u1;
    U(i, 2) = u2;
    U(i, 3) = u3;
end
% back to the full rate
U(noGyroB, :) = NaN;
U = interp1(tb, U, t, 'linear', 'extrap');
U = U ./ vecnorm(U, 2, 2);
att.pitch = -asind(max(-1, min(1, U(:, 1))));            % + = nose down
att.roll  = atan2d(U(:, 2), U(:, 3));                    % + = rolled right (left side up)
% level frame: z = up, x = the car's forward axis flattened, y = z x x
xL = [ones(size(U, 1), 1), zeros(size(U, 1), 2)] - U(:, 1) .* U;
xL = xL ./ vecnorm(xL, 2, 2);
yL = cross(U, xL, 2);
att.latGunsm = sum(f .* yL, 2) / 9.81;                   % before smoothing
att.lonGunsm = sum(f .* xL, 2) / 9.81;
att.latG    = movmean(sum(f .* yL, 2), nS) / 9.81;
att.lonG    = movmean(sum(f .* xL, 2), nS) / 9.81;
att.latGraw = movmean(f(:, 2), nS) / 9.81;
att.lonGraw = movmean(f(:, 1), nS) / 9.81;
end
