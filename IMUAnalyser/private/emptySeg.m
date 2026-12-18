function seg = emptySeg()
% How to cut a log into runs and laps (see imuSegment). manual = false:
% runs are one per logged stretch, and runs/runName are only a record of them.
% lapStarts = times (s) a lap starts at, kept when a run is cropped so its laps are
% cut in the same places as before (see gyroLapEdges).
% hand = hand lap times waiting to be matched to laps: [lap start (s), hand time (s)].
% runLine = each run's lap line, one row [lat1 lon1 lat2 lon2] per run (NaN = none).
seg = struct('runs', zeros(0, 2), 'runName', {cell(0, 1)}, 'group', {cell(0, 1)}, 'runLine', zeros(0, 4), 'manual', false, ...
    'hand', zeros(0, 2), 'lapStarts', zeros(0, 1));
end
