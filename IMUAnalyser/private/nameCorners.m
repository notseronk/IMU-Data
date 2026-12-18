function corners = nameCorners(corners, laps, lapValid, bestLap, lapFrac, posX, posY, P)
% Names corner passes T1, T2, ... run by run.
% A run with a valid lap: the corners on its best lap are named T1, T2, ...
% in order. On every other lap, a corner gets the same name if it turns
% the same way and sits at nearly the same point round the lap (within
% P.cornerMatchFrac of a lap). Each reference corner is used at most once
% per lap.
% A run with no valid lap (and a log with GNSS position): the run itself is
% the reference - see nameCornersByPlace.
[LAP, CRN] = columnIndex();
hasPos = any(isfinite(posX));
lapValid = lapValid(:);
for r = 1:numel(bestLap)
    if any(laps(:, LAP.run) == r & lapValid) || ~hasPos, continue; end
    corners = nameCornersByPlace(corners, r, posX, posY);
end
for r = find(bestLap > 0)'
    if hasPos && ~any(laps(:, LAP.run) == r & lapValid), continue; end   % named by place above
    ref = corners(corners(:, CRN.run) == r & corners(:, CRN.lap) == bestLap(r), :);
    if isempty(ref), continue; end
    for lapNo = laps(laps(:, LAP.run) == r, LAP.num)'
        kk = find(corners(:, CRN.run) == r & corners(:, CRN.lap) == lapNo);
        if isempty(kk), continue; end
        % D(i, n) = distance round the lap between corner i and reference n
        D = abs(lapFrac(corners(kk, CRN.apexIdx)) - lapFrac(ref(:, CRN.apexIdx))');
        D(corners(kk, CRN.dir) ~= ref(:, CRN.dir)') = Inf;
        D(D >= P.cornerMatchFrac) = Inf;
        for n = 1:size(ref, 1)
            [dm, j] = min(D(:, n));
            if isfinite(dm)
                corners(kk(j), CRN.turn) = n;
                D(j, :) = Inf;
            end
        end
    end
end
end
