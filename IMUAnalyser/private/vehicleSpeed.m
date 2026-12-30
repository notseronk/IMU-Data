% ---- step 2: speed and roll/pitch -------------------------------------------

function [v, speedTxt, vInv, notes] = vehicleSpeed(sig, t, vGnss, P)
% Rear wheel speed from motor RPM, and the speed used for the analysis
% (wheel speed by default, or GNSS ground speed). The wheel radius is the one
% typed for the log (P.wheelRadius), never worked out here. vInv is NaN
% everywhere if there is no radius or no inverter data, and in gaps in it (a gap stays empty: it is
% not filled from GNSS); the analysis speed v is empty there too, except where
% GNSS measured the car standing (< 1 m/s). vInv is always returned so the
% plots can show it even when the analysis uses GNSS.
notes = {};
haveInv = isfield(sig, 'invL') && isfield(sig, 'invR') && ~isempty(sig.invL) && ~isempty(sig.invR);
v = vGnss;
speedTxt = 'GNSS ground speed';
vInv = nan(size(vGnss));
if ~haveInv
    if strcmpi(P.speedSource, 'wheel')
        notes{end + 1} = 'Inverter RPM not available - using GNSS ground speed instead';
    end
    return;
end
if isnan(P.wheelRadius)
    notes{end + 1} = 'No wheel radius typed (Vehicle): inverter speed is left empty and GNSS ground speed is used';
    return;
end
rpmL = resampleTo(t, sig.invL.t, abs(sig.invL.d(:, 1)));
rpmR = resampleTo(t, sig.invR.t, abs(sig.invR.d(:, 1)));
wheelRadS = (rpmL + rpmR) / 2 / P.gearbox * 2 * pi / 60;   % wheel speed, rad/s
vInv = wheelRadS * P.wheelRadius;
notes{end + 1} = sprintf('Wheel radius, as typed: %.4g m', P.wheelRadius);
moved = nnz(isnan(vInv) & ~(vGnss < 1)) * median(diff(t));
if moved >= 0.1
    notes{end + 1} = sprintf('Inverter RPM missing for %.1f s while moving: speed, radius and corners are left empty there', moved);
end
if strcmpi(P.speedSource, 'wheel')
    v = vInv;
    standing = isnan(vInv) & vGnss < 1;     % inverters off, and GNSS measured the car standing
    v(standing) = vGnss(standing);
    speedTxt = 'rear wheel speed';
end
end
