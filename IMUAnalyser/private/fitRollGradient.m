% ---- step 6: roll gradient and grip envelope --------------------------------

function [slope, offset] = fitRollGradient(latG, roll, sel, minEachWay)
% Straight-line fit of roll (deg) against lateral g over samples "sel" with
% |lat g| > 0.2. Needs more than minEachWay samples in each direction: with
% one direction only, the slope can't be separated from the ~1 deg
% uncertainty in the zero. Returns NaN if there isn't enough data.
slope = NaN;
offset = NaN;
use = sel & abs(latG) > 0.2 & ~isnan(roll);
if nnz(use & latG > 0) > minEachWay && nnz(use & latG < 0) > minEachWay
    p = polyfit(latG(use), roll(use), 1);
    slope = p(1);
    offset = p(2);
end
end
