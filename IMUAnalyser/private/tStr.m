function s = tStr(res, tt)
% Time-of-day strings HH:MM:SS.FFF for data tips (or seconds if there is
% no GNSS clock). Plain arithmetic: datestr is far too slow for the
% thousands of points a plot's data tips need.
if res.clockOK
    s = hmsStr(tt(:) + res.clockOff, 3);
else
    s = string(compose('%.2f s', tt(:)));
end
end
