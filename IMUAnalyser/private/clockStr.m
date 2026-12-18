function s = clockStr(res, tt)
% Time of day as HH:MM:SS, or seconds from log start if there is no GNSS
% clock. One string per element of tt.
if isempty(tt)
    s = strings(0, 1);
    return;
end
if res.clockOK
    s = hmsStr(tt(:) + res.clockOff, 0);
else
    s = compose("%.0f s", tt(:));
end
end
