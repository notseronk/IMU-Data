function [seg, note, tabs, unreadable] = loadSplits(logFile)
% Read <log>.splits.json if there is one (written by writeSplitsFile)
% tabs = the tabs saved with it (see tabsFromJson)
% unreadable = true if there is a file but it can't be read: Save must not
% write over it
seg = emptySeg();
note = '';
tabs = [];
unreadable = false;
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
        seg.runLine = NaN(numel(R), 4);
        if isfield(R, 'lapLine')
            for q = 1:numel(R)
                seg.runLine(q, :) = lineRow(R(q).lapLine);
            end
        end
    end
    seg.manual = isfield(J, 'runsSetByHand') && isequal(J.runsSetByHand, true) && ~isempty(seg.runs);
    if isfield(J, 'lapStarts_s') && isnumeric(J.lapStarts_s)
        seg.lapStarts = J.lapStarts_s(:);
    end
    if isfield(J, 'lapLine') && numel(J.lapLine) == 2
        % written before each run had its own lap line: imuSegment gives it
        % to the runs that cross it
        seg.lapLine = reshape(lineRow(J.lapLine), 2, 2)';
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
    nLine = nnz(isfinite(seg.runLine(:, 1)));
    if nLine > 0
        what{end + 1} = sprintf('lap line (%d runs)', nLine);
    elseif isfield(seg, 'lapLine')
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
    unreadable = true;
    seg = emptySeg();
    tabs = [];
    note = sprintf('Could not read %s (%s): starting from one run per logged stretch', f, err.message);
end
end

function row = lineRow(L)
% A lap line as written to the file (two {lat, lon}, or empty) -> [lat1 lon1 lat2 lon2]
row = NaN(1, 4);
if iscell(L)
    L = [L{:}];
end
if numel(L) == 2 && isstruct(L)
    row = [L(1).lat, L(1).lon, L(2).lat, L(2).lon];
end
end
