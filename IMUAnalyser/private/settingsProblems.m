function msg = settingsProblems(P)
% What is wrong with the analysis settings P: one line of text for each
% setting that is blank or can't work, as {key, text}; empty if all are fine
msg = cell(0, 2);
zeroOk   = {'smoothS', 'yawMinRadius', 'vMin', 'yawMinCorner', 'cornerMinS', 'cornerMinG', 'hairpinMin', 'lapCloseMax', ...
    'lapClosePct', 'lapLenPct', 'lapMinS', 'skidYaw', 'skidTurns', 'cornerMatchFrac', 'gyroBiasWinMin'};
aboveZero = {'hairpinMax', 'gearbox'};
orBlank   = {'gnssSpeedScale'};                           % NaN = work it out from the data
anyNumber = {'utcOffsetH'};
for k = zeroOk
    check(k{1}, P.(k{1}) >= 0, 'must be a number, 0 or more');
end
for k = aboveZero
    check(k{1}, P.(k{1}) > 0, 'must be a number above 0');
end
for k = orBlank
    check(k{1}, P.(k{1}) > 0 || isnan(P.(k{1})), 'must be above 0, or NaN');
end
for k = anyNumber
    check(k{1}, isfinite(P.(k{1})), 'must be a number');
end
check('wheelRadius', isnan(P.wheelRadius) || (P.wheelRadius > 0 && P.wheelRadius < 1), 'must be in metres, between 0 and 1 (e.g. 0.23), or blank');
for k = {'imuFwd', 'imuLeft', 'imuUp'}
    check(k{1}, abs(P.(k{1})) < 5, 'must be a number in metres, between -5 and 5');
end
check('rMax', P.rMax > 2, 'must be a number above 2');
if P.hairpinMin >= P.hairpinMax
    msg(end + 1, :) = {'hairpinMax', 'must be more than "Hairpin radius from"'};
end

    function check(key, ok, txt)
        if ~ok || isinf(P.(key))
            msg(end + 1, :) = {key, txt};
        end
    end
end
