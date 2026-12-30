function corners = nameCorners(corners, laps, lapValid, bestLap, lapFrac, posX, posY, P)
% Names corner passes T1, T2, ... run by run. Only the names are set here: the
% measured values of a pass are never changed.
% A run with a valid lap: the corners on its best lap are named T1, T2, ...
% in order. On every other lap, a corner gets the same name if it turns the
% same way and sits at nearly the same point round the lap (within
% P.cornerMatchFrac of a lap, going round past the lap start). Each name is
% used at most once per lap, closest pair first.
% Laps cut from the gyro start at a slowly moving point of the track, so each
% of them is first lined up with the best lap (lineUp). If it doesn't clearly
% fit one way, its corners are left without a name rather than guessed.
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
    refAt = lapFrac(ref(:, CRN.apexIdx));
    for q = find(laps(:, LAP.run) == r)'
        lapNo = laps(q, LAP.num);
        kk = find(corners(:, CRN.run) == r & corners(:, CRN.lap) == lapNo);
        if isempty(kk), continue; end
        at = lapFrac(corners(kk, CRN.apexIdx));
        other = corners(kk, CRN.dir) ~= ref(:, CRN.dir)';
        shift = 0;
        if laps(q, LAP.src) == 1 && lapNo ~= bestLap(r)
            shift = lineUp(at, refAt, other);
        end
        % D(i, n) = distance round the lap between corner i and reference n
        D = roundLap(at + shift, refAt);
        D(other | ~(D < P.cornerMatchFrac)) = Inf;
        while any(isfinite(D(:)))
            [~, m] = min(D(:));
            [i, n] = ind2sub(size(D), m);
            corners(kk(i), CRN.turn) = n;
            D(i, :) = Inf;
            D(:, n) = Inf;
        end
    end
end
end

function shift = lineUp(at, refAt, other)
% How far (fraction of a lap) a lap's corners must be moved round to fall on
% the reference corners. Every shift is tried; NaN if there is no single
% clear best one: the next best, somewhere else, must be much worse.
% at, refAt: where the corners are. other(i, n) = they turn opposite ways.
shift = NaN;
if numel(at) < 3 || numel(refAt) < 3 || any(isnan(at)) || any(isnan(refAt)), return; end
most = 0.15;                                    % a corner with no partner counts as this far off
tryAt = 0:0.005:0.995;
miss = zeros(size(tryAt));
for s = 1:numel(tryAt)
    D = roundLap(at + tryAt(s), refAt);
    D(other) = most;
    D = min(D, most);
    miss(s) = mean(min(D, [], 2)) + mean(min(D, [], 1));
end
[best, s] = min(miss);
elsewhere = roundLap(tryAt', tryAt(s)) > 0.08;
if best < 0.6 * min(miss(elsewhere))
    shift = tryAt(s);
end
end

function D = roundLap(a, b)
% Distance between points a and b round the lap (fractions of a lap), the
% short way: 0.99 and 0.01 are 0.02 apart. One row per a, one column per b.
D = abs(mod(a(:) - b(:)' + 0.5, 1) - 0.5);
end
