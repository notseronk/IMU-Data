% ---- step 2: speed and roll/pitch -------------------------------------------

function [v, speedTxt, vInv, notes] = vehicleSpeed(sig, t, vGnss, yawS, P)
% Rear wheel speed from motor RPM, and the speed used for the analysis
% (wheel speed by default, or GNSS ground speed). The wheel radius is
% calibrated against GNSS on straights unless set. vInv is NaN everywhere if
% the log has no inverter data; it is always returned so the Speed vs time
% tab can show it even when the analysis uses GNSS.
notes = {};
haveInv = isfield(sig, 'invL') && isfield(sig, 'invR') && ~isempty(sig.invL) && ~isempty(sig.invR);
v = vGnss;  speedTxt = 'GNSS ground speed';
vInv = nan(size(vGnss));
if ~haveInv
    if strcmpi(P.speedSource, 'wheel')
        notes{end + 1} = 'Inverter RPM not available - using GNSS ground speed instead';
    end
    return;
end
rpmL = resampleTo(t, sig.invL.t, abs(sig.invL.d(:, 1)));
rpmR = resampleTo(t, sig.invR.t, abs(sig.invR.d(:, 1)));
wheelRadS = (rpmL + rpmR) / 2 / P.gearbox * 2 * pi / 60;   % wheel speed, rad/s
rWheel = P.wheelRadius;
if isnan(rWheel)
    straight = vGnss > 5 & abs(yawS) < 5 & wheelRadS > 1;
    rWheel = median(vGnss(straight) ./ wheelRadS(straight));
    notes{end + 1} = sprintf('Wheel radius calibrated against GNSS on straights: %.3f m (%d samples)', rWheel, nnz(straight));
end
vInv = wheelRadS * rWheel;
if strcmpi(P.speedSource, 'wheel'), v = vInv;  speedTxt = 'rear wheel speed'; end
end
