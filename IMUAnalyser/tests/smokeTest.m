function outDir = smokeTest(outDir, appDir, withCroppedMf4)
%SMOKETEST  Click through the whole app on the Bicester log and keep what it writes.
%
%   smokeTest              runs the app in the folder above this one
%   smokeTest(outDir)      puts the results in outDir (default: a new
%                          folder under tempdir, printed at the end)
%   smokeTest(outDir, appDir)   runs another copy of the app, e.g. an older
%                          version checked out somewhere else (see below)
%   smokeTest(outDir, appDir, true)   also does Save as cropped MF4 (off
%                          by default: it is the slowest step)
%
% What it does, on a copy of the Bicester log (so the real log and its
% saved runs are never touched):
%   Overview & runs: Crop (Whole laps, and by dragging), Split (at stops and
%   by click), Add run, Merge, Delete, draw and clear a lap line, draw one
%   for a single run (kept, so it is saved), both zoom
%   sliders, dragging the map, pointing at lap bars, Esc out of a crop.
%   Then: a screenshot of every open tab, Save, Save as session, Save as
%   cropped MF4 (only if asked), and Export.
% Each step is listed in steps.txt as OK (with the number of runs, laps
% and corner passes after it) or ERR (with the error). Everything the app
% wrote (split file, session, cropped MF4, Export folder, screenshots, the
% final analysis in res.mat) goes into outDir.
%
% It catches crashes, not wrong answers: to check a change left the app
% doing exactly what it did, run it on both versions and compare:
%
%   old = fullfile(tempdir, 'IMUAnalyserOld');
%   system(sprintf('git worktree add "%s" HEAD~1', old));   % the version before (any commit)
%   a = smokeTest([], fullfile(old, 'IMUAnalyser'));
%   b = smokeTest();
%   compareSmoke(a, b)                    % SAME / DIFFERENT for each output
%   system(sprintf('git worktree remove "%s"', old));       % afterwards
% (run from a folder inside the repository, e.g. this one). Both versions
% can run in the same MATLAB session: each run clears loaded functions
% first, as a copy of the app run earlier would otherwise linger.
%
% Dialogs are answered by stand-ins in the "stubs" folder, which is on the
% path only while this runs. The app's cache goes to its own folder under
% tempdir and starts empty, so every run reads the log in full (and two
% runs can be compared). The app starts with its default tabs and settings, and
% your remembered tabs and map width are put back afterwards.
% Takes 2-4 minutes; the log copy (260 MB) stays in tempdir between runs.

here = fileparts(mfilename('fullpath'));
if nargin < 2 || isempty(appDir), appDir = fileparts(here); end
if nargin < 3, withCroppedMf4 = false; end
if nargin < 1 || isempty(outDir)
    outDir = fullfile(tempdir, 'IMUAnalyserSmoke', char(datetime('now', 'Format', 'yyyyMMdd_HHmmss')));
end
appDir = char(java.io.File(appDir).getCanonicalPath());
work = fullfile(tempdir, 'IMUAnalyserSmoke');
src = fullfile(here, '..', '..', 'data', 'Bicester motion data', '2026_12_08_Bicester_Motion_Track_Day_Decoded.mf4');
assert(isfile(src), 'The Bicester log is not on this computer: %s', src);
assert(isfile(fullfile(appDir, 'IMUAnalyser.m')), 'No IMUAnalyser.m in %s', appDir);

% ---- a copy of the log, with the test runs next to it ------------------
if ~isfolder(fullfile(work, 'log')), mkdir(fullfile(work, 'log')); end
logFile = fullfile(work, 'log', 'bicester.mf4');
s = dir(src);  d = dir(logFile);
if isempty(d) || d.bytes ~= s.bytes, copyfile(src, logFile); end
copyfile(fullfile(here, '..', 'testData', 'bicester.splits.json'), fullfile(work, 'log', 'bicester.splits.json'));
if ~isfolder(outDir), mkdir(outDir); end

% ---- keep the user's own setup apart, and put it back afterwards --------
global SMOKE_ANSWERS %#ok<GVMIS> read by the dialog stand-ins
oldDir = pwd;  oldEnv = getenv('LOCALAPPDATA');  oldPrefs = [];
if ispref('IMUAnalyser'), oldPrefs = getpref('IMUAnalyser'); end
if ispref('IMUAnalyser'), rmpref('IMUAnalyser'); end       % start from the defaults (same every time)
addpath(fullfile(here, 'stubs'));
appdata = fullfile(work, 'appdata');
if isfolder(appdata), rmdir(appdata, 's'); end            % empty cache: the log is read in full every run
setenv('LOCALAPPDATA', appdata);
before = findall(groot, 'Type', 'figure');
restore = onCleanup(@() putBack(here, oldDir, oldEnv, oldPrefs, before));
fid = fopen(fullfile(outDir, 'steps.txt'), 'w');
closeLog = onCleanup(@() fclose(fid));

answerVehicle(0.222399490367708);       % wheel radius (m): what versions before it was typed worked out (putBack deletes the timer)
cd(appDir);
clear functions                         %#ok<CLFUNC> another copy of the app run earlier in this session must not linger
IMUAnalyser(logFile);
figs = findall(groot, 'Type', 'figure');
fig = figs(arrayfun(@(f) isappdata(f, 'getAnalysis'), figs));
getA = getappdata(fig, 'getAnalysis');
tc = matlab.uitest.TestCase.forInteractiveUse;

% the controls used below, found by what they are rather than by name
sl = findall(fig, 'Type', 'uislider');
sl = sl(arrayfun(@(q) strcmp(q.Orientation, 'vertical') && isscalar(findall(q.Parent, 'Type', 'axes')), sl));
tlZoom = sl(arrayfun(@(q) isequal(q.Limits, [0 1]), sl));          % timeline zoom: 0 to 1
mapZoom = sl(arrayfun(@(q) ~isequal(q.Limits, [0 1]), sl));        % map zoom
tlZoom = tlZoom(1);  mapZoom = mapZoom(1);
axTl = findall(tlZoom.Parent, 'Type', 'axes');  axMap = findall(mapZoom.Parent, 'Type', 'axes');
trees = findall(fig, 'Type', 'uitree');
tree = trees(arrayfun(@(t) ~isempty(t.Children) && isstruct(t.Children(1).NodeData) && ...
    isfield(t.Children(1).NodeData, 'kind') && strcmp(t.Children(1).NodeData.kind, 'log'), trees));
dd = findall(fig, 'Type', 'uidropdown');
splitHow = dd(arrayfun(@(q) isequal(q.ItemsData, {'click', 'stops'}), dd));
tlSpeed = dd(arrayfun(@(q) iscell(q.ItemsData) && ~isempty(q.ItemsData) && strcmp(q.ItemsData{1}, 'laps'), dd));

nErr = 0;  nSteps = 0;  before = [];  after = [];
step('open', @() 0);
step('crop: whole laps', @cropWholeLaps);
step('undo (Ctrl+Z)', @undoCrop);
step('redo', @redoCrop);
step('crop: drag an end', @cropDrag);
step('split: at stops', @splitAtStops);
step('split: by click', @splitByClick);
step('add run', @addRun);
step('merge', @mergeRuns);
step('delete', @() deleteRun(7));
step('lap line', @drawLapLine);
step('clear lap line', @() press('Clear lap line'));
step('lap line, one run', @() drawLapLine(2));
step('timeline zoom slider', @() tc.drag(tlZoom, 0, 0.6));
step('map zoom slider', @() tc.drag(mapZoom, 0, 1.5));
step('drag the map', @() tc.drag(axMap, at(axMap, 0.5, 0.5), at(axMap, 0.6, 0.6)));
step('point at laps (speed)', @pointAtSpeedLaps);
step('point at lap bars', @pointAtLapBars);
step('crop on lap bars, Esc', @cropThenEsc);
step('screenshots', @screenshots);
step('save', @() press('Save'));
step('save as session', @() saveAs(fullfile(outDir, 'session.imusession'), 1));
if withCroppedMf4
    step('save as cropped MF4', @() saveAs(fullfile(outDir, 'cropped.mf4'), 2));
end
if isfile(fullfile(appDir, 'private', 'probeTable.m'))      % (not in versions before the probes)
    step('probes on a plot tab', @probes);
end
if isfile(fullfile(appDir, 'private', 'gnssQuality.m'))     % (not in versions before the channel groups)
    step('tick a channel group', @channelGroup);
end
if isfile(fullfile(appDir, 'private', 'peakPoints.m'))      % (not in versions before max / min)
    step('max / min on a plot tab', @peaks);
    step('hide the left panel', @leftPanel);
end
if isfolder(fullfile(appDir, 'private', 'icons'))           % (not in versions before the top bar)
    step('top bar and tab buttons', @topBar);
    step('processing tab', @processing);
end
step('export', @export);          % last: its message stays open and blocks clicks
copyfile(fullfile(work, 'log', 'bicester.splits.json'), fullfile(outDir, 'saved.splits.json'));
A = getA();  res = A.res;
save(fullfile(outDir, 'res.mat'), 'res');
fprintf('\n%d of %d steps OK. Results in\n  %s\n', nSteps - nErr, nSteps, outDir);

    % ---- the steps ------------------------------------------------------
    function cropWholeLaps()
        before = getA();  before = before.res;
        pick(2);  press('Crop');  press('Whole laps');
        tc.press(axTl, at(axTl, 0.3, 0.5));  press('Apply');
        after = getA();  after = after.res;
    end
    function undoCrop()
        fig.WindowKeyPressFcn(fig, struct('Key', 'z', 'Modifier', {{'control'}}));
        cur = getA();
        assert(isequal(cur.res.laps, before.laps) && isequal(cur.res.runName, before.runName), ...
            'Undo did not give back the runs and laps from before the crop');
    end
    function redoCrop()
        press('Redo');
        cur = getA();
        assert(isequal(cur.res.laps, after.laps), 'Redo did not give back the crop');
    end
    function cropDrag()
        tlSpeed.Value = 'gnss';  tlSpeed.ValueChangedFcn(tlSpeed, []);
        pick(3);  press('Crop');
        tc.drag(axTl, at(axTl, 0.2, 0.5), at(axTl, 0.3, 0.5));  press('Apply');
    end
    function splitAtStops()
        pick(4);  press('Split');
        splitHow.Value = 'stops';  splitHow.ValueChangedFcn(splitHow, []);  press('Apply');
    end
    function splitByClick()
        pick(1);  press('Split');
        splitHow.Value = 'click';  splitHow.ValueChangedFcn(splitHow, []);
        tc.press(axTl, at(axTl, 0.5, 0.5));
        press('Apply');
    end
    function addRun()
        pick([]);  press('Add run');  press('Apply');
    end
    function mergeRuns()
        pick([5 6]);  press('Merge');
    end
    function deleteRun(r)
        pick(r);  press('Delete');
    end
    function drawLapLine(rr)
        % for runs rr (default: none selected = every run)
        if nargin < 1, rr = []; end
        pick(rr);  press('Draw lap line');
        tc.press(axMap, at(axMap, 0.45, 0.5));  tc.press(axMap, at(axMap, 0.55, 0.5));
    end
    function pointAtSpeedLaps()
        tlSpeed.Value = 'gnss';  tlSpeed.ValueChangedFcn(tlSpeed, []);
        pick(2);
        tc.hover(axTl, at(axTl, 0.5, 0.5));  pause(0.5);      % the map waits for the pointer to pause
        oneLap = findall(fig, 'Type', 'uicheckbox', 'Text', 'One lap at a time');
        if ~isempty(oneLap)                                  % (not in versions before it existed)
            oneLap.Value = false;  oneLap.ValueChangedFcn(oneLap, []);
            oneLap.Value = true;   oneLap.ValueChangedFcn(oneLap, []);
            % with Split open it must go on working, or be greyed out
            press('Split');
            others = findall(fig, 'Type', 'uicheckbox', 'Text', 'Other laps');
            assert(~isempty(others) || ~oneLap.Enable, 'One lap at a time looks usable while splitting, but does nothing');
            fig.WindowKeyPressFcn(fig, struct('Key', 'escape', 'Modifier', {{}}));
        end
    end
    function pointAtLapBars()
        tlSpeed.Value = 'laps';  tlSpeed.ValueChangedFcn(tlSpeed, []);
        pick(2);
        tc.hover(axTl, at(axTl, 0.5, 0.5));  pause(0.5);      % the map waits for the pointer to pause
        tc.hover(axTl, at(axTl, 0.6, 0.5));  pause(0.5);
    end
    function cropThenEsc()
        press('Crop');  tc.drag(axTl, at(axTl, 0.05, 0.5), at(axTl, 0.4, 0.5));
        fig.WindowKeyPressFcn(fig, struct('Key', 'escape', 'Modifier', {{}}));
    end
    function screenshots()
        tc.hover(fig, [5 5]);  drawnow;        % pointer off the timeline: no pointer line in the pictures
        tg = findall(fig, 'Type', 'uitabgroup');
        [~, k] = max(arrayfun(@(g) numel(g.Children), tg));  tg = tg(k);      % the main tabs
        for tb = tg.Children'
            tg.SelectedTab = tb;  tg.SelectionChangedFcn(tg, []);  drawnow;
            exportapp(fig, fullfile(outDir, sprintf('tab_%s.png', regexprep(tb.Title, '\W', '_'))));
        end
        tg.SelectedTab = tg.Children(1);  tg.SelectionChangedFcn(tg, []);
    end
    function saveAs(f, kind)
        SMOKE_ANSWERS.put = f;  SMOKE_ANSWERS.putKind = kind;  press('Save as...');
    end
    function export()
        SMOKE_ANSWERS.dir = fullfile(outDir, 'export');  mkdir(SMOKE_ANSWERS.dir);  press('Export...');
    end

    function probes()
        % type, click, drag and remove probes on a new plot of speed against distance
        pick(1);  press('Laps overlaid');  drawnow;
        tg = findall(fig, 'Type', 'uitabgroup');
        [~, k] = max(arrayfun(@(g) numel(g.Children), tg));
        tb = tg(k).SelectedTab;
        dd = findall(tb, 'Type', 'uidropdown');
        lap = dd(arrayfun(@(q) any(strcmp(q.Items, 'Whole run')), dd));
        lap.Value = 0;  lap.ValueChangedFcn(lap, []);
        next = findall(tb, 'Type', 'uibutton', 'Text', char(9654));
        if ~isempty(next)                      % (not in versions before the lap arrows)
            back = findall(tb, 'Type', 'uibutton', 'Text', char(9664));
            run = dd(arrayfun(@(q) any(strcmp(q.Items, 'Follow the session tree')), dd));
            first = run.Value;
            for q = [run.ItemsData{:}]         % a run with several laps
                if q < 1, continue; end
                run.Value = q;  run.ValueChangedFcn(run, []);
                if nnz([lap.ItemsData{:}] > 0) > 2, break; end
            end
            lap.Value = 0;  lap.ValueChangedFcn(lap, []);
            next.ButtonPushedFcn(next, []);  next.ButtonPushedFcn(next, []);  drawnow;
            laps = sort([lap.ItemsData{:}]);
            laps = laps(laps > 0);
            assert(lap.Value == laps(2), 'The next lap arrow did not go to the second lap');
            back.ButtonPushedFcn(back, []);  drawnow;
            assert(lap.Value == laps(1) && ~back.Enable, 'The previous lap arrow did not stop at the first lap');
            run.Value = first;  run.ValueChangedFcn(run, []);
            lap.Value = 0;  lap.ValueChangedFcn(lap, []);
        end
        box = findall(tb, 'Type', 'uicheckbox', 'Text', 'Probe');
        box.Value = true;  box.ValueChangedFcn(box, []);  drawnow;
        ed = findall(tb, 'Type', 'uieditfield');
        ed = ed(arrayfun(@(q) startsWith(q.Placeholder, 'e.g. 25'), ed));
        ax = findall(tb, 'Type', 'axes');
        ed.Value = sprintf('%.1f, %.1f', [0.1 0.3] * ax.XLim(2));  ed.ValueChangedFcn(ed, []);  drawnow;
        tc.press(ax, at(ax, 0.5, 0.5));
        assert(numel(str2num(ed.Value)) == 3, 'A click did not add a probe'); %#ok<ST2NM>
        was = str2num(ed.Value); %#ok<ST2NM>
        tc.drag(ax, [was(3), mean(ax.YLim)], at(ax, 0.8, 0.5));
        now = str2num(ed.Value); %#ok<ST2NM>
        assert(numel(now) == 3 && now(3) > was(3), 'Dragging did not move the probe');
        tc.press(ax, [now(3), mean(ax.YLim)], 'SelectionType', 'alt');
        assert(numel(str2num(ed.Value)) == 2, 'A right click did not remove the probe'); %#ok<ST2NM>
        start = dd(arrayfun(@(q) isequal(q.ItemsData, {'run', 'speed'}), dd));
        kmh = findall(start.Parent, 'Type', 'uinumericeditfield');
        kmh.Value = 30;
        start.Value = 'speed';  start.ValueChangedFcn(start, []);  drawnow;
        ax = findall(tb, 'Type', 'axes');
        assert(startsWith(ax.XLabel.String, 'Distance since 30 km/h'), 'Start at a speed did not take effect');
        tbl = findall(tb, 'Type', 'uitable');
        tbl = tbl(arrayfun(@(q) iscell(q.ColumnName) && ~isempty(q.ColumnName) && startsWith(q.ColumnName{1}, 'Probe'), tbl));
        assert(size(tbl.Data, 1) == 2, 'The table should have a row per probe');
        tg(k).SelectedTab = tg(k).Children(1);  tg(k).SelectionChangedFcn(tg(k), []);
        pick(2);                               % as before this step, so Export can be compared with older versions
    end

    function channelGroup()
        % tick, then untick, a whole group on a new plot, and close the plot
        press('Speed vs time');  drawnow;
        tg = findall(fig, 'Type', 'uitabgroup');
        [~, k] = max(arrayfun(@(g) numel(g.Children), tg));
        tb = tg(k).SelectedTab;
        list = findall(tb, 'Type', 'uicheckboxtree');
        heads = list.Children;
        speed = heads(strcmp({heads.Text}, 'Speed'));
        gnss = heads(strcmp({heads.Text}, 'GNSS quality'));
        list.CheckedNodes = [reshape(list.CheckedNodes, [], 1); gnss; gnss.Children(:)];
        list.CheckedNodesChangedFcn(list, []);  drawnow;
        assert(numel(findall(tb, 'Type', 'axes')) == 4, 'Speed and three GNSS units should give four panels');
        exportapp(fig, fullfile(outDir, 'channel_groups.png'));
        list.CheckedNodes = speed.Children(1);
        list.CheckedNodesChangedFcn(list, []);  drawnow;
        assert(isscalar(findall(tb, 'Type', 'axes')), 'Unticking the group left its panels');
        shut = findall(tb, 'Type', 'uibutton', 'Text', 'Close tab');
        shut.ButtonPushedFcn(shut, []);
        tg(k).SelectedTab = tg(k).Children(1);  tg(k).SelectionChangedFcn(tg(k), []);
        pick(2);
    end

    function peaks()
        % laps overlaid, with max and min: a table row per lap, that follows a zoom
        pick(9);  press('Speed vs time');  drawnow;           % a skidpad run, with several laps
        tg = findall(fig, 'Type', 'uitabgroup');
        [~, k] = max(arrayfun(@(g) numel(g.Children), tg));
        tb = tg(k).SelectedTab;
        dd = findall(tb, 'Type', 'uidropdown');
        lap = dd(arrayfun(@(q) any(strcmp(q.Items, 'Whole run')), dd));
        lap.Value = -2;  lap.ValueChangedFcn(lap, []);
        mark = dd(arrayfun(@(q) isequal(q.ItemsData, {'off', 'max', 'min', 'both'}), dd));
        mark.Value = 'both';  mark.ValueChangedFcn(mark, []);  drawnow;
        tbl = findall(tb, 'Type', 'uitable');
        tbl = tbl(arrayfun(@(q) size(q.Data, 1) > 1, tbl));
        assert(isscalar(tbl), 'No max / min table for overlaid laps');
        exportapp(fig, fullfile(outDir, 'max_min_laps.png'));
        whole = tbl.Data;
        ax = findall(tb, 'Type', 'axes');
        ax(1).XLim = ax(1).XLim(2) * [0.4 0.5];  drawnow;  pause(0.5);
        assert(~isequal(tbl.Data, whole), 'The max / min table did not follow the zoom');
        lap.Value = 0;  lap.ValueChangedFcn(lap, []);  drawnow;
        assert(isempty(tbl.Data), 'One line should have labels, not a table');
        exportapp(fig, fullfile(outDir, 'max_min_run.png'));
        shut = findall(tb, 'Type', 'uibutton', 'Text', 'Close tab');
        shut.ButtonPushedFcn(shut, []);
        tg(k).SelectedTab = tg(k).Children(1);  tg(k).SelectionChangedFcn(tg(k), []);
        pick(2);
    end

    function processing()
        % Each step's graph; a new smoothing window is only used by Analyse, which stays on the tab
        box = findall(fig, 'Type', 'uispinner', 'Tag', 'smoothS');
        if isempty(box), return; end           % (not in versions before the Processing tab)
        tb = ancestor(box, 'uitab');
        tg = tb.Parent;
        tg.SelectedTab = tb;  tg.SelectionChangedFcn(tg, []);  drawnow;
        b = findall(tb, 'Type', 'uibutton');
        b = b(~cellfun(@isempty, regexp({b.Text}, '^[1-7]  ')));
        assert(numel(b) == 7, 'Not 7 steps');
        for q = 1:7
            b(q).ButtonPushedFcn(b(q), []);  drawnow;
        end
        was = getA();
        for val = [0.5 was.P.smoothS]
            box.Value = val;  box.ValueChangedFcn(box, []);  drawnow;
            press('Analyse');  drawnow;
            assert(tg.SelectedTab == tb && getA().P.smoothS == val, 'Analyse did not use the new smoothing window');
        end
        assert(isequaln(getA().res.latG, was.res.latG), 'Going back to the old smoothing gave other results');
        tg.SelectedTab = tg.Children(1);  tg.SelectionChangedFcn(tg, []);
        pick(2);
    end

    function topBar()
        % Settings, Vehicle and Pop out plot; the coloured line follows the tab; the tab's own x closes it
        press('Settings...');  drawnow;
        w = findall(groot, 'Type', 'figure', 'Name', 'IMU Analyser - Settings');
        assert(any(arrayfun(@(q) strcmp(q.Visible, 'on'), w)), 'Settings did not open');
        set(w, 'Visible', 'off');
        v = findall(fig, 'Type', 'uibutton', 'Text', 'Vehicle...');
        if ~isempty(v)                         % (not in versions before the Vehicle window)
            was = getA().P;
            press('Vehicle...');  drawnow;     % answered by answerVehicle: the same values again
            assert(isequaln(getA().P, was), 'The Vehicle window changed values that were not');
        end
        press('Speed vs time');  drawnow;
        tg = findall(fig, 'Type', 'uitabgroup');
        [~, k] = max(arrayfun(@(g) numel(g.Children), tg));
        tg = tg(k);
        tb = tg.SelectedTab;
        n = numel(tg.Children);
        had = findall(groot, 'Type', 'figure');
        press('Pop out plot');  drawnow;
        new = findall(groot, 'Type', 'figure');
        new = new(~arrayfun(@(q) any(arrayfun(@(p) isequal(p, q), had)), new));
        assert(isscalar(new) && ~isempty(findall(new, 'Type', 'line')), 'Pop out plot gave no plot');
        delete(new);
        x = findall(fig, 'Type', 'uibutton', 'Tooltip', 'Close this tab');
        [~, last] = max(arrayfun(@(q) q.Layout.Column(1), x));
        blue = @() arrayfun(@(q) isequal(q.Layout.Row, 1) && isequal(q.BackgroundColor, [0.13 0.55 0.9]), ...
            findall(x(last).Parent, 'Type', 'uilabel'));
        lines = findall(x(last).Parent, 'Type', 'uilabel');
        assert(nnz(blue()) == 1 && isequal(lines(blue()).Layout.Column(end), x(last).Layout.Column), 'The blue line is not on the open tab');
        x(last).ButtonPushedFcn(x(last), []);  drawnow;
        assert(numel(tg.Children) == n - 1 && ~any(tg.Children == tb), 'The x did not close the tab');
        tg.SelectedTab = tg.Children(1);  tg.SelectionChangedFcn(tg, []);
        pick(2);
    end

    function leftPanel()
        % drag the grey bar shut and open, then the same by double-click
        main = fig.Children(arrayfun(@(q) isa(q, 'matlab.ui.container.GridLayout'), fig.Children));
        bar = main.Children(arrayfun(@(q) isa(q, 'matlab.ui.container.Panel'), main.Children));
        w = main.ColumnWidth{1};
        mid = @() bar.Position(1:2) + bar.Position(3:4) / 2;
        tc.drag(fig, mid(), [100 mid() * [0; 1]]);  drawnow;
        assert(main.ColumnWidth{1} == 0, 'Dragging the bar left did not hide the panel');
        b = findall(fig, 'Type', 'uibutton', 'Text', 'Save');
        assert(b(1).Parent.Visible && b(1).Position(3) > 20 && isequal(b(1).Parent.Layout.Column, [1 3]), 'Save went with the left panel');
        exportapp(fig, fullfile(outDir, 'left_hidden.png'));
        tc.drag(fig, mid(), mid() + [100 0]);  drawnow;
        assert(main.ColumnWidth{1} == w, 'Dragging the bar right did not give the old width back');
        pause(1);                              % or the press counts as a double-click with the one before
        tc.press(fig, mid(), 'SelectionType', 'open');  drawnow;
        assert(main.ColumnWidth{1} == 0, 'A double-click did not hide the panel');
        pause(1);
        tc.press(fig, mid(), 'SelectionType', 'open');  drawnow;
        assert(main.ColumnWidth{1} == w, 'A double-click did not bring the panel back');
    end

    % ---- helpers ---------------------------------------------------------
    function step(name, f)
        nSteps = nSteps + 1;
        try
            f();  drawnow;
            R = getA();
            msg = sprintf('%-24s OK   runs %d  laps %d  corners %d', name, numel(R.res.runName), ...
                size(R.res.laps, 1), size(R.res.corners, 1));
        catch err
            nErr = nErr + 1;
            msg = sprintf('%-24s ERR  %s (%s line %d)', name, err.message, err.stack(1).name, err.stack(1).line);
        end
        fprintf(fid, '%s\n', msg);  fprintf('%s\n', msg);
    end
    function press(txt)
        % push the app's button with this text (the first, if several)
        b = findall(fig, 'Type', 'uibutton', 'Text', txt);
        b(1).ButtonPushedFcn(b(1), []);
    end
    function pick(rr)
        % select runs rr in the session tree ([] = nothing selected)
        if isempty(rr), tree.SelectedNodes = [];  tree.SelectionChangedFcn(tree, []);  return; end
        n = findall(tree, 'Type', 'uitreenode');
        n = n(arrayfun(@(q) strcmp(q.NodeData.kind, 'run') && any(ismember(q.NodeData.runs, rr)), n));
        tree.SelectedNodes = n;  tree.SelectionChangedFcn(tree, []);
    end
    function p = at(ax, fx, fy)
        % the point a fraction fx across and fy up the axes
        p = [ax.XLim(1) + fx * diff(ax.XLim), ax.YLim(1) + fy * diff(ax.YLim)];
    end
end

function putBack(here, oldDir, oldEnv, oldPrefs, before)
% Close the app, take the stand-ins off the path, restore folder, cache
% location and the app's preferences (remembered tabs, map width)
t = timerfindall;  if ~isempty(t), stop(t);  delete(t); end
figs = findall(groot, 'Type', 'figure');
delete(figs(~arrayfun(@(f) any(arrayfun(@(b) isequal(b, f), before)), figs)));   % the app and its Settings window
rmpath(fullfile(here, 'stubs'));
cd(oldDir);
setenv('LOCALAPPDATA', oldEnv);
if ispref('IMUAnalyser'), rmpref('IMUAnalyser'); end
if isstruct(oldPrefs)
    f = fieldnames(oldPrefs);
    for k = 1:numel(f), setpref('IMUAnalyser', f{k}, oldPrefs.(f{k})); end
end
clear global SMOKE_ANSWERS
end
