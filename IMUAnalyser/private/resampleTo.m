function y = resampleTo(tNew, tOld, data)
% Readings (rows of data at times tOld) put onto times tNew: a straight line
% between two neighbouring readings. NaN where there is no data: before the
% first reading, after the last, and between readings more than maxGap
% apart. Duplicate timestamps are dropped.
tNew = tNew(:);
[tu, iu] = unique(tOld(:));
if numel(tu) < 2
    y = NaN(numel(tNew), size(data, 2));
    return;
end
y = interp1(tu, data(iu, :), tNew, 'linear', NaN);
for g = find(diff(tu) > maxGap())'
    y(tNew > tu(g) & tNew < tu(g + 1), :) = NaN;
end
end
