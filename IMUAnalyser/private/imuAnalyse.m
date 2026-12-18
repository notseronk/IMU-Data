% IMUAnalyser ===================== 4. ANALYSIS ======================================
% Everything below is plain MATLAB with no UI

function res = imuAnalyse(sig, P, seg)
% The whole analysis in one call. It has two halves:
%   imuPrepare  steps 0-3, the slow part, which doesn't depend on where the
%               runs are (levelling, speed, lateral g, radius, GNSS position)
%   imuSegment  steps 4-6, the fast part: runs, laps, corners, envelope
% The app keeps the output of imuPrepare so editing runs or the lap line
% only re-runs imuSegment. seg = runs set by hand and/or a lap line (see
% imuSegment); leave it out for one run per logged stretch and gyro laps.
if nargin < 3
    seg = [];
end
res = imuSegment(imuPrepare(sig, P), seg, P);
end
