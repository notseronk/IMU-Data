function txt = stepResults(prep, P)
% What each processing step did to this log: a short text per step of the
% Processing tab. prep = output of imuPrepare, P = the settings it was made with.
txt = struct('gnss', '', 'level', '', 'drift', '', 'speed', '', 'att', '', 'smooth', '', 'radius', '');
if ~isfield(prep, 'did')                                 % a session saved before these were kept
    for k = fieldnames(txt)'
        txt.(k{1}) = 'Press Analyse to see this';
    end
    return;
end
did = prep.did;
txt.gnss = sprintf('%d false readings removed', did.glitches);
if did.noFix > 0
    txt.gnss = sprintf('%s, %d without a fix', txt.gnss, did.noFix);
end
txt.level = sprintf('%.0f s parked, gravity %.2f m/s²', did.parkedS, did.gravity);
largest = max(abs(prep.gyroDrift));
if P.gyroBiasWinMin <= 0
    txt.drift = 'Off';
elseif largest > 0
    txt.drift = sprintf('Largest fix %.3f deg/s', largest);
elseif did.driftSteady
    txt.drift = 'Already steady: nothing changed';
else
    txt.drift = 'Too little parked time to measure it';
end
if ~strcmpi(P.speedSource, 'wheel')
    txt.speed = 'GNSS speed used';
elseif any(isfinite(prep.vInv))
    txt.speed = sprintf('Wheel speed used, radius %.4g m', P.wheelRadius);
elseif isnan(P.wheelRadius)
    txt.speed = 'GNSS used: no wheel radius typed';
else
    txt.speed = 'GNSS used: no inverter speed in log';
end
moving = prep.v > P.vMin;
if any(isfinite(prep.roll))
    change = prep.latG(moving) - prep.latGraw(moving);
    txt.att = sprintf('Changes lateral g by %.3f g (RMS)', sqrt(mean(change .^ 2, 'omitnan')));
else
    txt.att = 'Off';
end
n = max(1, round(P.smoothS * prep.fs));
if n > 1
    txt.smooth = sprintf('Average of %d samples', n);
else
    txt.smooth = 'Off';
end
driving = moving & isfinite(prep.yawS);
txt.radius = sprintf('Kept for %.0f %% of driving', 100 * nnz(isfinite(prep.R)) / max(nnz(driving), 1));
end
