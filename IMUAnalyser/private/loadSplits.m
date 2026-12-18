function [seg, note, tabs] = loadSplits(logFile)
% Read <log>.splits.json if there is one (written by writeSplitsFile)
% tabs = the tabs saved with it (see tabsFromJson)
seg = emptySeg();
note = '';
tabs = [];
f = splitsFile(logFile);
if ~isfile(f), return; end
try
    J = jsondecode(fileread(f, 'Encoding', 'UTF-8'));
    if isfield(J, 'runs') && ~isempty(J.runs)
        R = J.runs;
        if iscell(R)
            R = [R{:}];
        end
        seg.runs = [[R.start_s]', [R.end_s]'];
        seg.runName = cellfun(@char, {R.name}', 'UniformOutput', false);
        seg.group = repmat({''}, numel(R), 1);
        if isfield(R, 'group')
            seg.group = cellfun(@char, {R.group}', 'UniformOutput', false);
        end
    end
    seg.manual = isfield(J, 'runsSetByHand') && isequal(J.runsSetByHand, true) && ~isempty(seg.runs);
    if isfield(J, 'lapStarts_s') && isnumeric(J.lapStarts_s)
        seg.lapStarts = J.lapStarts_s(:);
    end
    if isfield(J, 'lapLine') && numel(J.lapLine) == 2
        L = J.lapLine;
        if iscell(L)
            L = [L{:}];
        end
        seg.lapLine = [[L.lat]', [L.lon]'];
    end
    if isfield(J, 'handLapTimes') && ~isempty(J.handLapTimes)
        Hd = J.handLapTimes;
        if iscell(Hd)
            Hd = [Hd{:}];
        end
        seg.hand = [[Hd.lapStart_s]', [Hd.hand_s]'];
    end
    tabs = tabsFromJson(J);
    what = {};
    if seg.manual
        what{end + 1} = sprintf('%d runs set by hand', size(seg.runs, 1));
    end
    if ~isempty(seg.lapLine)
        what{end + 1} = 'lap line';
    end
    if ~isempty(seg.hand)
        what{end + 1} = sprintf('%d hand lap times', size(seg.hand, 1));
    end
    if isempty(what)
        what = {'run names'};
    end
    note = sprintf('Loaded %s from %s', strjoin(what, ' and '), f);
catch err
    seg = emptySeg();
    tabs = [];
    note = sprintf('Could not read %s (%s): starting from one run per logged stretch', f, err.message);
end
end
