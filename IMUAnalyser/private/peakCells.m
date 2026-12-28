function [D, heads] = peakCells(K, pts, cfg)
% The max / min table under a plot tab: a row per run or lap, and for each
% channel its max and / or min (cfg.peaks) with where on the x axis it is.
% K: peakLines, pts: peakPoints. D = text cells, heads = column headings.
first = K([K.curve] == 1);                             % the channels
nK = numel(first);
nC = numel(K) / nK;
switch probeAxis(cfg.x)
    case 't'
        where = 'at (s)';
        fmt = '%.2f';
    case 'd'
        where = 'at (m)';
        fmt = '%.1f';
    case 'v'
        where = 'at (km/h)';
        fmt = '%.1f';
    otherwise
        where = 'at x';
        fmt = '%.2f';
end
ends = {'max', 'xMax', 'Max '; 'min', 'xMin', 'Min '};
ends = ends([~strcmp(cfg.peaks, 'min'), ~strcmp(cfg.peaks, 'max')], :);
D = cell(nC, 1);
D(:, 1) = {K(1:nK:end).name};
heads = {'Run'};
for k = 1:nK
    for m = 1:size(ends, 1)
        heads = [heads, {[ends{m, 3} first(k).lbl], where}]; %#ok<AGROW>
        col = cell(nC, 2);
        for c = 1:nC
            p = pts((c - 1) * nK + k);
            col{c, 1} = peakText(p.(ends{m, 1}), first(k).unit);
            col{c, 2} = char(8211);
            if ~isnan(p.(ends{m, 2}))
                col{c, 2} = sprintf(fmt, p.(ends{m, 2}));
            end
        end
        D = [D, col]; %#ok<AGROW>
    end
end
end
