function s = probeText(x, kind)
% A probe's position with its unit, e.g. "75 m" (kind: see probeAxis)
units = struct('t', 's', 'd', 'm', 'v', 'km/h');
s = sprintf('%.4g %s', x, units.(kind));
end
