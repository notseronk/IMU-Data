function t = xToT(res, x)
% Inverse of tToX
if res.clockOK
    t = x * 3600 - res.clockOff;
else
    t = x * 60;
end
end
