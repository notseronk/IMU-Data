function seg = emptySeg()
% How to cut a log into runs and laps (see imuSegment). manual = false:
% runs are one per logged stretch, and runs/runName are only a record of them.
% hand = hand lap times waiting to be matched to laps: [lap start (s), hand time (s)].
seg = struct('runs', zeros(0, 2), 'runName', {cell(0, 1)}, 'group', {cell(0, 1)}, 'lapLine', [], 'manual', false, ...
    'hand', zeros(0, 2));
end
