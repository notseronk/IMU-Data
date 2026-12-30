function D = stepSignals(prep, used, P, step, show, jj)
% A signal before and after one processing step, for the graph on the
% Processing tab. prep = output of imuPrepare, used = the settings it was made
% with, P = the settings now typed, step = key of the step, show = which signal
% (steps that change several), jj = samples of the run shown.
% Only this step is worked out again with P: the steps before it are as analysed.
% D: t (s into the run), before, after (empty: nothing to draw), their names,
% label (y axis), yMax (NaN = fit) and note (what the user should know).
D = struct('t', [], 'before', [], 'after', [], 'beforeName', 'before', 'afterName', 'after', 'label', '', 'yMax', NaN, 'note', '');
if strcmp(step, 'level')
    D.note = 'This step has no graph: see the numbers on its row';
    return;
elseif ~isfield(prep, 'did')
    D.note = 'This session was saved by an older version: press Analyse to see the graph';
    return;
elseif isempty(jj)
    D.note = 'No run to show';
    return;
end
D.t = prep.t(jj) - prep.t(jj(1));
switch step
    case 'gnss'
        D.before = prep.gnssRaw(jj) * 3.6;
        D.after = prep.vG(jj) * 3.6;
        D.beforeName = 'as logged';
        D.afterName = 'cleaned';
        D.label = 'GNSS speed (km/h)';
    case 'drift'
        D.before = prep.gyroDrift(jj);
        D.after = D.before * 0;
        D.beforeName = 'drift found';
        D.afterName = 'after the fix';
        D.label = 'Error in yaw rate (deg/s)';
        if used.gyroBiasWinMin <= 0
            D.before = [];
            D.note = 'Drift correction was off, so the drift was not measured';
        elseif ~any(prep.gyroDrift)
            D.before = [];
            D.note = 'Nothing was changed on this log: see the row above';
        end
        if P.gyroBiasWinMin ~= used.gyroBiasWinMin
            D.note = strtrim([D.note, '  The new value shows after Analyse']);
        end
    case 'speed'
        D.label = 'Speed (km/h)';
        wheel = prep.vInv(jj) * 3.6;
        gnss = prep.vG(jj) * 3.6;
        if ~any(isfinite(prep.vInv))
            D.before = NaN(size(gnss));
            D.after = gnss;
            D.beforeName = 'wheel (none)';
            D.afterName = 'GNSS (used)';
            D.note = 'No wheel speed: it needs inverter data and a wheel radius (Vehicle)';
        elseif strcmpi(P.speedSource, 'wheel')
            D.before = gnss;
            D.after = wheel;
            D.beforeName = 'GNSS (not used)';
            D.afterName = 'wheel (used)';
        else
            D.before = wheel;
            D.after = gnss;
            D.beforeName = 'wheel (not used)';
            D.afterName = 'GNSS (used)';
        end
    case 'att'
        if strcmp(show, 'lon')
            D.before = prep.lonGstatic(jj);
            D.after = prep.lonG(jj);
            D.label = 'Longitudinal g (+ = accelerating)';
        else
            D.before = prep.latGraw(jj);
            D.after = prep.latG(jj);
            D.label = 'Lateral g (+ = left turn)';
        end
        D.beforeName = 'levelled only';
        D.afterName = 'corrected';
        if ~strcmpi(P.attitude, 'corr')
            D.after = D.before;
            D.afterName = 'not corrected';
        elseif ~strcmpi(used.attitude, 'corr')
            D.after = NaN(size(D.before));
            D.note = 'The corrected line shows after Analyse';
        end
    case 'smooth'
        n = max(1, round(P.smoothS * prep.fs));
        switch show
            case 'lon'
                x = prep.lonGunsm;
                D.label = 'Longitudinal g (+ = accelerating)';
            case 'yaw'
                x = prep.yaw;
                D.label = 'Yaw rate (deg/s, + = left)';
            otherwise
                x = prep.latGunsm;
                D.label = 'Lateral g (+ = left turn)';
        end
        y = movmean(x, n);
        D.before = x(jj);
        D.after = y(jj);
        D.beforeName = 'not smoothed';
        D.afterName = sprintf('smoothed %.4g s', P.smoothS);
        if n == 1
            D.afterName = 'smoothing off';
        end
    case 'radius'
        D.before = prep.v(jj) ./ abs(deg2rad(prep.yawS(jj)));
        D.after = cornerRadius(prep.v(jj), prep.yawS(jj), P);
        D.beforeName = 'all';
        D.afterName = 'kept';
        D.label = 'Corner radius (m)';
        D.yMax = 2 * P.rMax;
end
end
