function s = probeText(x, kind)
% A probe's position, with its unit if kind (see probeAxis) is given, e.g.
% "75 m". 4 figures, or as many as it takes to show the whole number and a
% decimal: 12345.6, not 1.235e+04.
s = sprintf('%.*g', max(4, floor(log10(max(abs(x), 1))) + 2), x);
if nargin > 1
    units = struct('t', 's', 'd', 'm', 'v', 'km/h');
    s = [s ' ' units.(kind)];
end
end
