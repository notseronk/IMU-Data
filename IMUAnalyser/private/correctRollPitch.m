% ---- step 2b: roll and pitch ------------------------------------------------

function [att, notes] = correctRollPitch(t, acc, gyro, gyroBias, up, latAxis, latG, v, fs, nSmooth, P)
% "up" was fixed from the parked car, so body roll and pitch in corners and
% under braking (and a sloped parking spot) let gravity leak into lateral
% and longitudinal g. If selected, attitudeCorrect tracks roll/pitch and
% removes that leak.
notes = {};
fwdAxis = cross(latAxis, up);
fwdAxis = fwdAxis / norm(fwdAxis);
att.latGstatic = latG;
att.latG  = latG;
att.lonG  = movmean(acc * fwdAxis', nSmooth) / 9.81;   % + = accelerating
att.lonGstatic = att.lonG;
att.latGunsm = acc * latAxis' / 9.81;                  % before smoothing
att.lonGunsm = acc * fwdAxis' / 9.81;
att.roll  = NaN(size(t));
att.pitch = NaN(size(t));
att.txt   = 'static levelling';
if ~(isfield(P, 'attitude') && strcmpi(P.attitude, 'corr')), return; end
c = attitudeCorrect(t, acc, gyro, gyroBias, up, latAxis, v, fs, nSmooth);
att.latG = c.latG;
att.lonG = c.lonG;
att.latGunsm = c.latGunsm;
att.lonGunsm = c.lonGunsm;
att.roll = c.roll;
att.pitch = c.pitch;
att.txt = 'roll/pitch corrected';
end
