function writeSplitsFile(fname, seg, rr, res, prepT, handKey, handVal, openTabs, car, utcOffsetH)
% Write <log>.splits.json (read back by loadSplits) for runs rr (rows of
% seg.runs): run times (logger clock, s), names, split groups, lap lines,
% lap starts, hand lap times, the open tabs, the car's measurements
% (car: a field per row of vehicleItems, [] = none typed) and the clock offset (h).
% res: the analysis (for the clock times shown next to the run times).
% prepT, handKey, handVal: the clock and the hand lap times as the app keeps
% them (handKey = sample where the lap starts). openTabs: from the app.
% Written to a temporary file first, so a failed save leaves the old one as it
% was. Errors if the file can't be written.
R = seg.runs(rr, :);
names = seg.runName(rr);
grp = seg.group(rr);
for q = 1:numel(grp)                    % a group needs two parts to mean anything
    if ~isempty(grp{q}) && nnz(strcmp(grp, grp{q})) < 2
        grp{q} = '';
    end
end
% each run's lap line: two {lat, lon}, or an empty list for none
lines = repmat({{}}, numel(rr), 1);
for q = 1:numel(rr)
    L = seg.runLine(rr(q), :);
    if all(isfinite(L))
        lines{q} = {struct('lat', L(1), 'lon', L(2)), struct('lat', L(3), 'lon', L(4))};
    end
end
runs = struct('start_s', num2cell(R(:, 1)), 'end_s', num2cell(R(:, 2)), ...
    'name', names(:), 'group', grp(:), 'start', cellstr(clockStr(res, R(:, 1))), ...
    'finish', cellstr(clockStr(res, R(:, 2))), 'lapLine', lines);
runs = num2cell(runs);                  % a cell array is always written as a JSON list
if isempty(rr)
    runs = {};
end
hand = {};
if ~isempty(handKey)
    th = prepT(handKey(:));
    keep = false(size(th));
    for q = 1:size(R, 1)
        keep = keep | (th >= R(q, 1) & th <= R(q, 2));
    end
    keep = keep & isfinite(handVal(:));
    if any(keep)
        hand = num2cell(struct('lapStart_s', num2cell(th(keep)), 'hand_s', num2cell(handVal(keep)')));
    end
end
vehicle = {};
if ~isempty(car)
    vehicle = struct();
    items = vehicleItems();
    for q = 1:size(items, 1)
        vehicle.(items{q, 5}) = car.(items{q, 1});             % a blank wheel radius (NaN) is written as null
    end
end
logName = regexprep(fname, '\.splits\.json$', '');
[~, base] = fileparts(logName);
out = struct('log', [base '.mf4'], 'note', ['Written by IMUAnalyser. Times are seconds on the logger clock; ', ...
    'start/finish are for reading only. Delete this file to start again from one run per logged stretch.'], ...
    'runsSetByHand', seg.manual || numel(rr) < size(seg.runs, 1), 'runs', {runs}, ...
    'lapStarts_s', {num2cell(seg.lapStarts(:)')}, 'handLapTimes', {hand}, 'openTabs', {openTabs}, ...
    'vehicle', {vehicle}, 'utcOffset_h', utcOffsetH);
txt = unicode2native(jsonencode(out, 'PrettyPrint', true), 'UTF-8');
part = [fname '.part'];
fid = fopen(part, 'w');
assert(fid > 0, 'can''t open the file for writing');
n = fwrite(fid, txt, 'uint8');
bad = fclose(fid) ~= 0 || n ~= numel(txt);
if ~bad
    [ok, why] = movefile(part, fname, 'f');
end
if bad || ~ok
    if bad
        why = 'the disk may be full';
    end
    delete(part);
    error('%s', why);
end
end
