function p = pctile(x, q)
% Percentile by linear interpolation (no Statistics Toolbox needed).
x = sort(x(~isnan(x)));
n = numel(x);
if n == 0
    p = NaN;
    return;
end
pos = 1 + (n - 1) * q / 100;
lo = floor(pos);
hi = ceil(pos);
p = x(lo) + (pos - lo) * (x(hi) - x(lo));
end
