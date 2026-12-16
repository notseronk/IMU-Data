function seg = emptySeg()
% How to cut a log into runs and laps (see imuSegment). manual = false:
% runs are one per logged stretch, and runs/runName are only a record of them.
% lapStarts = times (s) a lap starts at, kept when a run is cropped so its laps are
% cut in the same places as before (see gyroLapEdges).
% hand = hand lap times waiting to be matched to laps: [lap start (s), hand time (s)].
seg = struct('runs', zeros(0, 2), 'runName', {cell(0, 1)}, 'group', {cell(0, 1)}, 'lapLine', [], 'manual', false, ...
    'hand', zeros(0, 2), 'lapStarts', zeros(0, 1));
end
