function [clockOff, clockOK, notes] = gnssClock(sig, P)
% Offset that turns logger time into time of day: tod = t + clockOff (s).
notes = {};
if isfield(sig, 'utc') && ~isempty(sig.utc)
    u = sig.utc.d;   % [hours minutes seconds]
    clockOff = median(u(:, 1) * 3600 + u(:, 2) * 60 + u(:, 3) - sig.utc.t(:)) + P.utcOffsetH * 3600;
    clockOK = true;
else
    clockOff = 0;
    clockOK = false;
    notes{end + 1} = 'No GNSS UTC time: times shown are seconds from the start of the log';
end
end
