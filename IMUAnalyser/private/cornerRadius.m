% ---- step 3: radius ---------------------------------------------------------

function R = cornerRadius(v, yawS, P)
% R = v / yaw rate. Only kept while actually cornering (otherwise NaN).
R = v ./ abs(deg2rad(yawS));
cornering = abs(yawS) > P.yawMinRadius & v > P.vMin & R < P.rMax;
R(~cornering) = NaN;
end
