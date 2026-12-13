function [latAxis, notes] = findLateralAxis(acc, up, vGnss, yawS, nSmooth)
% The lateral axis is the horizontal direction whose acceleration best
% matches speed x yaw rate (the centripetal acceleration) in corners.
% e1, e2 are any two horizontal directions; a least-squares fit finds the
% mix of them that matches.
[~, kMin] = min(abs(up));
e1 = zeros(1, 3);  e1(kMin) = 1;               % sensor axis least aligned with up...
e1 = e1 - (e1 * up') * up;  e1 = e1 / norm(e1); % ...made horizontal
e2 = cross(up, e1);
a1 = movmean(acc * e1', nSmooth);  a2 = movmean(acc * e2', nSmooth);
cornering = vGnss > 3 & abs(yawS) > 5;
if nnz(cornering) < 50, error('Not enough cornering data to find the lateral axis.'); end
coef = [a1(cornering), a2(cornering)] \ (vGnss(cornering) .* deg2rad(yawS(cornering)));
latAxis = coef(1) * e1 + coef(2) * e2;  latAxis = latAxis / norm(latAxis);
notes = {sprintf('  Lateral axis in sensor axes: [%.3f %.3f %.3f]', latAxis)};
end
