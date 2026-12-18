function [ox, oy] = ggOutline(x, y)
% g-g outline: the 95th percentile of combined g in each direction round
% (0,0). A direction counts if it has enough samples (10, or fewer for a
% short run: 1 per 100 samples, at least 5).
% Data all round (a normal lap): 24 directions of 15 deg, closed loop.
% Data only on one side (e.g. a skidpad: steady cornering one way): 72
% directions of 5 deg so the narrow wedge still gets several points, drawn
% as an open edge, broken where 15 deg or more has no data. NaN in ox/oy
% marks a break. Empty if no direction has enough samples.
ang = atan2(y, x);
rad = hypot(x, y);
minN = max(5, min(10, round(numel(x) / 100)));
[rr, a] = binOutline(72);
q = isfinite(rr);
ox = zeros(1, 0);
oy = ox;
if ~any(q), return; end
% gaps: runs of empty 5-deg directions, going round the circle
gapLen = zeros(1, 72);                                % length of the empty run ending at each bin
for b = [1:72 1:72]                                   % twice round, so runs crossing +/-180 deg count
    if q(b)
        gapLen(b) = 0;
    else
        gapLen(b) = gapLen(mod(b - 2, 72) + 1) + 1;
    end
end
if all(gapLen < 3)
    % all round: the usual 15-deg closed outline
    [rr, a] = binOutline(24);
    k = isfinite(rr);
    ox = rr(k) .* cos(a(k));
    oy = rr(k) .* sin(a(k));
    if numel(ox) > 2
        ox = [ox ox(1)];
        oy = [oy oy(1)];
    end
    return;
end
% one side: start just after the longest gap, go once round, break at gaps
[~, gEnd] = max(gapLen);
order = mod(gEnd + (0:71), 72) + 1;
run = 0;
for b = order
    if q(b)
        if run >= 3 && ~isempty(ox)
            ox(end + 1) = NaN; %#ok<AGROW>
            oy(end + 1) = NaN; %#ok<AGROW>
        end
        ox(end + 1) = rr(b) * cos(a(b)); %#ok<AGROW>
        oy(end + 1) = rr(b) * sin(a(b)); %#ok<AGROW>
        run = 0;
    else
        run = run + 1;
    end
end

    function [rr, a] = binOutline(nBins)
        edges = linspace(-pi, pi, nBins + 1);
        a = (edges(1:end - 1) + edges(2:end)) / 2;
        rr = NaN(1, nBins);
        for bb = 1:nBins
            inBin = ang >= edges(bb) & ang < edges(bb + 1);
            if nnz(inBin) >= minN
                rr(bb) = pctile(rad(inBin), 95);
            end
        end
    end
end
