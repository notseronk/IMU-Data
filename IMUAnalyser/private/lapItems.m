function [items, nums] = lapItems(res, r)
% The laps of run r for a dropdown: text (number, time, best or mis-cut)
% and lap number, as 1-by-n cell arrays
[LAP, ~] = columnIndex();
rows = find(res.laps(:, LAP.run) == r);
items = cell(1, numel(rows));
nums = cell(1, numel(rows));
for q = 1:numel(rows)
    n = res.laps(rows(q), LAP.num);
    flag = '';
    if ~res.lapValid(rows(q))
        flag = '  (mis-cut)';
    end
    if n == res.bestLap(r)
        flag = '  (best)';
    end
    items{q} = sprintf('Lap %d - %.1f s%s', n, res.laps(rows(q), LAP.time), flag);
    nums{q} = n;
end
end
