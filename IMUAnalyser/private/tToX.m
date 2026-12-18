function x = tToX(res, t)
% Logger time (s) -> x position on the run timeline: hours of the day with a
% GNSS clock, otherwise minutes from the start of the log
if res.clockOK
    x = (t + res.clockOff) / 3600;
else
    x = t / 60;
end
end
