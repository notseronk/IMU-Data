%% 
function IMUAnalyser(mf4File)
%IMUANALYSER  Cornering analysis app for CANedge MF4 logs with the CSG10 IMU.
%
%   IMUAnalyser          opens the app; pick a file with "Open..."
%   IMUAnalyser(file)    opens the app with that MF4 file or .imusession
%
% Works on any DBC-decoded MF4 from the same logger setup (CSG10 IMU/GNSS on
% CAN2, inverters on CAN1). Channel groups are found by CAN ID, so it doesn't
% matter which messages a log contains or in what order they were decoded.
% If a group or signal name can't be found (e.g. a different DBC), fix it in
% the "Channel mapping" table and press Analyse.
%
% Needs MATLAB with the Vehicle Network Toolbox (developed and tested on
% R2026b; older releases haven't been checked).
% (The Navigation Toolbox is no longer needed: roll/pitch correction is built in.)
% Set the three "IMU position ... of CoG" settings to report accelerations
% at the centre of gravity instead of at the IMU (all 0 = no correction).
%
% RUNS AND LAPS. A new log starts as one run per stretch the logger was
% recording (nothing is split at stops), and laps are cut from the gyro
% heading. The session tree on the left (laid out like
% MATLAB's Tire Manager) lists the runs: select one or several and every
% tab shows just those. In the Overview & runs tab, Crop, Split and Add
% run open a preview you adjust before pressing Apply; Merge and Delete
% act on the selection. Split with "Keep original" keeps the whole run as
% a group in the tree. You can also draw a start/finish "lap line" on the
% GNSS map so laps are cut where the car crosses it; each run has its own
% (it is drawn for the selected runs, or for every run).
%
% SAVING. Edits are not saved until you press Save (Ctrl+S); the title bar
% shows * until then, and closing or opening another file offers to save.
% For an MF4, Save writes <log name>.splits.json next to it, loaded with
% the log next time. Save as... offers:
%   - a session file (.imusession): runs, names, lap line, hand times,
%     settings and the analysed data. Opens in seconds exactly as left,
%     even without the MF4 (which is only needed to re-analyse).
%   - a cropped MF4 (analyser channels only, or every channel group): only
%     the runs, with their own .splits.json. Opening it re-analyses, so a
%     few numbers can differ very slightly from the full log.
%
% -------------------------------------------------------------------------
% HOW THE CODE IS ORGANISED
% This file (read it top to bottom):
%   1. CONFIGURATION   which CAN messages and signals are used; default settings;
%                      the app state S (log, analysis, selection), fields commented
%   2. USER INTERFACE  builds the window: left panel + one tab per plot/table.
%                      Ends with the Overview & runs tab's state (tool,
%                      tlState, mapState, lineDraw) and the undo history
%                      (editHist), every field commented.
%   3. CALLBACKS       what happens when a button, dropdown or table is used,
%                      in 19 numbered parts (contents list at its start)
% The "private" folder next to it, one function per file (MATLAB finds
% them automatically for this app):
%   4. ANALYSIS        imuAnalyse, imuPrepare, imuSegment and one function per step.
%                      No UI code - every calculation in the app is here.
%   5. TABLES          turn the analysis results into the tables in the app
%   6. PLOTS           one function per plot
%   7. FILES           reading the MF4 (detectGroups, readRole), the split file
%                      (loadSplits, writeSplitsFile), cropped MF4 and Export
%                      spreadsheet (writeCroppedMf4, writeResultsXlsx)
%   8. HELPERS         small maths utilities
%
% DATA FLOW
%   MF4 file --detectGroups--> which channel group holds which signal
%            --readRole------> sig.<role>.t (time, s) and sig.<role>.d (data)
%            --imuPrepare----> prep (levelled, per-sample signals; slow, run once)
%            --imuSegment----> res (runs, laps, corners; fast, re-run after
%                              every edit in the Overview & runs tab; every field is
%                              described at the end of imuSegment)
%            --tables/plots--> what you see in the app
%
% LAP AND CORNER MATRICES
%   res.laps has one row per lap and res.corners one row per corner pass.
%   Their columns are named in columnIndex(), so code reads e.g.
%   C(:, CRN.radius) instead of C(:, 4).
% -------------------------------------------------------------------------

%% ===================== 1. CONFIGURATION =================================

% Channel roles: name shown in the app, CAN ID, signal names, required?
% Signal names: alternative naming schemes separated by '|' (2026 DBC | 2025
% decode). Matching ignores case, spaces, underscores and a trailing unit in
% brackets, e.g. "Gyro X (deg/s)" matches "Gyro X".
ROLES = {
    'GNSS speed',     hex2dec('D2'),  'ground_speed | Ground Speed',                                              true
    'GNSS UTC time',  hex2dec('D3'),  'utc_hours, utc_minutes, utc_seconds | UTC Hours, UTC Minutes, UTC Seconds', false
    'Accelerometer',  hex2dec('D4'),  'acceleration_x, acceleration_y, acceleration_z | Accel X, Accel Y, Accel Z', true
    'Gyroscope',      hex2dec('D5'),  'gyroscope_x, gyroscope_y, gyroscope_z | Gyro X, Gyro Y, Gyro Z',            true
    'Inverter left',  hex2dec('1B0'), 'speed_rpm | Left Speed',                                                  false
    'Inverter right', hex2dec('1B1'), 'speed_rpm | Right Speed',                                                 false
    'GNSS position',  hex2dec('D1'),  'latitude, longitude | Latitude, Longitude',                               false
    'Driver inputs',  hex2dec('1B9'), 'app, brake, steering | APP, Brake, Steering',                               false
    'GNSS satellites', hex2dec('D3'), 'satellites | Sats',                                                        false
    'GNSS accuracy',  hex2dec('D3'),  'hacc',                                                                     false
    'GNSS PDOP',      hex2dec('D3'),  'pdop',                                                                     false
    };
% Field name each role is stored under in "sig" (same order as ROLES)
ROLE_FIELDS = {'spd', 'utc', 'acc', 'gyr', 'invL', 'invR', 'pos', 'drv', 'sats', 'hacc', 'pdop'};

% Settings shown in the editable Settings table. The key is the field name
% used in the analysis (P.<key>).
SETTINGS = {
    % key               label                                         value  unit
    'yawMinCorner',     'Yaw rate that defines a corner',              12,   'deg/s'
    'cornerMinS',       'Min corner duration',                         0.5,  's'
    'cornerMinG',       'Min corner peak lateral g',                   0.3,  'g'
    'hairpinMin',       'Hairpin radius from',                         3,    'm'
    'hairpinMax',       'Hairpin radius to',                           5,    'm'
    'lapCloseMax',      'Lap must close within (at least)',            5,    'm'
    'lapClosePct',      'Lap must close within (% of lap length)',     4,    '%'
    'lapLenPct',        'Lap line laps: length within (% of median)',  10,   '%'
    'lapMinS',          'Lap line: shortest lap',                      4,    's'
    'skidYaw',          'Skidpad: yaw rate that counts as circling',   15,   'deg/s'
    'skidTurns',        'Skidpad: circles in a row, each way',         1.5,  '-'
    'cornerMatchFrac',  'Corner match tolerance (fraction of lap)',    0.08, '-'
    'gnssSpeedScale',   'GNSS speed to m/s (NaN = auto)',              NaN,  'x'
    'utcOffsetH',       'Clock offset from UTC (1 in BST)',            0,    'h'
    };

% The settings of the processing steps, typed on the Processing tab (not in the Settings table):
% field of P, name, default, unit, step of its arrows
PROCESSING = {
    'gyroBiasWinMin',   'Gyro drift window',                           30,   'min',    5
    'smoothS',          'Smoothing window',                            0.3,  's',      0.05
    'yawMinRadius',     'Min yaw rate for radius',                     8,    'deg/s',  1
    'vMin',             'Min speed for radius',                        2,    'm/s',    0.5
    'rMax',             'Max radius kept',                             60,   'm',      5
    };
% The steps shown there: key, name, one-line description, what it is used for
% (tooltip), signals its graph can show (key and name)
STEPS = {
    'gnss',    '1  Clean GNSS speed',     'Removes false jumps in speed', ...
        'Used for GNSS speed, finding when the car is parked, and finding which way is sideways. Always on.',  {'v', 'GNSS speed'}
    'level',   '2  Level the IMU',        'Finds which way is up, so gravity isn''t read as cornering', ...
        'Used for every g value and yaw rate. Always on.',                                                     {'', ''}
    'drift',   '3  Correct gyro drift',   'Keeps yaw rate at zero when the car isn''t turning', ...
        'Used for yaw rate, and so for corner radius and where laps are cut. Minutes either side to measure it over; 0 = off.',  {'yaw', 'Yaw rate'}
    'speed',   '4  Wheel or GNSS speed',  'For radius, apex speed and lap length (not lap time)', ...
        'Wheel speed reads high if the wheels spin; GNSS reads low in tight hairpins. The two are never mixed.',  {'v', 'Speed'}
    'att',     '5  Correct body roll',    'Removes gravity from g when the car rolls or pitches', ...
        'Used for lateral and longitudinal g.',                                                                {'lat', 'Lateral g'; 'lon', 'Longitudinal g'}
    'smooth',  '6  Smooth',               'Averages out vibration in g and yaw rate', ...
        'Used for lateral and longitudinal g, and for the yaw rate that finds corners and their radius. 0 = off.',  {'lat', 'Lateral g'; 'lon', 'Longitudinal g'; 'yaw', 'Yaw rate'}
    'radius',  '7  Limit corner radius',  'Ignores radius when nearly straight or stopped', ...
        'Used for Lat g vs radius, the grip envelope and the radius of each corner. Lowest yaw rate, lowest speed, largest radius.',  {'r', 'Corner radius'}
    };

[LAP, CRN] = columnIndex();   % column names for res.laps / res.corners

VEHICLE = vehicleItems();     % the car's measurements, typed in the Vehicle window (not in the Settings table)

% App state, shared by all the callbacks below
S = struct( ...
    'file',      '', ...                  % path of the MF4 (for a session: the MF4 it came from)
    'session',   '', ...                  % path of the open .imusession file ('' = an MF4 was opened)
    'dirty',     false, ...               % unsaved edits (shown as * in the title bar)
    'ds',        [], ...                  % mdfDatastore for that file
    'groupList', {{}}, ...                % text list of channel groups (Log tab)
    'cache',     containers.Map(), ...    % signals already read, so re-analysing is fast
    'prep',      [], ...                  % output of imuPrepare (the slow half of the analysis)
    'seg',       emptySeg(), ...          % runs / names / groups / lap line (see emptySeg)
    'sel',       zeros(1, 0), ...         % runs selected in the session tree (empty = all)
    'splitNote', '', ...                  % where the runs and lap line came from (Log tab)
    'badSplits', false, ...               % the log's saved runs could not be read (Save keeps that file)
    'car',       cell2struct(VEHICLE(:, 3), VEHICLE(:, 1)), ...   % the car's measurements for the next analysis (see vehicleItems)
    'carKnown',  false, ...               % they were typed for this log, or saved with it (Save writes them)
    'carAsked',  false, ...               % the Vehicle window has been shown for this log
    'carNew',    false, ...               % typed, not analysed with yet
    'clock',     0, ...                   % clock offset (h) kept with this log
    'dropNote',  '', ...                  % runs the last analysis had to drop, for the message line
    'ownSettings', {{}}, ...              % settings before a session was opened (with its own): back with the next MF4
    'oldData',   false, ...               % prep is from an older version's session, with missing readings filled in
    'res',       [], ...                  % analysis results (see imuAnalyse)
    'view',      [], ...                  % res cut down to the selected runs (what the tabs show)
    'resVer',    0, ...                   % counts re-analyses (the editor's map redraws fully when it changes)
    'viewKeys',  {{}}, ...                % recent selections and their views (makeView), so
    'viewVals',  {{}}, ...                %   clicking back to a selection is instant
    'stale',     [], ...                  % tabs that still need redrawing for the current selection
    'handKey',   zeros(1, 0), ...         % hand-timed lap times typed into the Lap times table:
    'handVal',   zeros(1, 0), ...         %   key = sample index where the lap starts, value = time (s)
    'selGroup',  '', ...                  % split group selected as a whole in the tree ('' = none)
    'P',         [], ...                  % settings used for the last analysis
    'cValid',    []);                     % true for corner passes on a valid lap

%% ===================== 2. USER INTERFACE ================================
% Layout: a row of buttons across the top, then [ left panel | drag bar | tabs ]
fig = uifigure('Name', 'IMU Analyser', 'Position', fitToScreen([60 60 1450 860]));
main = uigridlayout(fig, [2 3]);
main.RowHeight = {32, '1x'};  main.RowSpacing = 4;  main.Padding = [6 6 6 6];
main.ColumnWidth = {min(420, round(0.3 * fig.Position(3))), 8, '1x'};     % narrower left panel on a small screen
main.ColumnSpacing = 2;

% ---- top bar: file, analysis and plot buttons, name of the open log ----
% Outside the left panel, so they stay when it is hidden
topBar = uigridlayout(main, [1 11]);  topBar.Layout.Row = 1;  topBar.Layout.Column = [1 3];
topBar.ColumnWidth = {'fit', 'fit', 'fit', 1, 'fit', 'fit', 'fit', 1, 'fit', 'fit', '1x'};
topBar.Padding = [0 2 0 2];  topBar.ColumnSpacing = 6;
icon = @(name) fullfile(fileparts(mfilename('fullpath')), 'private', 'icons', [name '.svg']);
uibutton(topBar, 'Text', 'Open...', 'Icon', icon('open'), 'ButtonPushedFcn', @(~, ~) onBrowse(), ...
    'Tooltip', 'Open a DBC-decoded MF4 log or a saved .imusession');
saveBtn = uibutton(topBar, 'Text', 'Save', 'Icon', icon('save'), 'Enable', 'off', 'ButtonPushedFcn', @(~, ~) onSave(), 'Tooltip', ...
    ['Save the runs, splits, names, lap line and open tabs (Ctrl+S): into the open session file, or for an MF4 ', ...
    'into <log>.splits.json next to it, which is loaded with the log next time']);
saveAsBtn = uibutton(topBar, 'Text', 'Save as...', 'Icon', icon('saveas'), 'Enable', 'off', 'ButtonPushedFcn', @(~, ~) onSaveAs(), 'Tooltip', ...
    ['Save as a session file (.imusession: opens in seconds, as you left it) or as a cropped MF4 ', ...
    '(only the runs, plus its own split file)']);
uilabel(topBar, 'Text', '', 'BackgroundColor', [0.55 0.55 0.55]);       % a line between the groups
analyseBtn = uibutton(topBar, 'Text', 'Analyse', 'Icon', icon('analyse'), 'Enable', 'off', ...
    'Tooltip', 'Analyse the log again with the current settings', 'ButtonPushedFcn', @(~, ~) onAnalyse());
uibutton(topBar, 'Text', 'Settings...', 'Icon', icon('settings'), 'Tooltip', 'Channel mapping and analysis settings', ...
    'ButtonPushedFcn', @(~, ~) showSettings());
carBtn = uibutton(topBar, 'Text', 'Vehicle...', 'Icon', icon('vehicle'), 'Enable', 'off', 'Tooltip', ...
    'Wheel radius, gearbox ratio and IMU position for this log', 'ButtonPushedFcn', @(~, ~) onVehicle());
uilabel(topBar, 'Text', '', 'BackgroundColor', [0.55 0.55 0.55]);
popBtn = uibutton(topBar, 'Text', 'Pop out plot', 'Icon', icon('popout'), 'Enable', 'off', 'Tooltip', ...
    'Open the plot on the current tab in its own resizable figure window', 'ButtonPushedFcn', @(~, ~) onPopOut());
exportBtn = uibutton(topBar, 'Text', 'Export...', 'Icon', icon('export'), 'Enable', 'off', 'Tooltip', ...
    'Save the plots on the open tabs as pictures, and the results as a spreadsheet', 'ButtonPushedFcn', @(~, ~) onExport());
fileLbl = uilabel(topBar, 'Text', 'No log open', 'HorizontalAlignment', 'right', 'FontColor', [0.5 0.5 0.5]);

% ---- left panel: session tree ------------------------------------------
% Like MATLAB's Tire Manager: the tree lists the log and its runs, and
% whatever is selected in it is what every tab shows and what the run
% tools (Crop, Split, Merge, Delete) act on.
left = uigridlayout(main, [3 1]);
left.Layout.Row = 2;  left.Layout.Column = 1;
mainSplit = uipanel(main, 'BackgroundColor', [0.55 0.55 0.55], 'BorderType', 'none');   % drag bar
mainSplit.Layout.Row = 2;  mainSplit.Layout.Column = 2;
mainSplit.Tooltip = 'Drag to resize the left panel; double-click to hide it or bring it back';
leftWidth = main.ColumnWidth{1};                              % the left panel's width when it is not hidden
left.RowHeight = {22, '1x', 34};
left.Padding = [6 6 6 6];
uilabel(left, 'Text', 'Session (select runs; Ctrl/Shift-click for several)', 'FontWeight', 'bold');
tree = uitree(left, 'Multiselect', 'on', 'SelectionChangedFcn', @(~, ~) onTreeSelect());
statusLbl = uilabel(left, 'Text', '', 'WordWrap', 'on');

% ---- Settings window: channel mapping + analysis settings ---------------
% Built once and hidden; closing it only hides it, so its tables keep
% their values (getSettings and onAnalyse read them).
setFig = uifigure('Name', 'IMU Analyser - Settings', 'Position', fitToScreen([120 120 560 660]), 'Visible', 'off', ...
    'CloseRequestFcn', @(src, ~) set(src, 'Visible', 'off'));
sg = uigridlayout(setFig, [6 1]);
sg.RowHeight = {22, 200, 22, '1x', 34, 20};
uilabel(sg, 'Text', 'Channel mapping (found by CAN ID - edit Group / Signals if needed)', 'FontWeight', 'bold');
mapTable = uitable(sg, 'ColumnName', {'Role', 'CAN ID', 'Group', 'Signals', 'Status'}, ...
    'ColumnEditable', [false false true true false], ...
    'RowName', {}, 'Data', initialMapData(ROLES));
uilabel(sg, 'Text', 'Analysis settings', 'FontWeight', 'bold');
setTable = uitable(sg, 'ColumnName', {'Setting', 'Value', 'Unit'}, ...
    'ColumnEditable', [false true false], 'RowName', {}, ...
    'Data', SETTINGS(:, 2:4));
setBtns = uigridlayout(sg, [1 4]);  setBtns.Padding = [0 0 0 0];  setBtns.ColumnWidth = {110, '1x', 120, 120};
uibutton(setBtns, 'Text', 'Clear cache', 'ButtonPushedFcn', @(~, ~) onClearCache(), 'Tooltip', ...
    ['Delete the prepared data cached on this computer (rebuilt automatically the next time each log is opened). ', ...
    'Folder: ' prepCacheDir()]);
uilabel(setBtns, 'Text', '');
uibutton(setBtns, 'Text', 'Reset settings', 'ButtonPushedFcn', @(~, ~) set(setTable, 'Data', SETTINGS(:, 2:4)));
uibutton(setBtns, 'Text', 'Analyse', 'FontWeight', 'bold', 'ButtonPushedFcn', @(~, ~) onAnalyse());
uilabel(sg, 'Text', 'Changes take effect when you press Analyse. Speed, smoothing and other steps: Processing tab.', 'FontColor', [0.5 0.5 0.5]);

% ---- right side: one tab per view ---------------------------------------
% Overview & runs, Processing and Log are always open; the others are opened from the
% "+" tab (see VIEWS below) and closed by right-clicking them.
% MATLAB's own tab headers can't hold a close button, so tabBar (buttons, see
% drawTabBar) covers them: it shares the top row with the tab group.
right = uigridlayout(main, [2 1]);  right.Layout.Row = 2;  right.Layout.Column = 3;
right.RowHeight = {30, '1x'};  right.RowSpacing = 0;  right.Padding = [0 0 0 0];
tabs = uitabgroup(right, 'AutoResizeChildren', 'off');  tabs.Layout.Row = [1 2];
tabBar = uigridlayout(right, [2 1], 'Scrollable', 'on');  tabBar.Layout.Row = 1;
tabBar.RowHeight = {3, '1x'};  tabBar.RowSpacing = 0;            % a coloured line, then the names
tabBar.Padding = [0 2 0 0];  tabBar.ColumnSpacing = 0;
bar = struct('tabs', [], 'btn', gobjects(0), 'x', gobjects(0), 'line', gobjects(0), 'on', []);
% "+" comes first, so a tab it opens is simply added at the end. Don't
% reorder tabs (tabs.Children = ..., or taking one out and putting it back
% to move it): with a tab just created, MATLAB (R2026b) can hang.
tabNew      = uitab(tabs, 'Title', '+');
tabRuns     = uitab(tabs, 'Title', 'Overview & runs');
tabProc     = uitab(tabs, 'Title', 'Processing');
tabLog      = uitab(tabs, 'Title', 'Log');
FIXED_TABS = 4;                                                   % these four can't be closed
tabTrack    = uitab(tabs, 'Title', 'Track map');
tabGvsR     = uitab(tabs, 'Title', 'Lat g vs radius');
tabApex     = uitab(tabs, 'Title', 'Apex speed');
tabGG       = uitab(tabs, 'Title', 'g-g & roll');
tabLaps     = uitab(tabs, 'Title', 'Lap times');
tabCorners  = uitab(tabs, 'Title', 'Corners');
% Plot tabs: made by the user, any number of them (see addPlotTab). One
% element per tab: cfg = what it shows (see plotTabCfg), h = its controls,
% tl / axs = what is drawn, view = key and full x range of the last drawing,
% probe = its probes as drawn (see showProbes): C curves they read, h lines,
% cursor line under the pointer, drag = the probe being dragged (0 = none).
% peak = its max / min marks as drawn (see showPeaks): K the lines at every
% sample, h the marks and their values.
plotTabs = struct('tab', {}, 'cfg', {}, 'h', {}, 'tl', {}, 'axs', {}, 'view', {}, 'probe', {}, 'peak', {});
NO_PROBES = struct('C', [], 'h', gobjects(0), 'cursor', gobjects(0), 'drag', 0);
NO_PEAKS = struct('K', [], 'h', gobjects(0));

% Lat g vs radius, Apex speed: one plot each
g = uigridlayout(tabGvsR, [1 1]);      axGR   = uiaxes(g);
g = uigridlayout(tabApex, [1 1]);      axApex = uiaxes(g);

% Track map: run + lap pickers above the plot
g = uigridlayout(tabTrack, [2 1]);  g.RowHeight = {30, '1x'};
trackBar = uigridlayout(g, [1 8]);  trackBar.ColumnWidth = {40, 160, 40, 220, 75, 230, 110, '1x'};  trackBar.Padding = [0 0 0 0];
uilabel(trackBar, 'Text', 'Run:');
runDrop = uidropdown(trackBar, 'Items', {'-'}, 'ValueChangedFcn', @(~, ~) onRunPicked());
uilabel(trackBar, 'Text', 'Lap:');
lapDrop = uidropdown(trackBar, 'Items', {'-'}, 'ValueChangedFcn', @(~, ~) drawTrack());
uilabel(trackBar, 'Text', 'Colour by:', 'HorizontalAlignment', 'right');
colDrop = uidropdown(trackBar, 'Items', {'Lateral g (absolute)'}, 'ItemsData', {'latAbs'}, ...
    'ValueChangedFcn', @(~, ~) drawTrack(), 'Tooltip', 'What the colour of the track line shows');
turnChk = uicheckbox(trackBar, 'Text', 'Turn markers', 'Value', true, 'ValueChangedFcn', @(~, ~) onTurnMarkers(), ...
    'Tooltip', 'Show the corner apexes (cyan dots) and the named corners (rings and labels)');
uilabel(trackBar, 'Text', ['Drawn from GNSS position. One lap: grey = valid laps 3 either side. ', ...
    'Green = start, cyan dots = corner apexes, rings = named corners.'], 'FontColor', [0.4 0.4 0.4]);
axTrack = uiaxes(g);

% Lap times: [ plot | drag bar | table with a column to type hand times ]
lapGrid = uigridlayout(tabLaps, [1 3]);  lapGrid.ColumnWidth = {'1x', 8, 520};  lapGrid.ColumnSpacing = 2;
axLaps = uiaxes(lapGrid);
lapSplit = uipanel(lapGrid, 'BackgroundColor', [0.55 0.55 0.55], 'BorderType', 'none');
lapTable = uitable(lapGrid, 'RowName', {}, 'CellEditCallback', @onHandEdit);

% Overview & runs: preview of the selected runs, and the run tools.
%   [ tools: Crop Split Add Merge Delete [Keep original] | Undo Redo | Lap line ... ]
%   [ tool panel: changes with the tool (name / crop range / split points) ]
%   [ preview: speed vs time  |  GNSS map  (each with a row of options above) ]
%   [ hint for the current tool                                           ]
% A tool (Crop, Split, Add run) only previews until you press Apply.
g = uigridlayout(tabRuns, [4 1]);  g.RowHeight = {30, 30, '1x', 20};  g.RowSpacing = 4;
edBar = uigridlayout(g, [1 13]);  edBar.Padding = [0 0 0 0];  edBar.ColumnSpacing = 6;
edBar.ColumnWidth = {60, 60, 70, 60, 60, 110, 12, 55, 55, 12, 95, 95, '1x'};
cropBtn = uibutton(edBar, 'Text', 'Crop', 'ButtonPushedFcn', @(~, ~) startTool('crop'), ...
    'Tooltip', 'Trim the selected run: drag its start/end on the preview or type them, then Apply');
splitBtn = uibutton(edBar, 'Text', 'Split', 'ButtonPushedFcn', @(~, ~) startTool('split'), ...
    'Tooltip', 'Split the selected run in two or more: click split points on the preview, or split at stops, then Apply');
addBtn = uibutton(edBar, 'Text', 'Add run', 'ButtonPushedFcn', @(~, ~) startTool('add'), ...
    'Tooltip', 'Make a new run from parked/unused time: drag its start/end on the preview, then Apply');
mergeBtn = uibutton(edBar, 'Text', 'Merge', 'ButtonPushedFcn', @(~, ~) onMergeRuns(), ...
    'Tooltip', 'Join the selected runs into one');
delBtn = uibutton(edBar, 'Text', 'Delete', 'ButtonPushedFcn', @(~, ~) onDeleteRuns(), ...
    'Tooltip', 'Delete the selected runs (their time counts as parked)');
keepChk = uicheckbox(edBar, 'Text', 'Keep original', 'Value', true, 'Tooltip', ...
    ['Split: keep the original run as a group in the tree (select the group to see it whole). ', ...
    'Off: the pieces replace it. Greyed out if the run is already part of a group: its pieces stay in that group.']);
uilabel(edBar, 'Text', '|', 'HorizontalAlignment', 'center', 'FontColor', [0.6 0.6 0.6]);
undoBtn = uibutton(edBar, 'Text', 'Undo', 'Enable', 'off', 'ButtonPushedFcn', @(~, ~) onUndo(), ...
    'Tooltip', 'Undo the last edit to the runs, names, lap line or hand lap times (Ctrl+Z)');
redoBtn = uibutton(edBar, 'Text', 'Redo', 'Enable', 'off', 'ButtonPushedFcn', @(~, ~) onRedo(), ...
    'Tooltip', 'Redo the edit just undone (Ctrl+Y)');
uilabel(edBar, 'Text', '|', 'HorizontalAlignment', 'center', 'FontColor', [0.6 0.6 0.6]);
LINE_TIP = ['Click two points on the map, one each side of the track. Laps of the selected runs (all runs if the whole ', ...
    'session is selected) are then cut where the car crosses the line; each run keeps its own line.'];
lineBtn = uibutton(edBar, 'Text', 'Draw lap line', 'ButtonPushedFcn', @(~, ~) onLineButton(), 'Tooltip', LINE_TIP);
clearLineBtn = uibutton(edBar, 'Text', 'Clear lap line', 'ButtonPushedFcn', @(~, ~) onClearLine(), ...
    'Tooltip', 'Remove the lap line of the selected runs (all runs if the whole session is selected): laps from the gyro heading again');
edMsg = uilabel(edBar, 'Text', '', 'FontColor', [0.2 0.45 0.2]);

% tool panel: three versions in the same place, one visible at a time
toolCell = uigridlayout(g, [1 1]);  toolCell.Padding = [0 0 0 0];
%   idle: name of the selected run + summary of the selection
idleRow = uigridlayout(toolCell, [1 4]);  idleRow.Padding = [0 0 0 0];  idleRow.ColumnSpacing = 6;
idleRow.Layout.Row = 1;  idleRow.Layout.Column = 1;
idleRow.ColumnWidth = {45, 190, 14, '1x'};
uilabel(idleRow, 'Text', 'Name', 'FontWeight', 'bold');
selName = uieditfield(idleRow, 'text', 'Enable', 'off', 'ValueChangedFcn', @(src, ~) onRename(src.Value));
uilabel(idleRow, 'Text', '');
selInfo = uilabel(idleRow, 'Text', '', 'FontColor', [0.4 0.4 0.4]);
%   crop / add run: start and end
cropRow = uigridlayout(toolCell, [1 10]);  cropRow.Padding = [0 0 0 0];  cropRow.ColumnSpacing = 6;
cropRow.Layout.Row = 1;  cropRow.Layout.Column = 1;
cropRow.ColumnWidth = {110, 34, 75, 28, 75, 110, 85, 60, 60, '1x'};
cropTitle = uilabel(cropRow, 'Text', '', 'FontWeight', 'bold');
uilabel(cropRow, 'Text', 'Start', 'HorizontalAlignment', 'right');
cropStart = uieditfield(cropRow, 'text', 'ValueChangedFcn', @(src, ~) onToolField(1, src.Value));
uilabel(cropRow, 'Text', 'End', 'HorizontalAlignment', 'right');
cropEnd = uieditfield(cropRow, 'text', 'ValueChangedFcn', @(src, ~) onToolField(2, src.Value));
uibutton(cropRow, 'Text', 'Trim to driving', 'ButtonPushedFcn', @(~, ~) onAutoEnds('driving'), 'Tooltip', ...
    'Move the ends in to where the car first moves off and finally stops');
lapEndsBtn = uibutton(cropRow, 'Text', 'Whole laps', 'ButtonPushedFcn', @(~, ~) onAutoEnds('laps'), 'Tooltip', ...
    'Move the ends in to the start of the first valid lap and the end of the last');
uibutton(cropRow, 'Text', 'Apply', 'FontWeight', 'bold', 'ButtonPushedFcn', @(~, ~) applyTool());
uibutton(cropRow, 'Text', 'Cancel', 'ButtonPushedFcn', @(~, ~) endTool(''));
cropInfo = uilabel(cropRow, 'Text', '', 'FontColor', [0.4 0.4 0.4]);
%   split: how, and where
splitRow = uigridlayout(toolCell, [1 8]);  splitRow.Padding = [0 0 0 0];  splitRow.ColumnSpacing = 6;
splitRow.Layout.Row = 1;  splitRow.Layout.Column = 1;
splitRow.ColumnWidth = {170, 190, 45, 20, 70, 70, 14, '1x'};
splitTitle = uilabel(splitRow, 'Text', '', 'FontWeight', 'bold');
splitHow = uidropdown(splitRow, 'Items', {'At points I click', 'At stops longer than'}, ...
    'ItemsData', {'click', 'stops'}, 'ValueChangedFcn', @(~, ~) onSplitHow());
splitGap = uieditfield(splitRow, 'numeric', 'Enable', 'off', 'Value', 20, 'Limits', [1 3600], 'ValueChangedFcn', @(~, ~) onSplitHow());
uilabel(splitRow, 'Text', 's');
uibutton(splitRow, 'Text', 'Apply', 'FontWeight', 'bold', 'ButtonPushedFcn', @(~, ~) applyTool());
uibutton(splitRow, 'Text', 'Cancel', 'ButtonPushedFcn', @(~, ~) endTool(''));
uilabel(splitRow, 'Text', '');
splitInfo = uilabel(splitRow, 'Text', '', 'FontColor', [0.4 0.4 0.4]);
cropRow.Visible = 'off';  splitRow.Visible = 'off';

edPlots = uigridlayout(g, [1 3]);  edPlots.Padding = [0 0 0 0];  edPlots.ColumnSpacing = 2;
setMapShare(getpref('IMUAnalyser', 'mapShare', 0.5));     % the map's part of the width, as last dragged
% timeline with a scroll bar under it (moves along the log when zoomed in)
% (above it: what it shows, and Whole log; like the check boxes above the map)
tlCell = uigridlayout(edPlots, [3 2]);  tlCell.RowHeight = {22, '1x', 24};  tlCell.ColumnWidth = {'1x', 24};  tlCell.ColumnSpacing = 2;  tlCell.Padding = [0 0 0 0];  tlCell.RowSpacing = 2;
tlBar = uigridlayout(tlCell, [1 3]);  tlBar.Padding = [0 0 0 0];  tlBar.ColumnWidth = {'fit', 130, 'fit'};  tlBar.ColumnSpacing = 6;
tlBar.Layout.Row = 1;  tlBar.Layout.Column = 1;
uilabel(tlBar, 'Text', 'Show');
tlSpeed = uidropdown(tlBar, 'Items', {'Lap times', 'GNSS speed', 'Inverter speed', 'Both speeds'}, ...
    'ItemsData', {'laps', 'gnss', 'inv', 'both'}, 'Value', 'laps', 'ValueChangedFcn', @(~, ~) onTimelineView(), ...
    'Tooltip', ['Lap times: one bar per lap of the selected runs, one lap at a time on the map ', ...
    '(runs without laps show GNSS speed). Or the speed: GNSS ground speed, or inverter (rear wheel) speed. ', ...
    'Wheel speed reads high under wheelspin and low under locking.']);
uibutton(tlBar, 'Text', 'Whole log', 'ButtonPushedFcn', @(~, ~) zoomTimeline([]), 'Tooltip', 'Zoom the timeline out to the whole log');
axTl = uiaxes(tlCell);
axTl.Layout.Row = 2;  axTl.Layout.Column = 1;
% vertical zoom sliders: up = closer. Both are on a log scale, so each bit of
% travel zooms by the same factor (see tlZoomed, mapZoomed)
tlZoom = uislider(tlCell, 'Orientation', 'vertical', 'Limits', [0 1], 'Value', 0, 'MajorTicks', [], 'MinorTicks', [], ...
    'ValueChangingFcn', @(~, evt) tlZoomed(evt.Value), 'ValueChangedFcn', @(src, ~) tlZoomed(src.Value), ...
    'Tooltip', 'Zoom the timeline: up = closer, bottom = whole log');
tlScroll = uislider(tlCell, 'Limits', [0 1], 'Value', 0, 'MajorTicks', [], 'MinorTicks', [], 'Enable', 'off', ...
    'ValueChangingFcn', @(~, evt) onTlScroll(evt.Value), 'ValueChangedFcn', @(src, ~) onTlScroll(src.Value), ...
    'Tooltip', 'Drag to move along the log when the timeline is zoomed in (scroll on the plot to zoom)');
tlScroll.Layout.Row = 3;  tlScroll.Layout.Column = 1;
tlZoom.Layout.Row = 2;  tlZoom.Layout.Column = 2;
edSplit = uipanel(edPlots, 'BackgroundColor', [0.55 0.55 0.55], 'BorderType', 'none');   % drag bar
mapCell = uigridlayout(edPlots, [2 2]);  mapCell.RowHeight = {22, '1x'};  mapCell.ColumnWidth = {'1x', 24};  mapCell.ColumnSpacing = 2;  mapCell.Padding = [0 0 0 0];  mapCell.RowSpacing = 2;
mapBar = uigridlayout(mapCell, [1 2]);  mapBar.Padding = [0 0 0 0];  mapBar.ColumnWidth = {'fit', 'fit'};  mapBar.ColumnSpacing = 14;
mapBar.Layout.Row = 1;  mapBar.Layout.Column = 1;
othersChk = uicheckbox(mapBar, 'Text', 'Other runs', 'Value', true, 'ValueChangedFcn', @(~, ~) showOthers(), ...
    'Tooltip', 'Show the rest of the driving in grey behind the selected runs');
lapChk = uicheckbox(mapBar, 'Text', 'One lap at a time', 'Value', true, 'ValueChangedFcn', @(~, ~) onLapChk(), ...
    'Tooltip', ['Speed view: the map shows only the lap under the pointer (white band on the timeline). ', ...
    'Untick to see the selected runs whole (or, while splitting, the new runs in colour). ', ...
    'Greyed out: the lap bars always show one lap at a time; Crop and Add run show the end you move; ', ...
    'otherwise, select a run with laps.']);
axMap = uiaxes(mapCell);  axMap.Layout.Row = 2;  axMap.Layout.Column = 1;
addlistener(axMap, 'SizeChanged', @(~, ~) mapResized());      % keep the map filling its space
mapZoomer = uislider(mapCell, 'Orientation', 'vertical', 'Limits', [-3 5], 'Value', 0, 'MajorTicks', [], 'MinorTicks', [], ...
    'ValueChangingFcn', @(~, evt) mapZoomed(evt.Value), 'ValueChangedFcn', @(src, ~) mapZoomed(src.Value), ...
    'Tooltip', 'Zoom the map: up = closer (double-click the map to fit it again)');
mapZoomer.Layout.Row = 2;  mapZoomer.Layout.Column = 2;
edHint = uilabel(g, 'FontColor', [0.45 0.45 0.45], 'Text', '');

% Corners: two rows of filters, a note, then the table. "cf" = corner filter.
cornerGrid = uigridlayout(tabCorners, [4 1]);  cornerGrid.RowHeight = {28, 28, 20, '1x'};  cornerGrid.RowSpacing = 4;
filterRow1 = uigridlayout(cornerGrid, [1 9]);  filterRow1.Padding = [0 0 0 0];  filterRow1.ColumnSpacing = 6;
filterRow1.ColumnWidth = {35, 210, 30, 130, 45, 110, 60, 80, '1x'};
uilabel(filterRow1, 'Text', 'View:');
cfView = uidropdown(filterRow1, 'Items', {'Summary per corner (medians)', 'Every corner pass'}, ...
    'ItemsData', {'sum', 'all'}, 'Value', 'all', 'ValueChangedFcn', @(~, ~) updateCorners());
uilabel(filterRow1, 'Text', 'Run:');
cfRun = uidropdown(filterRow1, 'Items', {'All runs'}, 'ItemsData', {0}, 'ValueChangedFcn', @(~, ~) onCornerRunPicked());
uilabel(filterRow1, 'Text', 'Corner:');
cfCorner = uidropdown(filterRow1, 'Items', {'All corners'}, 'ItemsData', {0}, 'ValueChangedFcn', @(~, ~) updateCorners());
uilabel(filterRow1, 'Text', 'Direction:');
cfDir = uidropdown(filterRow1, 'Items', {'Both', 'Left', 'Right'}, 'ItemsData', {0, 1, -1}, 'ValueChangedFcn', @(~, ~) updateCorners());
uilabel(filterRow1, 'Text', '');
filterRow2 = uigridlayout(cornerGrid, [1 13]);  filterRow2.Padding = [0 0 0 0];  filterRow2.ColumnSpacing = 6;
filterRow2.ColumnWidth = {70, 55, 15, 55, 95, 55, 15, 55, 85, 55, 120, 90, '1x'};
uilabel(filterRow2, 'Text', 'Radius (m):');
cfRmin = uieditfield(filterRow2, 'numeric', 'Value', 0, 'ValueChangedFcn', @(~, ~) updateCorners());
uilabel(filterRow2, 'Text', '-');
cfRmax = uieditfield(filterRow2, 'numeric', 'Value', 60, 'ValueChangedFcn', @(~, ~) updateCorners());
uilabel(filterRow2, 'Text', 'Apex speed (km/h):');
cfVmin = uieditfield(filterRow2, 'numeric', 'Value', 0, 'ValueChangedFcn', @(~, ~) updateCorners());
uilabel(filterRow2, 'Text', '-');
cfVmax = uieditfield(filterRow2, 'numeric', 'Value', 200, 'ValueChangedFcn', @(~, ~) updateCorners());
uilabel(filterRow2, 'Text', 'Peak lat g at least:');
cfGmin = uieditfield(filterRow2, 'numeric', 'Value', 0, 'ValueChangedFcn', @(~, ~) updateCorners());
cfValid = uicheckbox(filterRow2, 'Text', 'Valid laps only', 'Value', false, 'ValueChangedFcn', @(~, ~) updateCorners(), ...
    'Tooltip', 'Only corner passes on a full lap that closed on itself (hides out-laps, in-laps and runs without laps)');
uibutton(filterRow2, 'Text', 'Reset filters', 'ButtonPushedFcn', @(~, ~) resetCornerFilters());
cfCount = uilabel(filterRow2, 'Text', '', 'FontColor', [0.4 0.4 0.4]);
uilabel(cornerGrid, 'Text', ['Corner names follow each run''s best lap, or where on track the apex is if the run has no valid lap ', ...
    '(see Track map), so T1 in one run may not be T1 in another. ', ...
    'Apex = tightest point; Peak = highest 0.3 s-smoothed |lateral g| in the corner. Click a column header to sort.'], ...
    'FontColor', [0.4 0.4 0.4]);
cornTable = uitable(cornerGrid, 'RowName', {}, 'ColumnSortable', true);

% g-g & roll: run picker above two plots side by side
g = uigridlayout(tabGG, [2 1]);  g.RowHeight = {30, '1x'};
ggBar = uigridlayout(g, [1 4]);  ggBar.ColumnWidth = {40, 230, 110, '1x'};  ggBar.Padding = [0 0 0 0];
uilabel(ggBar, 'Text', 'Run:');
ggRun = uidropdown(ggBar, 'Items', {'All runs'}, 'ItemsData', {0}, 'ValueChangedFcn', @(~, ~) drawGG(), 'Tooltip', ...
    ['Compare selected runs: each run its own colour and outline (select the runs in the tree). ', ...
    'Combined: all selected runs as one cloud.']);
ggOnly = uicheckbox(ggBar, 'Text', 'Outlines only', 'Value', false, 'ValueChangedFcn', @(~, ~) drawGG(), ...
    'Tooltip', 'Hide the dots: g-g shows only the 95th-percentile outlines, roll only the fitted lines');
uilabel(ggBar, 'Text', ['Moving samples at 10 Hz. g-g: outline = 95th percentile in each direction, dashed = grip ceiling. ', ...
    'Roll: fitted where |lat g| > 0.2, zero uncertain by ~1 deg; needs "Roll/pitch corrected" in Settings.'], ...
    'FontColor', [0.4 0.4 0.4]);
ggPlots = uigridlayout(g, [1 2]);  ggPlots.Padding = [0 0 0 0];
axGG = uiaxes(ggPlots);  axRoll = uiaxes(ggPlots);

% Processing: a row per step (name, setting, what it did to this log) and its
% description, over a graph of the chosen step before and after
nSteps = size(STEPS, 1);
procGrid = uigridlayout(tabProc, [nSteps + 4, 3], 'Scrollable', 'on');
procGrid.RowHeight = [{20}, repmat({44}, 1, nSteps), {26, '1x', 20}];  procGrid.RowSpacing = 2;
procGrid.ColumnWidth = {'1x', 310, '0.7x'};
uilabel(procGrid, 'Text', 'Step', 'FontWeight', 'bold');
uilabel(procGrid, 'Text', 'Setting', 'FontWeight', 'bold');
uilabel(procGrid, 'Text', 'What it did to this log', 'FontWeight', 'bold');
proc = struct('btn', gobjects(1, nSteps), 'did', gobjects(1, nSteps), 'box', struct(), 'step', 'smooth', 'run', []);     % its controls, the chosen step, the run drawn
for iStep = 1:nSteps
    g = uigridlayout(procGrid, [2 1], 'Padding', [0 0 0 0], 'RowSpacing', 0);  g.RowHeight = {26, 16};
    g.Layout.Row = iStep + 1;  g.Layout.Column = 1;
    proc.btn(iStep) = uibutton(g, 'Text', STEPS{iStep, 2}, 'HorizontalAlignment', 'left', 'Tooltip', [STEPS{iStep, 4} ' Click to see its graph.'], ...
        'ButtonPushedFcn', @(~, ~) onProcStep(STEPS{iStep, 1}));
    uilabel(g, 'Text', ['      ' STEPS{iStep, 3}], 'FontColor', [0.5 0.5 0.5], 'FontSize', 11, 'Tooltip', STEPS{iStep, 4});
    g = uigridlayout(procGrid, [1 6], 'Padding', [0 9 0 9], 'ColumnSpacing', 4);
    g.Layout.Row = iStep + 1;  g.Layout.Column = 2;
    switch STEPS{iStep, 1}
        case {'gnss', 'level'}
            g.ColumnWidth = {'1x'};
            uilabel(g, 'Text', 'Always on', 'FontColor', [0.5 0.5 0.5]);
            stepKeys = {};
        case 'speed'
            g.ColumnWidth = {200};
            speedDrop = uidropdown(g, 'Items', {'Wheel speed (motor RPM)', 'GNSS speed'}, 'ItemsData', {'wheel', 'gnss'}, ...
                'Value', 'wheel', 'ValueChangedFcn', @(~, ~) onProcStep('speed'));
            stepKeys = {};
        case 'att'
            g.ColumnWidth = {200};
            attDrop = uidropdown(g, 'Items', {'Corrected', 'Static levelling only'}, 'ItemsData', {'corr', 'static'}, ...
                'Value', 'corr', 'ValueChangedFcn', @(~, ~) onProcStep('att'));
            stepKeys = {};
        case 'drift'
            stepKeys = {'gyroBiasWinMin'};
        case 'smooth'
            stepKeys = {'smoothS'};
        case 'radius'
            stepKeys = {'yawMinRadius', 'vMin', 'rMax'};
    end
    if ~isempty(stepKeys)
        g.ColumnWidth = {65, 36, 65, 26, 65, 20};
    end
    for iKey = 1:numel(stepKeys)
        stepDef = PROCESSING(strcmp(PROCESSING(:, 1), stepKeys{iKey}), :);
        proc.box.(stepKeys{iKey}) = uispinner(g, 'Limits', [0 Inf], 'Value', stepDef{3}, 'Step', stepDef{5}, 'ValueDisplayFormat', '%.4g', ...
            'Tooltip', stepDef{2}, 'Tag', stepDef{1}, 'ValueChangedFcn', @(~, ~) onProcStep(STEPS{iStep, 1}));
        uilabel(g, 'Text', stepDef{4});
    end
    proc.did(iStep) = uilabel(procGrid, 'Text', '');
    proc.did(iStep).Layout.Row = iStep + 1;  proc.did(iStep).Layout.Column = 3;
end
g = uigridlayout(procGrid, [1 4], 'Padding', [0 0 0 0]);  g.Layout.Row = nSteps + 2;  g.Layout.Column = [1 3];
g.ColumnWidth = {40, 150, '1x', 110};
procShowLbl = uilabel(g, 'Text', 'Show');
procShow = uidropdown(g, 'Items', {'-'}, 'ItemsData', {''}, 'ValueChangedFcn', @(~, ~) drawProc(), 'Tooltip', 'The signals this step changes');
uilabel(g, 'Text', 'Grey = before the step, blue = after. Pick a run in the session tree; scroll to zoom, drag to move.', 'FontColor', [0.5 0.5 0.5]);
uibutton(g, 'Text', 'Reset steps', 'Tooltip', 'Back to the default settings of these steps', 'ButtonPushedFcn', @(~, ~) onProcReset());
axProc = uiaxes(procGrid);  axProc.Layout.Row = nSteps + 3;  axProc.Layout.Column = [1 3];
procNote = uilabel(procGrid, 'Text', '');  procNote.Layout.Row = nSteps + 4;  procNote.Layout.Column = [1 3];

% Log: plain text
g = uigridlayout(tabLog, [1 1]);
logArea = uitextarea(g, 'Editable', 'off', 'FontName', 'Consolas');

% "+" tab: the picker. VIEWS = the ready-made tabs that can be opened and
% closed: key (as saved), tab, name, description. A closed one is only taken
% out of the tab group, so it keeps its settings. PLOTS = plot tabs to start from.
VIEWS = {
    'track',   tabTrack,   'Track map',        'A run or lap on the map, coloured by speed, g, roll, ...'
    'gvsr',    tabGvsR,    'Lat g vs radius',  'Cornering grip against corner radius, with the grip envelope'
    'apex',    tabApex,    'Apex speed',       'Speed at the tightest point of each corner'
    'gg',      tabGG,      'g-g & roll',       'Braking vs cornering g, and the roll gradient; compares runs'
    'laps',    tabLaps,    'Lap times',        'Lap times per run, next to your hand times'
    'corners', tabCorners, 'Corners',          'Table of every corner, with filters'
    };
PLOTS = {
    'Custom plot',             'Choose any x axis and channels yourself',                   struct()
    'Speed vs time',           'GNSS and inverter speed',                                   struct('x', 'tRunS', 'y', {{'gnss', 'inv'}})
    'Speed and lateral g',     'Both against time, with a y axis each',                     struct('x', 'tRunS', 'y', {{'inv', 'lat'}})
    'Laps overlaid',           'Speed against distance into the lap, every lap of a run',   struct('x', 'dRun', 'y', {{'inv'}}, 'lap', 'each')
    'Driver inputs',           'Throttle, brake and steering with speed',                   struct('x', 'tRunS', 'y', {{'inv', 'thr', 'brk', 'str'}}, 'layout', 'stack')
    'Wheel slip',              'Inverter minus GNSS speed (GNSS lags, so expect false spikes when speed changes fast)', struct('x', 'tRunS', 'y', {{'slip'}})
    'Long g vs speed',         'Acceleration and braking at each speed',                    struct('x', 'inv', 'y', {{'lon'}})
    };
g = uigridlayout(tabNew, [size(VIEWS, 1) + size(PLOTS, 1) + 3, 3], 'Scrollable', 'on');
g.RowHeight = repmat({30}, 1, size(VIEWS, 1) + size(PLOTS, 1) + 3);  g.ColumnWidth = {190, '1x', 80};
pickLbl = uilabel(g, 'Text', 'Ready-made views', 'FontWeight', 'bold');  pickLbl.Layout.Column = [1 3];
for iView = 1:size(VIEWS, 1)
    uibutton(g, 'Text', VIEWS{iView, 3}, 'ButtonPushedFcn', @(~, ~) onPickView(iView));
    pickLbl = uilabel(g, 'Text', VIEWS{iView, 4});  pickLbl.Layout.Column = [2 3];
    addTabMenu(VIEWS{iView, 2});
end
pickLbl = uilabel(g, 'Text', 'New plot (change the axes and channels on its tab)', 'FontWeight', 'bold');  pickLbl.Layout.Column = [1 3];
for iPlot = 1:size(PLOTS, 1)
    uibutton(g, 'Text', PLOTS{iPlot, 1}, 'ButtonPushedFcn', @(~, ~) onPickPlot(iPlot));
    pickLbl = uilabel(g, 'Text', PLOTS{iPlot, 2});  pickLbl.Layout.Column = [2 3];
end
pickLbl = uilabel(g, 'FontColor', [0.5 0.5 0.5], 'Text', ...
    'Close a tab with its ✕ (or right-click it). Your tabs are remembered for next time, and saved with the log by Save.');
pickLbl.Layout.Column = [1 3];

% Proportional column widths so tables fill their space at any size
% (fixed pixel widths leave an empty black area when a table is widened)
fillColumns(mapTable, {'13x', '8x', '6x', '20x', '9x'});
fillColumns(setTable, {'30x', '10x', '6x'});

% ---- draggable dividers -------------------------------------------------
% drag.active: 0 = not dragging, 1 = main divider, 2 = lap-times divider, 3 = map divider
drag = struct('active', 0, 'x0', 0, 'w0', 0, 'total', 1, 'dx', 0, 'gx', 0, 'ghost', []);   % ghost: the line that follows the mouse
% ---- Overview & runs tab state ------------------------------------------
% tool: the open run tool (Crop, Split, Add run; see startTool). It only
% previews until Apply.
tool = struct( ...
    'kind', '', ...                       % '' (no tool open) | 'crop' | 'split' | 'add'
    'run',  0, ...                        % run being edited (row of S.seg.runs; 0 for Add run)
    'rng',  [0 0], ...                    % [start end] (s) of the crop or new run; for Split, the run's own times
    'lim',  [0 0], ...                    % how far rng may reach (the neighbouring runs)
    'pts',  zeros(1, 0), ...              % split points placed by hand (s)
    'drag', 0, ...                        % being dragged: 0 nothing, 1/2 start/end of rng, or split point k
    'end',  1, ...                        % end moved last (1 start, 2 end): the map shows that one
    'ov',   gobjects(0));                 % its preview graphics on the timeline
% tlState: the timeline (speed, or lap bars, against time)
tlState = struct( ...
    'h',       [], ...                    % its graphics (from plotRunTimeline / plotLapBars)
    'xl',      [], ...                    % x range shown ([] = the whole log)
    'bars',    false, ...                 % true = lap bars, false = speed
    'sliding', false);                    % its zoom slider is being dragged
% mapState: the GNSS map beside it
mapState = struct( ...
    'h',          [], ...                 % its graphics (from plotGnssMap)
    'ver',        -1, ...                 % S.resVer it was drawn for (if older, it is redrawn in full)
    'stale',      false, ...              % redraw it when the tab is next shown
    'raw',        [], ...                 % [xmin xmax ymin ymax] it should show
    'fit',        [], ...                 % the same, widened to fill its space (both axes same scale)
    'view',       [], ...                 % where the user panned/zoomed to ([] = fit)
    'pan',        [], ...                 % a drag that moves it, while it lasts (see mapPan)
    'box',        zeros(1, 2), ...        % size of its space when last refitted, and the
    'fits',       0, ...                  %   refits since then (see mapResized)
    'sliding',    false, ...              % its zoom slider is being dragged
    'picks',      0, ...                  % counts clicks in the tree: only the latest one draws the map (applySelection)
    'lap',        0, ...                  % lap shown while the map follows laps (row of S.res.laps; see lapsOnMap),
    'lapVer',     -1, ...                 %   and the S.resVer it belongs to
    'lapPending', 0, ...                  % lap to show once the pointer pauses (see showLapSoon),
    'lapTimer',   []);                    %   and the timer that waits for that
% lineDraw: drawing the lap line (two clicks on the map)
lineDraw = struct( ...
    'step',  0, ...                       % 0 = not drawing, 1/2 = waiting for the first/second end
    'pt',    [], ...                      % the first end [x y] (m)
    'marks', []);                         % the + drawn at the first end
% editHist: undo / redo of edits to the runs (Crop, Split, Add run, Delete,
% Merge, names, lap line, hand lap times; not settings or plot tab choices).
% Each entry is what remember() saved just before an edit (see snapshot).
editHist = struct( ...
    'undo', {{}}, ...                     % oldest first; Undo takes the last
    'redo', {{}}, ...                     % edits undone; cleared by a new edit
    'max',  50);                          % entries kept
trackKey = {};                % what the track map shows: {results version, selection, run, lap, run name}
fig.WindowButtonDownFcn   = @onMouseDown;
fig.WindowButtonMotionFcn = @onMouseMove;
fig.WindowButtonUpFcn     = @onMouseUp;
fig.WindowScrollWheelFcn  = @onScroll;
fig.WindowKeyPressFcn     = @onKey;
fig.CloseRequestFcn       = @(~, ~) onClose();
tabs.SelectionChangedFcn  = @(~, ~) onTabChanged();
tabs.SizeChangedFcn       = @(~, ~) onTabsResized();
setHint();
for iView = 1:size(VIEWS, 1), VIEWS{iView, 2}.Parent = []; end     % all closed, then reopen the last-used tabs
restoreTabs(tabsFromJson(getpref('IMUAnalyser', 'tabs', '{}')));
showTab(tabRuns);

% ---- start ----------------------------------------------------------------
% The start screen covers everything under the top bar until a log is open
startScreen = [];
showStart();
% lets IMUAnalyserTest read the analysis out of the window
setappdata(fig, 'getAnalysis', @getAnalysis);
if nargin >= 1 && ~isempty(mf4File)
    loadFile(char(mf4File));
end

%% ===================== 3. CALLBACKS =====================================
% These are nested functions: they can see every variable above (S, the
% UI handles, ROLES, SETTINGS, LAP, CRN).
%
% Contents (search for "3.<n>" to jump to one):
%   3.1  Loading a file and running the analysis
%   3.2  Settings window
%   3.3  Saving and opening: Save, Save as, sessions, split files, cropped MF4
%   3.4  Redrawing the tabs after an analysis
%   3.5  Track map tab
%   3.6  Lap times tab
%   3.7  Session tree and selection
%   3.8  Run edits: rename, delete, merge, undo / redo
%   3.9  Run tools: Crop, Split, Add run
%   3.10 Lap line
%   3.11 Overview & runs: timeline
%   3.12 Overview & runs: GNSS map
%   3.13 Overview & runs: mouse and keys on the timeline and map
%   3.14 Corners tab filters
%   3.15 g-g & roll tab
%   3.16 Plot tabs
%   3.17 Opening and closing tabs
%   3.18 Pop out and Export
%   3.19 Draggable dividers (and the window's mouse callbacks)
%   3.20 Processing tab

    % ---- 3.1 Loading a file and running the analysis ------------------------
    function onBrowse()
        if ~okToDiscard(), return; end
        [f, p] = uigetfile({'*.mf4;*.MF4;*.mdf;*.MDF;*.imusession', 'MF4 logs and saved sessions'; ...
            '*.mf4;*.MF4;*.mdf;*.MDF', 'MF4 logs'; '*.imusession', 'Saved sessions (*.imusession)'}, 'Open a log or a session');
        figure(fig);
        if isequal(f, 0), return; end
        loadFile(fullfile(p, f));
    end

    function showStart()
        % Start screen: an Open button and the last five logs or sessions
        % that are still where they were. resetForNewFile takes it away.
        recent = recentFiles();
        recent = recent(cellfun(@isfile, recent));
        recent = recent(1:min(5, end));
        n = numel(recent);
        startScreen = uigridlayout(main, [n + 5, 4]);
        startScreen.Layout.Row = 2;  startScreen.Layout.Column = [1 3];
        startScreen.RowHeight = [{'1x', 34, 34, 40}, repmat({30}, 1, n), {'2x'}];
        startScreen.ColumnWidth = {'1x', 440, 260, '1x'};
        lb = uilabel(startScreen, 'Text', 'Open a log to start', 'FontSize', 20, 'FontWeight', 'bold');
        lb.Layout.Row = 2;  lb.Layout.Column = [2 3];
        b = uibutton(startScreen, 'Text', 'Open a log or session...', 'Icon', icon('open'), 'ButtonPushedFcn', @(~, ~) onBrowse());
        b.Layout.Row = 3;  b.Layout.Column = 2;
        if n == 0, return; end
        lb = uilabel(startScreen, 'Text', 'Recent', 'FontWeight', 'bold', 'VerticalAlignment', 'bottom');
        lb.Layout.Row = 4;  lb.Layout.Column = 2;
        for q = 1:n
            f = recent{q};
            [folder, name, ext] = fileparts(f);
            [~, folder] = fileparts(folder);
            b = uibutton(startScreen, 'Text', [name ext], 'HorizontalAlignment', 'left', 'Tooltip', f, ...
                'ButtonPushedFcn', @(~, ~) loadFile(f));
            b.Layout.Row = 4 + q;  b.Layout.Column = 2;
            lb = uilabel(startScreen, 'Text', folder, 'FontColor', [0.5 0.5 0.5], 'Tooltip', f);
            lb.Layout.Row = 4 + q;  lb.Layout.Column = 3;
        end
    end

    function list = recentFiles(f)
        % Logs and sessions opened or saved lately, newest first; with f, put it on top
        list = getpref('IMUAnalyser', 'recent', {});
        if nargin > 0
            f = fullPath(f);
            list = [{f}, list(~strcmpi(cellfun(@fullPath, list, 'UniformOutput', false), f))];
            list = list(1:min(10, end));
            setpref('IMUAnalyser', 'recent', list);
        end
    end

    function A = getAnalysis()
        % The current analysis, for IMUAnalyserTest
        A = struct('res', S.res, 'prep', S.prep, 'P', S.P);
    end

    function loadFile(f)
        % Open the file, find the channel groups, and analyse straight away
        % if every required channel was found. A .imusession opens as saved.
        f = fullPath(f);
        [~, ~, ext] = fileparts(f);
        if strcmpi(ext, '.imusession')
            openSession(f);
            return;
        end
        dlg = uiprogressdlg(fig, 'Title', 'Opening file', 'Message', 'Reading channel groups...', 'Indeterminate', 'on');
        cleanup = onCleanup(@() close(dlg));
        % Which group holds which channel depends only on the file, so it is
        % cached (reading a preview of every group takes a while). With that
        % known, the MF4 itself is only opened when it is read (openLog).
        mc = prepCacheLoad(struct('file', f, 'what', 'channel groups'));
        known = isstruct(mc) && isfield(mc, 'M') && size(mc.M, 1) == size(ROLES, 1);
        ds = [];
        if ~known
            try
                ds = mdfDatastore(f);
            catch err
                delete(cleanup);
                uialert(fig, sprintf('Could not open the file with mdfDatastore:\n%s', err.message), 'Open failed');
                return;
            end
        end
        S.ds = ds;
        S.file = f;
        if ~isempty(S.session) && ~isempty(S.ownSettings)      % a session's settings end with it
            [setTable.Data, own] = S.ownSettings{:};
            setProc(own);
        end
        S.ownSettings = {};
        S.oldData = false;
        S.session = '';
        S.cache = containers.Map();
        S.res = [];
        S.prep = [];
        [S.seg, S.splitNote, savedTabs, S.badSplits, car, S.clock] = loadSplits(f);
        S.carKnown = ~isempty(car);                            % not the last log's
        S.carAsked = false;
        S.carNew = false;
        if S.carKnown
            S.car = carFrom(car);
        else
            S.car = newCar();
        end
        setTable.Data{strcmp(SETTINGS(:, 1), 'utcOffsetH'), 2} = S.clock;
        resetForNewFile();
        restoreTabs(savedTabs);
        showFile(f);
        dlg.Message = 'Finding IMU, GNSS and inverter groups by CAN ID...';
        if known
            mapTable.Data = mc.M;
            S.groupList = mc.groupList;
        else
            [mapTable.Data, S.groupList] = detectGroups(S.ds, ROLES);
            prepCacheSave(struct('file', f, 'what', 'channel groups'), struct('M', {mapTable.Data}, 'groupList', {S.groupList}));
        end
        set([analyseBtn carBtn], 'Enable', 'on');
        isRequired = [ROLES{:, 4}]';
        missing = ~strcmp(mapTable.Data(:, 5), 'found') & isRequired;
        delete(cleanup);
        if any(missing)
            statusLbl.Text = 'Some required channels not found - check the mapping table.';
            uialert(fig, sprintf(['Could not find (or signal names differ for): %s.\n\nSet the Group number and Signal names in the ', ...
                'Channel mapping table (the group list is in the Log tab), then press Analyse.'], ...
                strjoin(mapTable.Data(missing, 1), ', ')), 'Channels not found', 'Icon', 'warning');
            logArea.Value = S.groupList;
            showTab(tabLog);
        else
            onAnalyse();
        end
        if S.badSplits
            uialert(fig, sprintf(['The saved runs for this log could not be read:\n%s\n\nThe log is shown with one run per logged ', ...
                'stretch instead. Your file has not been changed. If you press Save, it is kept under another name first.'], ...
                splitsFile(f)), 'Saved runs not read', 'Icon', 'warning');
        end
    end

    function resetForNewFile()
        delete(startScreen);
        startScreen = [];
        S.sel = zeros(1, 0);
        if ~isempty(tool.kind)
            endTool('', false);
        end
        stopLineDraw();
        S.selGroup = '';
        S.view = [];
        tlState.xl = [];
        mapState.view = [];
        S.handKey = zeros(1, 0);
        S.handVal = zeros(1, 0);
        editHist.undo = {};
        editHist.redo = {};
        for k = 1:numel(plotTabs)
            plotTabs(k).cfg.runs = zeros(0, 2);
            plotTabs(k).view = [];
            plotTabs(k).cfg.ref = [];
            if isnumeric(plotTabs(k).cfg.lap)
                plotTabs(k).cfg.lap = 'all';
            end
        end
        clearScreen();
        setDirty(false);
    end

    function clearScreen()
        % Take the previous log off every tab, so that nothing of it is left
        % under the new file's name if the new one can't be analysed
        S.stale = [];
        tlState.h = [];
        mapState.h = [];
        mapState.raw = [];
        mapState.fit = [];
        mapState.stale = false;
        set([exportBtn popBtn saveBtn saveAsBtn], 'Enable', 'off');
        statusLbl.Text = 'Not analysed yet.';
        showSelected();
        setEditorButtons();
        if isempty(tree.Children), return; end           % nothing on screen
        delete(tree.Children);
        for ax = [axTl axMap axTrack axGR axApex axLaps axGG axRoll]
            resetAx(ax);
        end
        resetAx(axProc);
        set(proc.did, 'Text', '');
        procNote.Text = '';
        lapTable.Data = [];
        cornTable.Data = [];
        cfCount.Text = '';
        for k = 1:numel(plotTabs)
            delete(plotTabs(k).h.panel.Children);
            setappdata(plotTabs(k).h.panel, 'plotXY', []);
            plotTabs(k).probe = NO_PROBES;
            plotTabs(k).peak = NO_PEAKS;
            plotTabs(k).h.table.Data = {};
            plotTabs(k).h.peakTable.Data = {};
        end
    end

    function onAnalyse()
        % Read every channel in the mapping table, run imuAnalyse, redraw.
        if isempty(S.file), return; end
        if isempty(S.ds) && ~isempty(S.session)
            % a session: open the MF4 it came from (only needed to re-analyse)
            if ~openLog(), return; end
            new = strcmp(mapTable.Data(:, 5), '-');         % channels the app didn't read when the session was saved
            if any(new)
                [M, S.groupList] = detectGroups(S.ds, ROLES);
                mapTable.Data(new, :) = M(new, :);
            end
        end
        if ~S.carKnown && ~S.carAsked
            askVehicle(true);
        end
        P = getSettings();
        bad = settingsProblems(P);
        if ~isempty(bad)
            labels = [SETTINGS(:, 1:2); VEHICLE(:, 1:2); PROCESSING(:, 1:2)];
            [~, at] = ismember(bad(:, 1), labels(:, 1));
            where = fig;
            if all(ismember(bad(:, 1), PROCESSING(:, 1)))
                showTab(tabProc);
            else
                showSettings();
                where = setFig;
            end
            uialert(where, sprintf('Not analysed. Please correct:\n\n%s', ...
                strjoin(strcat('"', labels(at, 2), '"', {' '}, bad(:, 2)), newline)), 'Check the settings');
            return;
        end
        reanalysis = ~isempty(S.res);
        dlg = uiprogressdlg(fig, 'Title', 'Analysing', 'Message', 'Reading channels...');
        cleanup = onCleanup(@() close(dlg));
        M = mapTable.Data;
        % put back if this fails: the results on screen came from them
        oldP = S.P;
        oldPrep = S.prep;
        S.P = P;
        failed = {};                                    % optional channels that could not be read
        % The slow half (reading channels, levelling, roll/pitch filter) gives
        % the same answer for the same log, mapping and settings: use the
        % local cache if it has it (see prepCacheLoad).
        cacheKey = struct('file', S.file, 'map', {M(:, 1:4)}, 'P', S.P);
        prep = prepCacheLoad(cacheKey);
        if ~isempty(prep)
            dlg.Message = 'Using the prepared data cached for this log and these settings...';
            dlg.Value = 0.85;
            S.prep = prep;
        else
            if ~readAndPrepare()
                S.P = oldP;
                S.prep = oldPrep;
                return;
            end
            if isempty(failed)                              % else try them again next time
                dlg.Message = 'Saving to the cache...';
                prepCacheSave(cacheKey, S.prep);
            end
        end
        useSavedHandTimes();
        if ~isempty(tool.kind)
            endTool('');
        end
        dlg.Message = 'Drawing plots...';
        dlg.Value = 0.95;
        if ~runSegment(selIntervals())
            S.P = oldP;
            S.prep = oldPrep;
            return;
        end
        S.oldData = false;
        fileLoaded();
        % new settings go into the session
        if reanalysis && ~isempty(S.session)
            setDirty(true);
        end
        if S.carNew || S.clock ~= P.utcOffsetH           % Save keeps these with the log
            S.carNew = false;
            S.clock = P.utcOffsetH;
            setDirty(true);
        end
        if ~reanalysis || tabs.SelectedTab ~= tabProc    % there: stay, to see what the new settings did
            showTab(tabRuns);
        end

        function ok = readAndPrepare()
        % Read every channel in the mapping table, then imuPrepare -> S.prep
        ok = false;
        if ~openLog()
            delete(cleanup);
            return;
        end
        sig = struct();
        for k = 1:size(ROLES, 1)
            roleName = ROLES{k, 1};
            isRequired = ROLES{k, 4};
            dlg.Value = 0.8 * (k - 1) / size(ROLES, 1);
            dlg.Message = sprintf('Reading %s...', roleName);
            grp = M{k, 3};
            names = strtrim(strsplit(M{k, 4}, ','));
            if isempty(grp) || isnan(grp)
                if isRequired
                    delete(cleanup);
                    uialert(fig, sprintf('No group set for %s.', roleName), 'Missing channel');
                    return;
                end
                sig.(ROLE_FIELDS{k}) = [];
                continue;
            end
            try
                sig.(ROLE_FIELDS{k}) = readRole(S.file, S.ds, S.cache, grp, names);
                M{k, 5} = 'ok';
            catch err
                M{k, 5} = 'error';
                mapTable.Data = M;
                if isRequired
                    delete(cleanup);
                    uialert(fig, err.message, sprintf('Could not read %s', roleName));
                    return;
                end
                sig.(ROLE_FIELDS{k}) = [];
                failed{end + 1} = sprintf('Could not read %s, so it is left out: %s', roleName, err.message); %#ok<AGROW>
            end
        end
        mapTable.Data = M;

        dlg.Message = 'Levelling IMU and correcting roll/pitch...';
        dlg.Value = 0.8;
        try
            S.prep = imuPrepare(sig, S.P);
            S.prep.log = [S.prep.log(:); failed(:)];
        catch err
            delete(cleanup);
            uialert(fig, sprintf('Analysis failed:\n%s', err.message), 'Analysis failed');
            return;
        end
        ok = true;
        end
    end

    function ok = openLog()
        % Open the MF4 (S.ds) if it isn't yet; says so and returns false if it can't be
        ok = ~isempty(S.ds);
        if ok, return; end
        if ~isfile(S.file)
            uialert(fig, sprintf(['The MF4 is not at\n%s\n\nWhat is open can be viewed and edited, ', ...
                'but not re-analysed with new settings.'], S.file), 'MF4 not found', 'Icon', 'warning');
            return;
        end
        try
            S.ds = mdfDatastore(S.file);
            ok = true;
        catch err
            uialert(fig, sprintf('Could not open %s:\n%s', S.file, err.message), 'Open failed');
        end
    end

    function fileLoaded()
        exportBtn.Enable = 'on';
        popBtn.Enable = 'on';
        saveBtn.Enable = 'on';
        saveAsBtn.Enable = 'on';
        set([analyseBtn carBtn], 'Enable', ~isempty(S.ds) || isfile(S.file));
    end

    function useSavedHandTimes()
        % Hand lap times saved as [lap start time (s), hand time (s)] in
        % S.seg.hand: turn them into sample keys now the clock is known
        H = S.seg.hand;
        if isempty(H) || isempty(S.prep), return; end
        k = interp1(S.prep.t, 1:numel(S.prep.t), H(:, 1), 'nearest', 'extrap');
        S.handKey = k(:)';
        S.handVal = H(:, 2)';
        S.seg.hand = zeros(0, 2);
    end

    function sel = runsIn(selT)
        % The runs (numbers) overlapping the time ranges selT
        sel = zeros(1, 0);
        R = S.seg.runs;
        for q = 1:size(selT, 1)
            sel = [sel, find(R(:, 1) < selT(q, 2) - 0.05 & R(:, 2) > selT(q, 1) + 0.05)']; %#ok<AGROW>
        end
        sel = unique(sel);
    end

    function ok = runSegment(selT)
        % The fast half of the analysis: cut runs, laps and corners for the
        % current S.seg, then redraw everything. Called after every edit.
        % Afterwards the runs overlapping the time ranges selT are selected
        % (empty = the whole session).
        seg = S.seg;
        % not split yet: one run per logged stretch
        if ~seg.manual
            seg.runs = [];
        end
        try
            res = imuSegment(S.prep, seg, S.P);
        catch err
            uialert(fig, sprintf('Analysis failed:\n%s', err.message), 'Analysis failed');
            ok = false;
            return;
        end
        ok = true;
        S.dropNote = '';
        if ~isempty(S.splitNote)
            res.log{end + 1} = S.splitNote;
        end
        if seg.manual && numel(res.runName) < size(seg.runs, 1)
            S.dropNote = sprintf([' %d run(s) dropped: no logged data in that stretch (logger off - grey on the timeline), ', ...
                'or less than 1 s long.'], size(seg.runs, 1) - numel(res.runName));
            edMsg.Text = strtrim(S.dropNote);
        end
        % default names follow the run order ("Run 3" stays the 3rd run)
        for r = 1:numel(res.runName)
            if ~isempty(regexp(res.runName{r}, '^Run \d+$', 'once'))
                res.runName{r} = sprintf('Run %d', r);
            end
        end
        S.res = res;
        % remembered views belong to the old runs
        S.viewKeys = {};
        S.viewVals = {};
        S.resVer = S.resVer + 1;               % tells the map it needs a full redraw
        % the editor works on the runs as they came out (trimmed, in order)
        S.seg.runs = [res.t(res.runStart), res.t(res.runEnd)];
        S.seg.runName = res.runName(:);
        S.seg.runLine = res.runLine;
        if isfield(S.seg, 'lapLine')                % an older file's one line: now on the runs that cross it
            S.seg = rmfield(S.seg, 'lapLine');
        end
        n = numel(res.runName);
        if seg.manual && numel(seg.group) >= max([res.runUsed; 0])
            S.seg.group = reshape(seg.group(res.runUsed), [], 1);
        else
            S.seg.group = repmat({''}, n, 1);
        end
        % selection: the runs overlapping selT, or the whole of a split group
        S.sel = runsIn(selT);
        if ~isempty(S.selGroup)
            members = find(strcmp(S.seg.group, S.selGroup))';
            if isempty(members)
                S.selGroup = '';
            else
                S.sel = members;
            end
        end
        refreshAll();
        how = 'one per logged stretch';
        if res.runsByHand
            how = 'set by hand';
        end
        nLine = nnz(isfinite(res.runLine(:, 1)));
        if nLine > 0
            how = sprintf('%s, lap line on %d', how, nLine);
        end
        statusLbl.Text = sprintf('%d runs (%s), %d laps (%d valid), %d corner passes.', numel(res.runName), how, ...
            size(res.laps, 1), nnz(res.lapValid), size(res.corners, 1));
    end

    function showFile(f)
        % Name of the open log or session, at the right of the top bar and in the recent files
        [~, name, ext] = fileparts(f);
        set(fileLbl, 'Text', [name ext], 'Tooltip', f);
        recentFiles(f);
    end

    % ---- 3.2 Settings window ------------------------------------------------
    function showSettings()
        % Bring the (hidden) settings window up in front, next to the app
        if ~isvalid(setFig), return; end
        if strcmp(setFig.Visible, 'off')
            p = fig.Position;
            setFig.Position = fitToScreen([p(1) + 40, p(2) + p(4) - setFig.Position(4) - 40, setFig.Position(3:4)]);
        end
        setFig.Visible = 'on';
        figure(setFig);
    end

    function onClearCache()
        [n, bytes] = prepCacheClear(true);
        if n == 0
            uialert(setFig, 'The cache is already empty.', 'Clear cache', 'Icon', 'info');
            return;
        end
        ans1 = uiconfirm(setFig, sprintf(['Delete %d cached file(s), %.0f MB, from\n%s?\n\nNothing else is affected: ', ...
            'each log is prepared again (slower) the next time it is opened.'], n, bytes / 1e6, prepCacheDir()), ...
            'Clear cache', 'Options', {'Delete', 'Cancel'}, 'DefaultOption', 2, 'CancelOption', 2);
        if strcmp(ans1, 'Delete')
            prepCacheClear(false);
        end
    end

    function onVehicle()
        % Vehicle...: change the car's measurements for this log
        if askVehicle(false)
            onAnalyse();
        end
    end

    function car = newCar()
        % For a log with no vehicle values saved: the gearbox ratio and IMU position
        % typed last, on any log. The wheel radius is blank, as it changes with the tyres.
        last = getpref('IMUAnalyser', 'vehicle', struct());
        car = carFrom(last);
        car.wheelRadius = NaN;
    end

    function car = carFrom(X)
        % The vehicle values in struct X, with the usual ones for any it lacks
        car = struct();
        for k = 1:size(VEHICLE, 1)
            car.(VEHICLE{k, 1}) = VEHICLE{k, 3};
            if isfield(X, VEHICLE{k, 1})
                car.(VEHICLE{k, 1}) = X.(VEHICLE{k, 1});
            end
        end
    end

    function ok = askVehicle(first)
        % The Vehicle window: type the car's measurements for this log (S.car).
        % Waits until it is closed; ok = true if they are to be used. first =
        % the log has none saved: Cancel then analyses without a wheel radius.
        ok = false;
        n = size(VEHICLE, 1);
        size0 = [430 310];
        d = uifigure('Name', 'IMU Analyser - Vehicle', 'Visible', 'off', 'WindowStyle', 'modal', 'Resize', 'off', 'Position', ...
            fitToScreen([fig.Position(1:2) + (fig.Position(3:4) - size0) / 2, size0]));
        dg = uigridlayout(d, [n + 5, 3]);
        dg.RowHeight = [{22}, repmat({24}, 1, n + 1), {'1x', 32, 30}];
        dg.ColumnWidth = {'1x', 90, 25};  dg.RowSpacing = 6;
        [~, nm, ext] = fileparts(S.file);
        lb = uilabel(dg, 'Text', [nm ext], 'FontWeight', 'bold');  lb.Layout.Column = [1 3];
        box = gobjects(n, 1);
        for k = 1:n
            row = k + 1 + (k > 2);                               % the IMU rows are under a heading
            if k == 3
                lb = uilabel(dg, 'Text', 'IMU position from the centre of gravity', 'FontWeight', 'bold');
                lb.Layout.Row = row - 1;  lb.Layout.Column = [1 3];
            end
            lb = uilabel(dg, 'Text', VEHICLE{k, 2}, 'Tooltip', VEHICLE{k, 6});
            lb.Layout.Row = row;  lb.Layout.Column = 1;
            txt = '';
            if ~isnan(S.car.(VEHICLE{k, 1}))
                txt = sprintf('%.6g', S.car.(VEHICLE{k, 1}));
            end
            box(k) = uieditfield(dg, 'text', 'Value', txt, 'Tag', VEHICLE{k, 1}, 'Tooltip', VEHICLE{k, 6});
            box(k).Layout.Row = row;  box(k).Layout.Column = 2;
            lb = uilabel(dg, 'Text', VEHICLE{k, 4});
            lb.Layout.Row = row;  lb.Layout.Column = 3;
        end
        without = 'Without a wheel radius';
        if first
            without = 'Without a wheel radius, or with Cancel';
        end
        say = uilabel(dg, 'WordWrap', 'on', 'VerticalAlignment', 'top', 'FontColor', [0.5 0.5 0.5], 'Text', ...
            [without ', GNSS speed is used and inverter speed is left empty. Save keeps these values with the log.']);
        say.Layout.Row = [n + 3, n + 4];  say.Layout.Column = [1 3];
        dg.RowHeight{n + 4} = 10;
        bg = uigridlayout(dg, [1 3]);  bg.Layout.Row = n + 5;  bg.Layout.Column = [1 3];
        bg.Padding = [0 0 0 0];  bg.ColumnWidth = {'1x', 90, 90};
        uilabel(bg, 'Text', '');
        uibutton(bg, 'Text', 'Cancel', 'ButtonPushedFcn', @(~, ~) delete(d));
        uibutton(bg, 'Text', 'Analyse', 'FontWeight', 'bold', 'ButtonPushedFcn', @(~, ~) useThem());
        d.Visible = 'on';
        uiwait(d);
        S.carAsked = true;

        function useThem()
            car = struct();
            for q = 1:n
                val = str2double(box(q).Value);
                if imag(val) ~= 0 || (isnan(val) && ~isempty(strtrim(box(q).Value)))
                    val = Inf;                                    % not a number: refused below
                end
                car.(VEHICLE{q, 1}) = val;
            end
            P = getSettings();
            for q = 1:n
                P.(VEHICLE{q, 1}) = car.(VEHICLE{q, 1});
            end
            bad = settingsProblems(P);
            [mine, at] = ismember(bad(:, 1), VEHICLE(:, 1));
            if any(mine)
                q = find(mine, 1);
                say.Text = sprintf('"%s" %s.', VEHICLE{at(q), 2}, bad{q, 2});
                say.FontColor = [0.85 0.25 0.25];
                return;
            end
            S.carNew = S.carNew || ~S.carKnown || ~isequaln(car, S.car);     % Save has something to keep
            S.car = car;
            S.carKnown = true;
            setpref('IMUAnalyser', 'vehicle', rmfield(car, 'wheelRadius'));
            ok = true;
            delete(d);
        end
    end

    function P = getSettings()
        % Settings table, vehicle values and processing steps -> struct P with one field per key
        D = setTable.Data;
        P = struct();
        for k = 1:size(SETTINGS, 1)
            val = D{k, 2};
            if ischar(val) || isstring(val)
                val = str2double(val);
            end
            if isempty(val)
                val = NaN;
            end
            P.(SETTINGS{k, 1}) = val;
        end
        for k = 1:size(VEHICLE, 1)
            P.(VEHICLE{k, 1}) = S.car.(VEHICLE{k, 1});
        end
        X = getProc();
        for f = fieldnames(X)'
            P.(f{1}) = X.(f{1});
        end
    end

    % ---- 3.3 Saving and opening: Save, Save as, sessions, split files, cropped MF4 ----
    function setDirty(tf)
        S.dirty = tf;
        if ~isempty(S.session)
            [~, nm, ext] = fileparts(S.session);
        elseif ~isempty(S.file)
            [~, nm, ext] = fileparts(S.file);
        else
            nm = '';
            ext = '';
        end
        star = '';
        if tf
            star = ' *';
        end
        if isempty(nm)
            fig.Name = 'IMU Analyser';
        else
            fig.Name = ['IMU Analyser - ' nm ext star];
        end
    end

    function ok = okToDiscard()
        % Before closing or opening another file: offer to save unsaved edits
        ok = true;
        if ~S.dirty || isempty(S.res), return; end
        a = uiconfirm(fig, 'Save your changes (runs, lap line, plot tabs) first?', 'Unsaved changes', ...
            'Options', {'Save', 'Don''t save', 'Cancel'}, 'DefaultOption', 1, 'CancelOption', 3);
        switch a
            case 'Save'
                ok = onSave();
            case 'Cancel'
                ok = false;
        end
    end

    function onClose()
        if ~okToDiscard(), return; end
        if ~isempty(mapState.lapTimer) && isvalid(mapState.lapTimer)
            stop(mapState.lapTimer);
            delete(mapState.lapTimer);
        end
        % closed ones aren't in the window
        for q = 1:size(VIEWS, 1)
            delete(VIEWS{q, 2});
        end
        delete([fig setFig]);
    end

    function ok = onSave()
        % Save into the open session, or for an MF4 into <log>.splits.json
        ok = false;
        if isempty(S.res), return; end
        if ~isempty(S.session)
            ok = writeSession(S.session);
            where = S.session;
        else
            ok = saveSplitsTo(splitsFile(S.file), 1:size(S.seg.runs, 1));
            where = splitsFile(S.file);
        end
        if ok
            setDirty(false);
            [~, nm, ext] = fileparts(where);
            edMsg.Text = sprintf('Saved to %s.', [nm ext]);
        end
    end

    function onSaveAs()
        if isempty(S.res), return; end
        if ~isempty(tool.kind)
            endTool('');
        end
        if ~isempty(S.session)
            [p, base] = fileparts(S.session);
        else
            [p, base] = fileparts(S.file);
        end
        types = {'*.imusession', 'Session - opens in seconds, exactly as left (*.imusession)'; ...
                 '*.mf4', 'Cropped MF4, analyser channels only - small, quick to write (*.mf4)'; ...
                 '*.mf4', 'Cropped MF4, all channel groups - complete copy, takes a few minutes (*.mf4)'};
        [fn, fp, kind] = uiputfile(types, 'Save as', fullfile(p, base));
        figure(fig);
        if isequal(fn, 0), return; end
        out = fullfile(fp, fn);
        [~, ~, ext] = fileparts(fn);
        if strcmpi(ext, '.imusession')
            kind = 1;
        elseif strcmpi(ext, '.mf4') && kind == 1
            kind = 2;
        end
        if kind == 1
            if ~strcmpi(ext, '.imusession')
                out = [out '.imusession'];
            end
            if writeSession(out)
                S.session = out;
                showFile(out);
                setDirty(false);
                edMsg.Text = sprintf('Session saved: %s', fn);
            end
        else
            if ~strcmpi(ext, '.mf4')
                out = [out '.mf4'];
            end
            exportCroppedMf4(out, kind == 3);
        end
    end

    function ok = writeSession(out)
        % Everything needed to reopen exactly as now, without re-reading or
        % re-analysing the MF4: one MAT-file with a .imusession extension
        ok = false;
        dlg = uiprogressdlg(fig, 'Title', 'Saving session', 'Indeterminate', 'on');
        cleanup = onCleanup(@() close(dlg));
        seg = S.seg;
        seg.hand = zeros(0, 2);
        if ~isempty(S.handKey)
            seg.hand = [S.prep.t(S.handKey(:)), S.handVal(:)];
        end
        session = struct('format', 'IMUAnalyser session', 'version', 2 - S.oldData, 'saved', char(datetime('now')), ...
            'mf4', S.file, 'prep', S.prep, 'seg', seg, 'P', S.P, 'settingsTable', {setTable.Data}, ...
            'speedSource', speedDrop.Value, 'attitude', attDrop.Value, 'mapping', {mapTable.Data}, ...
            'groupList', {S.groupList}, 'splitNote', S.splitNote, 'selT', selIntervals(), 'selGroup', S.selGroup, ...
            'timeline', tlState.xl, 'mapView', mapState.view, 'openTabs', {openTabs()}, 'carKnown', S.carKnown);
        try
            save(out, 'session', '-mat', '-v7');
            ok = true;
        catch err
            delete(cleanup);
            uialert(fig, sprintf('Could not save %s:\n%s', out, err.message), 'Save failed');
        end
    end

    function openSession(f)
        dlg = uiprogressdlg(fig, 'Title', 'Opening session', 'Indeterminate', 'on');
        cleanup = onCleanup(@() close(dlg));
        try
            L = load(f, '-mat', 'session');
            X = L.session;
            assert(isfield(X, 'format') && strcmp(X.format, 'IMUAnalyser session'), 'not an IMU Analyser session file');
        catch err
            delete(cleanup);
            uialert(fig, sprintf('Could not open %s:\n%s', f, err.message), 'Open failed');
            return;
        end
        if isempty(S.session)                        % to go back to when an MF4 is opened next
            S.ownSettings = {setTable.Data, getProc()};
        end
        S.file = X.mf4;
        S.badSplits = false;
        S.oldData = X.version < 2;
        S.session = f;
        S.ds = [];
        S.cache = containers.Map();
        S.prep = X.prep;
        S.P = X.P;
        S.seg = upgradeSeg(X.seg);                   % older sessions: their one lap line, see imuSegment
        S.groupList = X.groupList;
        S.res = [];
        [~, nm, ext] = fileparts(f);
        S.splitNote = sprintf('Opened session %s (saved %s)', [nm ext], X.saved);
        % channels and settings added to the app since it was saved: not read
        % yet (see onAnalyse), and the default value
        M = initialMapData(ROLES);
        [had, at] = ismember(M(:, 1), X.mapping(:, 1));
        M(had, :) = X.mapping(at(had), :);
        mapTable.Data = M;
        T = setTable.Data;
        T(:, 2) = SETTINGS(:, 3);
        [had, at] = ismember(T(:, 1), X.settingsTable(:, 1));
        T(had, :) = X.settingsTable(at(had), :);
        setTable.Data = T;
        for q = 1:size(SETTINGS, 1)
            if ~isfield(S.P, SETTINGS{q, 1})
                S.P.(SETTINGS{q, 1}) = SETTINGS{q, 3};
            end
        end
        S.car = carFrom(S.P);
        for k = 1:size(VEHICLE, 1)
            S.P.(VEHICLE{k, 1}) = S.car.(VEHICLE{k, 1});
        end
        S.carKnown = isfield(X, 'carKnown') && X.carKnown;      % older sessions: asked by Analyse
        S.carAsked = false;
        S.carNew = false;
        S.clock = S.P.utcOffsetH;
        for q = 1:size(PROCESSING, 1)                           % the defaults for any it lacks
            if ~isfield(S.P, PROCESSING{q, 1}) || ~(S.P.(PROCESSING{q, 1}) >= 0)
                S.P.(PROCESSING{q, 1}) = PROCESSING{q, 3};
            end
        end
        setProc(S.P);
        speedDrop.Value = X.speedSource;
        attDrop.Value = X.attitude;
        resetForNewFile();
        S.selGroup = X.selGroup;
        mapState.view = X.mapView;
        if isfield(X, 'openTabs')
            restoreTabs(X.openTabs);
        elseif isfield(X, 'plotTabs')
            restoreTabs(X.plotTabs);
        end
        showFile(f);
        useSavedHandTimes();
        if ~runSegment(X.selT), return; end
        selectTreeNodes();
        if ~isempty(X.timeline)
            zoomTimeline(X.timeline);
        end
        fileLoaded();
        setDirty(false);
        showTab(tabRuns);
        if ~isfile(S.file)
            statusLbl.Text = [statusLbl.Text ' (MF4 not found: can''t re-analyse)'];
        end
        if S.oldData
            delete(cleanup);
            uialert(fig, ['This session was saved by an older version, which filled in missing readings (gaps in wheel speed, ', ...
                'GNSS speed and gyro). Those values are still in it. Press Analyse to read the MF4 again and leave the gaps ', ...
                'empty, then Save.'], 'Older session: press Analyse', 'Icon', 'warning');
        elseif isnan(S.P.wheelRadius) && any(isfinite(S.prep.vInv))
            delete(cleanup);
            uialert(fig, ['The wheel radius in this session was worked out from GNSS speed by an older version, not typed. ', ...
                'Press Analyse to type it, then Save.'], 'Older session: press Analyse', 'Icon', 'warning');
        end
    end

    function ok = saveSplitsTo(fname, rr)
        % <log>.splits.json for runs rr (rows of S.seg.runs): see writeSplitsFile
        ok = false;
        if S.badSplits && isfile(fname) && sameFile(fname, splitsFile(S.file))
            % it could not be read when the log was opened: keep it
            [moved, why] = copyfile(fname, [fname '.unreadable-' char(datetime('now', 'Format', 'yyyyMMdd-HHmmss'))]);
            if ~moved
                uialert(fig, sprintf('Not saved: the file that could not be read could not be kept first.\n%s', why), 'Save failed');
                return;
            end
            S.badSplits = false;
        end
        try
            car = [];
            if S.carKnown
                car = carFrom(S.P);                       % as analysed
            end
            writeSplitsFile(fname, S.seg, rr, S.res, S.prep.t, S.handKey, S.handVal, openTabs(), car, S.P.utcOffsetH);
            ok = true;
        catch err
            uialert(fig, sprintf('Could not save %s:\n%s', fname, err.message), 'Save failed');
        end
    end

    function exportCroppedMf4(out, allGroups)
        % A copy of the log with only the runs (plus a margin of parked time
        % either side, which the IMU levelling and gyro zero use), each
        % channel group kept with its name and the logger's own timestamps
        % (compressed), and a split file next to it so it opens with these
        % runs. allGroups = false: only the groups in the channel mapping.
        if isempty(S.ds)
            if ~isfile(S.file)
                uialert(fig, sprintf('The MF4 this came from is not at\n%s', S.file), 'MF4 not found');
                return;
            end
            S.ds = mdfDatastore(S.file);
        end
        if strcmpi(out, S.file) || sameFile(out, S.file)
            uialert(fig, 'Pick a new file name - the cropped copy can''t replace the log it is made from.', 'Same file');
            return;
        end
        rr = 1:size(S.seg.runs, 1);
        if ~isempty(S.sel) && numel(S.sel) < numel(rr)
            a = uiconfirm(fig, sprintf('Put all %d runs in the cropped MF4, or only the %d selected?', numel(rr), numel(S.sel)), ...
                'Cropped MF4', 'Options', {'All runs', 'Selected runs', 'Cancel'}, 'DefaultOption', 1, 'CancelOption', 3);
            if strcmp(a, 'Cancel'), return; end
            if strcmp(a, 'Selected runs')
                rr = S.sel;
            end
        end
        CG = S.ds.ChannelGroups;
        if ~allGroups                           % only the groups the analysis reads
            used = cell2mat(mapTable.Data(:, 3));
            CG = CG(ismember(CG.GroupNumber, used(isfinite(used))), :);
        end
        dlg = uiprogressdlg(fig, 'Title', 'Writing cropped MF4', 'Cancelable', 'on');
        cleanup = onCleanup(@() close(dlg));
        [nWritten, skipped, cancelled] = writeCroppedMf4(S.file, out, CG, S.seg.runs(rr, :), @showProgress);
        reset(S.ds);
        if cancelled
            delete(cleanup);
            edMsg.Text = 'Cropped MF4 cancelled.';
            return;
        end
        saveSplitsTo(splitsFile(out), rr);
        delete(cleanup);
        d = dir(out);
        d0 = dir(S.file);
        [~, sn, se] = fileparts(splitsFile(out));
        msg = sprintf(['Wrote %d channel groups, %d run(s): %.0f MB (the full log is %.0f MB).\n\n%s\n\n', ...
            'Its runs are in %s next to it - keep the two files together.\n\n', ...
            'Opening it re-analyses the data, and a few numbers can differ very slightly from the full log ', ...
            '(the IMU levelling and calibration see less parked data). A session file keeps them exactly.'], ...
            nWritten, numel(rr), d.bytes / 1e6, d0.bytes / 1e6, out, [sn se]);
        if ~isempty(skipped)
            msg = sprintf('%s\n\nSkipped %d group(s) that could not be copied:\n%s', msg, numel(skipped), strjoin(skipped, newline));
        end
        uialert(fig, msg, 'Cropped MF4 saved', 'Icon', 'success');
        edMsg.Text = 'Cropped MF4 saved.';

        function stop = showProgress(fraction, text)
            dlg.Value = fraction;
            dlg.Message = text;
            stop = dlg.CancelRequested;
        end
    end

    % ---- 3.4 Redrawing the tabs after an analysis ---------------------------
    % The Overview & runs tab always shows the whole session (S.res). The
    % other tabs show S.view: the analysis of only the runs selected in the
    % session tree. Those tabs are redrawn when they are opened (S.stale).
    function refreshAll()
        S.view = makeView();
        buildTree();
        drawEditor();
        logArea.Value = [S.res.log(:); {''; '~~ Channel groups in this file ~~'}; S.groupList(:)];
        markStale();
    end

    function markStale()
        S.stale = allViews();
        onTabChanged();
    end

    function v = allViews()
        v = [tabProc tabTrack tabGvsR tabApex tabGG tabLaps tabCorners plotTabs.tab];
    end

    function onTabChanged()
        tb = tabs.SelectedTab;
        drawTabBar();
        if tb == tabNew, return; end
        if tb == tabRuns && mapState.stale
            drawToolMap();
        end
        if ~isempty(S.view) && any(S.stale == tb)
            drawTab(tb);
        end
    end

    function drawTab(tb)
        % Draw one tab from S.view (the selected runs)
        S.stale(S.stale == tb) = [];
        V = S.view;
        if tb == tabProc
            drawProc();
        elseif tb == tabGvsR
            plotGvsR(axGR, V, S.P);
        elseif tb == tabApex
            plotApex(axApex, V, S.P);
        elseif tb == tabLaps
            hand = handFor(V);
            plotLapTimes(axLaps, V, hand);
            lapTable.Data = lapsTable(V, hand);
            fillColumns(lapTable, {'12x', '6x', '9x', '9x', '9x', '9x', '7x', '9x', '9x'});
            lapTable.ColumnEditable = strcmp(lapTable.Data.Properties.VariableNames, 'Hand_s');
        elseif tb == tabCorners
            S.cValid = cornerLapValid(V);
            onCornerRunPicked();
        elseif tb == tabGG
            prevGG = sameRun(ggRun, V);
            ggRun.Items = [{'Compare selected runs', 'All selected runs combined'}, V.runName(:)'];
            ggRun.ItemsData = num2cell([0 -1 1:numel(V.runName)]);
            ggRun.Value = prevGG;
            drawGG();
        elseif tb == tabTrack
            % every run can be drawn (whole run); laps are an option within it
            [ci, ck] = trackColourItems(V);
            prevC = colDrop.Value;
            colDrop.Items = ci;
            colDrop.ItemsData = ck;
            if ismember(prevC, ck)
                colDrop.Value = prevC;
            end
            n = numel(V.runName);
            if n == 0
                runDrop.Items = {'-'};
                runDrop.ItemsData = {0};
                lapDrop.Items = {'-'};
                lapDrop.ItemsData = {0};
                drawTrack();
            else
                prev = max(sameRun(runDrop, V), 1);
                runDrop.Items = V.runName(:)';
                runDrop.ItemsData = num2cell(1:n);
                runDrop.Value = prev;
                onRunPicked();
            end
        else
            k = findPlotTab(tb);
            if ~isempty(k)
                fillPlotTab(k);
                % selecting another run doesn't change it
                if ~plotIsCurrent(k)
                    drawPlotTab(k);
                end
            end
        end
    end

    function drawAllTabs()
        % Before exporting: make sure every open plot shows the current
        % selection (and the Corners filters, which the Excel file uses)
        if mapState.stale
            drawToolMap();
        end
        for tb = S.stale
            if isOpen(tb) || tb == tabCorners
                drawTab(tb);
            end
        end
    end

    function q = sameRun(drop, V)
        % Where the run chosen in a Run dropdown is among the runs of V (S.view has
        % only the selected ones, so its place changes): the one that overlaps it
        % most. 0 (= all runs) if it isn't there; -1 (all combined) stays -1.
        % drop.UserData = the log and run times that the dropdown lists now.
        q = 0;
        old = drop.UserData;
        v = drop.Value;
        T = [reshape(V.t(V.runStart), [], 1), reshape(V.t(V.runEnd), [], 1)];
        if isequal(v, -1)
            q = -1;
        elseif isnumeric(v) && v > 0 && ~isempty(T) && ~isempty(old) && strcmp(old.file, S.file) && v <= size(old.T, 1)
            [both, m] = max(min(T(:, 2), old.T(v, 2)) - max(T(:, 1), old.T(v, 1)));
            q = m * (both > 0);
        end
        drop.UserData = struct('file', S.file, 'T', T);
    end

    % ---- 3.5 Track map tab --------------------------------------------------
    function onRunPicked()
        % Fill the lap dropdown for the chosen run: "Whole run" (shown
        % first), then any laps found in it
        r = runDrop.Value;
        if ~isnumeric(r) || r == 0, return; end
        res = S.view;
        [items, data] = lapItems(res, r);
        lapDrop.Items = [{'Whole run'}, items];
        lapDrop.ItemsData = [{0}, data];
        lapDrop.Value = 0;
        drawTrack();
    end

    function onTurnMarkers()
        showTurnMarkers(axTrack, turnChk.Value);
    end

    function drawTrack()
        r = runDrop.Value;
        if isempty(S.view) || ~isnumeric(r) || r == 0
            resetAx(axTrack);
            title(axTrack, 'No runs selected');
            trackKey = {};
            return;
        end
        key = {S.resVer, S.sel, r, lapDrop.Value, S.view.runName{r}};
        if isequal(key, trackKey) && recolourTrack(axTrack, S.view, r, colDrop.Value), return; end    % only the colour changed
        plotTrack(axTrack, S.view, r, lapDrop.Value, colDrop.Value);
        showTurnMarkers(axTrack, turnChk.Value);
        trackKey = key;
    end

    % ---- 3.6 Lap times tab --------------------------------------------------
    % Hand times are stored against the sample where the lap starts, so they
    % stay with their lap whichever runs are selected.
    function h = handFor(V)
        h = NaN(size(V.laps, 1), 1);
        if isempty(S.handKey) || isempty(V.laps), return; end
        [hit, loc] = ismember(V.laps(:, LAP.startIdx), S.handKey);
        h(hit) = S.handVal(loc(hit));
    end

    function onHandEdit(src, evt)
        % A hand-timed lap time was typed into the Lap times table
        row = evt.Indices(1);
        val = evt.NewData;
        if ischar(val) || isstring(val)
            val = str2double(val);
        end
        if isempty(val)
            val = NaN;
        end
        typed = strtrim(num2str(evt.EditData));
        if ~(isfinite(val) && val > 0) && ~isempty(typed) && ~strcmpi(typed, 'NaN')     % an empty cell removes the time
            uialert(fig, sprintf('Could not read "%s" as a lap time. Type it in seconds, for example 65.2.', typed), 'Not a lap time');
            src.Data = lapsTable(S.view, handFor(S.view));
            return;
        end
        key = S.view.laps(row, LAP.startIdx);
        k = find(S.handKey == key, 1);
        remember('Hand lap time');
        if isempty(k)
            S.handKey(end + 1) = key;
            k = numel(S.handKey);
        end
        S.handVal(k) = val;
        setDirty(true);
        src.Data = lapsTable(S.view, handFor(S.view));
        plotLapTimes(axLaps, S.view, handFor(S.view));
    end

    % ---- 3.7 Session tree and selection -------------------------------------
    % S.sel = the selected runs (rows of S.seg.runs, = runs of S.res); empty
    % means the whole session. S.selGroup = name of the split group selected
    % as a whole ('' = none). A split group is the original of a run that was
    % split with "Keep original" ticked: selecting it selects all its parts.
    function r = selRuns()
        r = S.sel(:)';
        if isempty(r) && ~isempty(S.res)
            r = 1:numel(S.res.runName);
        end
    end

    function buildTree()
        delete(tree.Children);
        if isempty(S.res), return; end
        res = S.res;
        n = numel(res.runName);
        [~, base, ext] = fileparts(S.file);
        top = uitreenode(tree, 'Text', sprintf('%s   (%d runs)', [base ext], n), ...
            'NodeData', struct('kind', 'log', 'runs', zeros(1, 0)));
        grp = S.seg.group;
        done = false(n, 1);
        for r = 1:n
            if done(r), continue; end
            parent = top;
            if ~isempty(grp{r})
                members = find(strcmp(grp, grp{r}))';
                done(members) = true;
                t01 = [res.t(res.runStart(members(1))), res.t(res.runEnd(members(end)))];
                txt = sprintf('%s   %s-%s  (whole, %d parts)', grp{r}, clockStr(res, t01(1)), clockStr(res, t01(2)), numel(members));
                if strncmp(grp{r}, 'Stint ', 6)
                    txt = sprintf('%s  (whole, %d parts)', grp{r}, numel(members));
                end
                parent = uitreenode(top, 'Text', txt, 'NodeData', struct('kind', 'group', 'runs', members));
            else
                members = r;
            end
            for q = members
                uitreenode(parent, 'Text', runNodeText(q), 'NodeData', struct('kind', 'run', 'runs', q));
            end
            done(r) = true;
        end
        expand(tree, 'all');
        selectTreeNodes();
    end

    function txt = runNodeText(q)
        % Run q's line in the session tree: name, times, laps and best lap
        % (if it has any), top GNSS speed (wheelspin can't raise it)
        res = S.res;
        inRun = res.laps(:, LAP.run) == q;
        txt = sprintf('%s   %s-%s   ', res.runName{q}, clockStr(res, res.t(res.runStart(q))), ...
            clockStr(res, res.t(res.runEnd(q))));
        if any(inRun)
            txt = sprintf('%s%d laps, ', txt, nnz(inRun));
        end
        if res.bestLap(q) > 0
            txt = sprintf('%sbest %.2f s, ', txt, res.laps(inRun & res.laps(:, LAP.num) == res.bestLap(q), LAP.time));
        end
        txt = sprintf('%stop %.1f km/h', txt, max(res.vG(res.runStart(q):res.runEnd(q))) * 3.6);
    end

    function selectTreeNodes()
        % Show S.sel / S.selGroup as the tree's selection (no callback fires)
        if isempty(tree.Children), return; end
        top = tree.Children(1);
        if isempty(S.sel)
            tree.SelectedNodes = top;
            return;
        end
        pick = gobjects(0);
        for nd = top.Children(:)'
            d = nd.NodeData;
            if strcmp(d.kind, 'group')
                if ~isempty(S.selGroup) && strcmp(S.seg.group{d.runs(1)}, S.selGroup)
                    pick(end + 1) = nd;  %#ok<AGROW>
                    continue;
                end
                for c = nd.Children(:)'
                    if ismember(c.NodeData.runs, S.sel)
                        pick(end + 1) = c; %#ok<AGROW>
                    end
                end
            elseif ismember(d.runs, S.sel)
                pick(end + 1) = nd;  %#ok<AGROW>
            end
        end
        if isempty(pick)
            tree.SelectedNodes = top;
        else
            tree.SelectedNodes = pick;
        end
    end

    function onTreeSelect()
        if ~isempty(tool.kind)
            endTool('', false);
        end
        nodes = tree.SelectedNodes;
        runs = zeros(1, 0);
        whole = isempty(nodes);
        for q = 1:numel(nodes)
            d = nodes(q).NodeData;
            if strcmp(d.kind, 'log')
                whole = true;
                break;
            end
            runs = [runs, d.runs]; %#ok<AGROW>
        end
        S.selGroup = '';
        if whole
            S.sel = zeros(1, 0);
        else
            S.sel = unique(runs);
            if isscalar(nodes) && strcmp(nodes.NodeData.kind, 'group')
                S.selGroup = S.seg.group{runs(1)};
            end
        end
        applySelection(true);
    end

    function applySelection(zoomTo)
        % The selection changed: recut the view and update what shows it.
        % On Overview & runs the highlight, zoom and name appear first and the
        % map follows; on another tab the map (hidden) waits until it is seen.
        if isempty(S.res), return; end
        if lineDraw.step > 0                            % it was for the runs selected before
            onLineButton();
        end
        S.view = makeView();
        S.stale = allViews();
        mapState.stale = true;
        mapState.view = [];                             % the map fits the new runs, not a view zoomed to the old ones
        mapState.picks = mapState.picks + 1;
        pick = mapState.picks;
        if tlState.bars || barView()
            redrawTimeline();                           % the bars depend on what is selected
        elseif ~isempty(tlState.h)
            for q = 1:numel(tlState.h.patch)
                on = ismember(q, S.sel);
                set(tlState.h.patch(q), 'FaceAlpha', 0.12 + 0.22 * on, 'LineWidth', 0.5 + 1.5 * on);
            end
        end
        if zoomTo
            zoomToSelection();
        end
        showSelected();
        setHint();
        setEditorButtons();
        if tabs.SelectedTab == tabRuns
            drawnow;                                    % also lets a newer click in:
            if ~isvalid(fig) || pick ~= mapState.picks, return; end      % that one draws the map
        end
        onTabChanged();
    end

    function V = makeView()
        % S.res cut down to the selected runs (laps, corners, envelope... of
        % just those). The whole session needs no recut.
        n = numel(S.res.runName);
        if isempty(S.sel) || numel(S.sel) == n
            V = S.res;
            return;
        end
        % seen this selection since the runs last changed? (the 6 most recent
        % are kept; each holds a few full-length arrays, ~20 MB)
        key = mat2str(S.sel);
        hit = find(strcmp(S.viewKeys, key), 1);
        if ~isempty(hit)
            V = S.viewVals{hit};
            S.viewKeys(hit) = [];
            S.viewVals(hit) = [];
            % most recent first
            S.viewKeys = [{key}, S.viewKeys];
            S.viewVals = [{V}, S.viewVals];
            return;
        end
        segV = S.seg;
        segV.manual = true;
        segV.runs = S.seg.runs(S.sel, :);
        segV.runName = S.seg.runName(S.sel);
        segV.runLine = S.seg.runLine(S.sel, :);
        try
            V = imuSegment(S.prep, segV, S.P);
            V.log = S.res.log;
            V.runsByHand = S.res.runsByHand;
        catch err
            V = S.res;
            edMsg.Text = sprintf('Could not cut out the selected runs (%s): showing the whole session.', err.message);
            return;
        end
        S.viewKeys = [{key}, S.viewKeys(1:min(end, 5))];
        S.viewVals = [{V}, S.viewVals(1:min(end, 5))];
    end

    function zoomToSelection()
        if isempty(S.sel)
            zoomTimeline([]);
            return;
        end
        res = S.res;
        x = tToX(res, [min(res.t(res.runStart(S.sel))), max(res.t(res.runEnd(S.sel)))]);
        zoomTimeline(x(:)' + [-0.08 0.08] * max(diff(x), 1e-3));
    end

    function showSelected()
        % Name field and summary line for what is selected
        res = S.res;
        if isempty(res)
            selName.Value = '';
            selName.Enable = 'off';
            selInfo.Text = '';
            return;
        end
        r = selRuns();
        V = S.view;
        selName.Enable = isscalar(S.sel) || ~isempty(S.selGroup);
        if ~isempty(S.selGroup)
            selName.Value = S.selGroup;
            what = sprintf('Split group (%d parts)', numel(r));
        elseif isscalar(S.sel)
            selName.Value = res.runName{S.sel};
            what = 'This run';
        elseif isempty(S.sel)
            selName.Value = '';
            what = sprintf('Whole session (%d runs)', numel(r));
        else
            selName.Value = '';
            what = sprintf('%d runs', numel(r));
        end
        dur = sum(res.t(res.runEnd(r)) - res.t(res.runStart(r)));
        km = arrayfun(@(q) kmIn(res.t([res.runStart(q), res.runEnd(q)])), r);
        far = sprintf('%.2f km', sum(km, 'omitnan'));
        gone = nnz(isnan(km));                          % speed missing in part of the run: not guessed
        if gone > 0 && gone == numel(km)
            far = 'distance unknown (speed missing)';
        elseif gone > 0
            far = sprintf('%s without %d run(s) where speed is missing', far, gone);
        end
        txt = sprintf('%s: %s, %s, %d laps (%d valid)', what, durStr(dur), far, size(V.laps, 1), nnz(V.lapValid));
        good = find(V.lapValid);
        if ~isempty(good)
            [bt, k] = min(V.laps(good, LAP.time));
            k = good(k);
            txt = sprintf('%s, best %.2f s (%s lap %d)', txt, bt, V.runName{V.laps(k, LAP.run)}, V.laps(k, LAP.num));
        end
        selInfo.Text = sprintf('%s, %d corner passes', txt, size(V.corners, 1));
    end

    function km = kmIn(rng)
        % Distance driven between two logger times (km)
        res = S.res;
        ii = find(res.t >= rng(1) & res.t <= rng(2));
        km = 0;
        if numel(ii) > 1
            d = distanceAlong(res, ii);          % NaN if speed is missing there
            km = d(end) / 1000;
        end
    end

    % ---- 3.8 Run edits: rename, delete, merge, undo / redo ------------------
    % Every edit changes S.seg (run times, names, groups, lap line), then
    % commitEdit re-runs the fast half of the analysis, redraws, and marks
    % the edit as unsaved (Save writes it). selT = time ranges whose runs
    % should be selected afterwards (empty = whole session).
    function commitEdit(runsChanged, selT)
        if nargin < 2
            selT = selIntervals();
        end
        if runsChanged
            S.seg.manual = true;
            tidyRuns();
        end
        if runSegment(selT)
            setDirty(true);
        else
            drawEditor();
        end
        showTab(tabRuns);
    end

    function T = selIntervals()
        T = zeros(0, 2);
        if ~isempty(S.sel)
            T = S.seg.runs(S.sel, :);
        end
    end

    function tidyRuns()
        % Put the runs in time order; runs still called "Run <n>" are
        % renumbered, names the user typed are kept. A split group with
        % fewer than two parts left is dissolved.
        n = size(S.seg.runs, 1);
        if numel(S.seg.group) ~= n
            S.seg.group = repmat({''}, n, 1);
        end
        if size(S.seg.runLine, 1) ~= n
            S.seg.runLine = NaN(n, 4);
        end
        [~, o] = sort(S.seg.runs(:, 1));
        S.seg.runs = S.seg.runs(o, :);
        S.seg.runName = S.seg.runName(o);
        S.seg.group = S.seg.group(o);
        S.seg.runLine = S.seg.runLine(o, :);
        for r = 1:n
            if isempty(S.seg.runName{r}) || ~isempty(regexp(S.seg.runName{r}, '^Run \d+$', 'once'))
                S.seg.runName{r} = sprintf('Run %d', r);
            end
            if ~isempty(S.seg.group{r}) && nnz(strcmp(S.seg.group, S.seg.group{r})) < 2
                if strcmp(S.selGroup, S.seg.group{r})
                    S.selGroup = '';
                end
                S.seg.group{r} = '';
            end
        end
    end

    function g = uniqueGroupName(g)
        base = g;
        k = 2;
        while any(strcmp(S.seg.group, g))
            g = sprintf('%s (%d)', base, k);
            k = k + 1;
        end
    end

    function onRename(val)
        % Name typed for the selected run or split group
        val = strtrim(char(val));
        if ~isempty(S.selGroup)
            if isempty(val) || strcmp(val, S.selGroup)
                showSelected();
                return;
            end
            val = uniqueGroupName(val);
            remember('Rename');
            S.seg.group(strcmp(S.seg.group, S.selGroup)) = {val};
            S.selGroup = val;
            % nothing else depends on a group's name
            buildTree();
            showSelected();
            S.stale = allViews();
            onTabChanged();
            setDirty(true);
            return;
        elseif isscalar(S.sel)
            % not changed
            if strcmp(val, S.res.runName{S.sel})
                showSelected();
                return;
            end
            isDefault = isempty(val) || ~isempty(regexp(val, '^Run \d+$', 'once'));
            if isDefault && strcmp(S.res.runName{S.sel}, sprintf('Run %d', S.sel))
                showSelected();
                edMsg.Text = sprintf('"Run" and a number always follows the run order, so this stays Run %d.', S.sel);
                return;
            end
            remember('Rename');
            if ~isDefault
                % a default name ("Run 3") follows the run order: see runSegment
                renameRun(S.sel, val);
                return;
            end
            S.seg.runName{S.sel} = val;
        else
            return;
        end
        commitEdit(false);
    end

    function renameRun(r, val)
        % A new name for run r. Only names change, so the runs, laps and
        % corners aren't worked out again (commitEdit would re-run the analysis)
        S.seg.runName{r} = val;
        S.res.runName{r} = val;
        for q = 1:numel(S.viewKeys)                      % remembered views that include the run
            sel = sscanf(regexprep(S.viewKeys{q}, '[\[\]]', ' '), '%d')';
            S.viewVals{q}.runName(sel == r) = {val};
        end
        S.view = makeView();
        for nd = findall(tree, 'Type', 'uitreenode')'
            if strcmp(nd.NodeData.kind, 'run') && isequal(nd.NodeData.runs, r)
                nd.Text = runNodeText(r);
            end
        end
        showSelected();
        % run names on the timeline, and the map's title
        redrawTimeline();
        drawToolMap();
        % names in the other tabs: redrawn when opened
        S.stale = allViews();
        onTabChanged();
        setDirty(true);
    end

    function onDeleteRuns()
        r = S.sel;
        if isempty(r)
            edMsg.Text = 'Select the runs to delete in the tree.';
            return;
        end
        everyRun = numel(r) == size(S.seg.runs, 1);
        if everyRun
            ok = uiconfirm(fig, ['Delete every run? The app needs at least one, so this starts again with one run per ', ...
                'logged stretch. Your run names and edits are lost.'], 'Delete every run', ...
                'Options', {'Delete and start again', 'Cancel'}, 'DefaultOption', 2, 'CancelOption', 2);
            if strcmp(ok, 'Cancel'), return; end
            remember('Delete every run');
            S.seg.runs = zeros(0, 2);
            S.seg.runName = cell(0, 1);
            S.seg.group = cell(0, 1);
            S.seg.runLine = zeros(0, 4);
            S.seg.manual = false;
            S.sel = zeros(1, 0);
            S.selGroup = '';
            commitEdit(false);
            edMsg.Text = sprintf('Started again: %d run(s), one per logged stretch.', numel(S.res.runName));
            return;
        end
        if numel(r) > 1
            ok = uiconfirm(fig, sprintf('Delete %d runs? Their time will count as parked.', numel(r)), 'Delete runs', ...
                'Options', {'Delete', 'Cancel'}, 'DefaultOption', 2, 'CancelOption', 2);
            if ~strcmp(ok, 'Delete'), return; end
        end
        remember('Delete');
        S.seg.runs(r, :) = [];
        S.seg.runName(r) = [];
        S.seg.group(r) = [];
        S.seg.runLine(r, :) = [];
        S.selGroup = '';
        commitEdit(true, zeros(0, 2));
        edMsg.Text = sprintf('%d run(s) deleted (their time now counts as parked).', numel(r));
    end

    function onMergeRuns()
        r = S.sel;
        if numel(r) < 2
            edMsg.Text = 'Select two or more runs (Ctrl-click in the tree), or a split group, to merge.';
            return;
        end
        remember('Merge');
        R = S.seg.runs;
        span = [min(R(r, 1)), max(R(r, 2))];
        inside = find(R(:, 1) < span(2) & R(:, 2) > span(1));     % includes any runs in between
        k = inside(1);
        g = unique(S.seg.group(inside));
        if isscalar(g)
            g = g{1};
        else
            g = '';
        end
        if ~isempty(g) && nnz(strcmp(S.seg.group, g)) == numel(inside)
            % a whole split group merged back: the run gets the group's name
            if strncmp(g, 'Stint ', 6)
                S.seg.runName{k} = '';
            else
                S.seg.runName{k} = g;
            end
            g = '';
        end
        S.seg.runs(k, :) = span;
        S.seg.group{k} = g;
        withLine = inside(isfinite(S.seg.runLine(inside, 1)));     % the merged run keeps the first lap line among them
        if ~isempty(withLine)
            S.seg.runLine(k, :) = S.seg.runLine(withLine(1), :);
        end
        drop = setdiff(inside, k);
        S.seg.runs(drop, :) = [];
        S.seg.runName(drop) = [];
        S.seg.group(drop) = [];
        S.seg.runLine(drop, :) = [];
        S.selGroup = '';
        commitEdit(true, span);
        msg = sprintf('%d runs merged.', numel(inside));
        if numel(inside) > numel(r)
            msg = [msg ' (including the runs in between)'];
        end
        edMsg.Text = msg;
    end

    % Undo / Redo: before an edit, remember() keeps the state it changes;
    % Undo puts the last one back (and keeps the state it replaces for Redo)
    function remember(what)
        if isempty(S.res), return; end
        editHist.undo{end + 1} = snapshot(what);
        if numel(editHist.undo) > editHist.max
            editHist.undo(1) = [];
        end
        editHist.redo = {};
        setEditorButtons();
    end

    function s = snapshot(what)
        % What an edit can change: the runs, names, groups and lap line
        % (S.seg), hand lap times, and which runs are selected
        s = struct('what', what, 'seg', S.seg, 'handKey', S.handKey, 'handVal', S.handVal, ...
            'selT', selIntervals(), 'selGroup', S.selGroup);
    end

    function onUndo(), stepHistory('undo', 'redo', 'Undone'); end
    function onRedo(), stepHistory('redo', 'undo', 'Redone'); end

    function stepHistory(from, to, verb)
        % Undo (from = 'undo', to = 'redo') or Redo (the other way round)
        if isempty(S.res) || isempty(editHist.(from)), return; end
        if ~isempty(tool.kind)
            endTool('');
        end
        if lineDraw.step > 0
            onLineButton();
        end
        s = editHist.(from){end};
        editHist.(from)(end) = [];
        editHist.(to){end + 1} = snapshot(s.what);
        sameRuns = isequaln(s.seg, S.seg);
        S.seg = s.seg;
        S.handKey = s.handKey;
        S.handVal = s.handVal;
        S.selGroup = s.selGroup;
        if sameRuns
            % only hand lap times: nothing to re-cut
            S.sel = runsIn(s.selT);
            selectTreeNodes();
            applySelection(false);
        elseif ~runSegment(s.selT)
            drawEditor();
        end
        setDirty(true);
        setEditorButtons();
        edMsg.Text = sprintf('%s: %s.', verb, s.what);
    end

    % ---- 3.9 Run tools: Crop, Split, Add run --------------------------------
    % Like Tire Manager's Edit Data tools: pick a tool, adjust it on the
    % preview (or type values), and nothing changes until Apply. The open
    % tool's state is in the struct "tool" (its fields are described where
    % it is created, at the end of section 2).
    function startTool(kind)
        if isempty(S.res) || ~isempty(tool.kind), return; end
        if lineDraw.step > 0
            onLineButton();
        end
        res = S.res;
        R = S.seg.runs;
        tEnds = res.t([1 end])';
        if any(strcmp(kind, {'crop', 'split'}))
            if ~isscalar(S.sel)
                edMsg.Text = sprintf('Select one run in the tree to %s it.', kind);
                return;
            end
            r = S.sel;
        else
            r = 0;
        end
        tool.kind = kind;
        tool.run = r;
        tool.pts = zeros(1, 0);
        tool.drag = 0;
        switch kind
            case 'crop'
                tool.rng = R(r, :);
                lo = tEnds(1);
                if r > 1
                    lo = R(r - 1, 2);
                end
                hi = tEnds(2);
                if r < size(R, 1)
                    hi = R(r + 1, 1);
                end
                tool.lim = [lo hi];
                pad = max(60, 0.25 * diff(R(r, :)));
                % ends go between bars: room for them matters more
                if barView()
                    pad = 0.03 * diff(R(r, :));
                end
                zoomTimeline(tToX(res, R(r, :) + [-pad pad]));
                cropTitle.Text = sprintf('Crop %s', res.runName{r});
                cropTitle.Tooltip = cropTitle.Text;
            case 'split'
                tool.rng = R(r, :);
                tool.lim = R(r, :);
                zoomTimeline(tToX(res, R(r, :) + [-1 1] * 0.05 * diff(R(r, :))));
                splitTitle.Text = sprintf('Split %s', res.runName{r});
            case 'add'
                % start from the free time around the middle of the view
                c = xToT(res, mean(axTl.XLim));
                k = find(R(:, 1) <= c & R(:, 2) >= c, 1);
                while ~isempty(k)                      % inside a run: go to the end of it
                    c = R(k, 2) + 0.01;                % (and of any run touching it)
                    k = find(R(:, 1) <= c & R(:, 2) >= c, 1);
                end
                lo = max([tEnds(1); R(R(:, 2) <= c, 2)]);
                hi = min([tEnds(2); R(R(:, 1) >= c, 1)]);
                if hi - lo < 2
                    tool.kind = '';
                    edMsg.Text = 'No parked time here to make a run from - scroll the timeline to a gap between runs.';
                    return;
                end
                tool.lim = [lo hi];
                v = xToT(res, axTl.XLim);
                tool.rng = [max(lo, v(1)), min(hi, v(2))];
                % the gap is off screen: use all of it
                if diff(tool.rng) < 2
                    tool.rng = [lo hi];
                end
                tool.rng = tool.rng + [0.1 -0.1] * diff(tool.rng);
                zoomTimeline(tToX(res, [min(lo, tool.rng(1)), max(hi, tool.rng(2))] + [-0.15 0.15] * (hi - lo)));
                cropTitle.Text = 'Add a run';
        end
        idleRow.Visible = 'off';
        twoEnds = any(strcmp(kind, {'crop', 'add'}));
        cropRow.Visible = twoEnds;
        lapEndsBtn.Enable = strcmp(kind, 'crop');
        if twoEnds
            tool.end = 1;
            mapState.view = [];
        end
        % Add run needs the speed: parked time has no laps
        if tlState.bars ~= barView()
            redrawTimeline();
        end
        splitRow.Visible = strcmp(kind, 'split');
        edMsg.Text = '';
        refreshTool();
        setEditorButtons();
    end

    function endTool(msg, redraw)
        % Close the open tool. redraw = false when the caller redraws the
        % timeline and map itself straight after (Apply re-analyses, which
        % redraws both; a new selection redraws what it changes)
        tool.kind = '';
        tool.drag = 0;
        delete(tool.ov(isgraphics(tool.ov)));
        tool.ov = gobjects(0);
        idleRow.Visible = 'on';
        cropRow.Visible = 'off';
        splitRow.Visible = 'off';
        edMsg.Text = msg;
        if nargin < 2 || redraw
            if tlState.bars ~= barView()
                redrawTimeline();
            end
            drawToolMap();
        end
        setHint();
        setEditorButtons();
    end

    function refreshTool()
        % Redraw the tool's preview, fields, summary and map
        drawToolOverlay();
        updateToolInfo();
        drawToolMap();
        setHint();
    end

    function setEnd(k)
        % Remember which end was moved last: the map shows that one
        % fit the map to the other end
        if k ~= tool.end
            mapState.view = [];
        end
        tool.end = k;
    end

    function onAutoEnds(how)
        % Trim to driving / Whole laps: move both ends in, to check and Apply
        if strcmp(how, 'laps')
            [rng, kept, n] = wholeLapEnds(S.res, S.prep, S.P, S.seg.runLine(tool.run, :), tool.rng);
            if n == 0
                cropInfo.Text = 'No valid lap inside the range.';
                return;
            end
            msg = sprintf('Keeps all %d valid laps.', n);
            if kept < n
                msg = sprintf('Keeps %d of %d valid laps.', kept, n);
            end
        else
            rng = drivingEnds(S.res, tool.rng);
            cut = [rng(1) - tool.rng(1), tool.rng(2) - rng(2)];
            msg = sprintf('%.1f s off the start, %.1f s off the end.', cut);
            if ~any(cut > 0)
                msg = 'Nothing to trim: driving at both ends.';
            end
        end
        tool.rng = rng;
        zoomTimeline(tToX(S.res, rng + [-0.1 0.1] * diff(rng)));
        refreshTool();
        cropInfo.Text = msg;                             % until an end is moved
    end

    function onToolField(k, val)
        % A start / end time typed into the Crop or Add run fields
        if isempty(tool.kind), return; end
        t = parseClock(S.res, val);
        if isnan(t)
            fmt = 'HH:MM:SS (time of day)';
            if ~S.res.clockOK
                fmt = 'seconds from the start of the log';
            end
            uialert(fig, sprintf('Could not read "%s" as a time. Type it as %s.', char(string(val)), fmt), 'Not a time');
            updateToolInfo();
            return;
        end
        tool.rng(k) = t;
        clampRange();
        setEnd(k);
        refreshTool();
    end

    function clampRange()
        tool.rng = sort(min(max(tool.rng, tool.lim(1)), tool.lim(2)));
    end

    function onSplitHow()
        splitGap.Enable = strcmp(splitHow.Value, 'stops');
        if strcmp(tool.kind, 'split')
            refreshTool();
        end
    end

    function P = toolPieces()
        % [start end] of each run the Split tool would make
        if strcmp(splitHow.Value, 'click')
            pts = tool.pts(tool.pts > tool.rng(1) & tool.pts < tool.rng(2));     % only points inside the run
            e = [tool.rng(1), sort(pts), tool.rng(2)];
            P = [e(1:end - 1)', e(2:end)'];
        else
            % the moving stretches between stops longer than the time given
            res = S.res;
            ii = (res.runStart(tool.run):res.runEnd(tool.run))';
            mv = ii(res.vG(ii) > 1);
            if isempty(mv)
                P = zeros(0, 2);
                return;
            end
            gaps = find(diff(res.t(mv)) > splitGap.Value);
            P = [res.t(mv([1; gaps + 1])), res.t(mv([gaps; numel(mv)]))];
        end
        P = P(P(:, 2) - P(:, 1) >= 1, :);
    end

    function drawToolOverlay()
        % The tool's preview on the timeline: orange band and ends for crop /
        % add, coloured pieces and split lines for split
        delete(tool.ov(isgraphics(tool.ov)));
        tool.ov = gobjects(0);
        if isempty(tool.kind) || isempty(S.res), return; end
        yl = axTl.YLim;
        res = S.res;
        c = [0.85 0.33 0.1];
        if any(strcmp(tool.kind, {'crop', 'add'}))
            x = tToX(res, tool.rng);
            if tlState.bars                                  % fade the laps that go, rather than tint the ones that stay
                tool.ov(1) = patch(axTl, bandX(), repmat(yl([1 1 2 2])', 1, 2), axTl.Color, 'FaceAlpha', 0.7, 'EdgeColor', 'none');
            else
                tool.ov(1) = patch(axTl, bandX(), yl([1 1 2 2]), c, 'FaceAlpha', 0.22, 'EdgeColor', 'none');
            end
            tool.ov(2) = plot(axTl, x([1 1]), yl, '-', 'Color', c, 'LineWidth', 2.5);
            tool.ov(3) = plot(axTl, x([2 2]), yl, '-', 'Color', c, 'LineWidth', 2.5);
        else
            P = toolPieces();
            cols = [0.2 0.6 0.3; 0.55 0.3 0.7];
            for q = 1:size(P, 1)
                x = tToX(res, P(q, :));
                tool.ov(end + 1) = patch(axTl, x([1 2 2 1]), yl([1 1 2 2]), cols(mod(q - 1, 2) + 1, :), ...
                    'FaceAlpha', 0.3, 'EdgeColor', 'none');
                tool.ov(end + 1) = text(axTl, mean(x), yl(2) * 0.6, char('a' + q - 1), 'HorizontalAlignment', 'center', ...
                    'FontWeight', 'bold', 'FontSize', 13, 'Clipping', 'on');
            end
            if strcmp(splitHow.Value, 'click')
                for p = tool.pts
                    tool.ov(end + 1) = plot(axTl, tToX(res, [p p]), yl, '-', 'Color', c, 'LineWidth', 2.5);
                end
            end
        end
        set(tool.ov, 'HitTest', 'off', 'PickableParts', 'none');
    end

    function X = bandX()
        % x of the crop / add shading: the range itself, or on the lap bars
        % the parts of the run either side of it
        x = tToX(S.res, tool.rng);
        if tlState.bars
            e = tToX(S.res, S.seg.runs(tool.run, :));
            X = [min(e(1), x(1)), x(2); x(1), max(e(2), x(2))];
            X = X([1 2 2 1], :);
        else
            X = x([1 2 2 1]);
        end
    end

    function updateToolInfo()
        if isempty(tool.kind), return; end
        res = S.res;
        if any(strcmp(tool.kind, {'crop', 'add'}))
            cropStart.Value = char(clockStr(res, tool.rng(1)));
            cropEnd.Value = char(clockStr(res, tool.rng(2)));
            if tlState.bars
                [t0, ~, nums] = lapsInside(res, tool.rng);
                cropInfo.Text = 'No whole lap inside';
                if ~isempty(nums)
                    cropInfo.Text = sprintf('Laps %d to %d (%d valid), %s', min(nums), max(nums), numel(t0), durStr(diff(tool.rng)));
                end
            else
                far = sprintf('%.2f km driven', kmIn(tool.rng));
                if startsWith(far, 'NaN')
                    far = 'distance unknown (speed missing)';
                end
                cropInfo.Text = sprintf('%s long, %s', durStr(diff(tool.rng)), far);
            end
        else
            P = toolPieces();
            n = size(P, 1);
            if n < 2 && strcmp(splitHow.Value, 'click')
                splitInfo.Text = 'Click on the preview to place split points.';
            elseif n < 2
                splitInfo.Text = sprintf('No stop longer than %g s in this run.', splitGap.Value);
            else
                parts = arrayfun(@(q) sprintf('%c %s', 'a' + q - 1, durStr(P(q, 2) - P(q, 1))), 1:n, 'UniformOutput', false);
                splitInfo.Text = sprintf('%d runs: %s', n, strjoin(parts, ', '));
            end
        end
    end

    function setHint()
        switch tool.kind
            case 'crop'
                t = 'Drag the orange ends, or type the times  ·  the map shows the end you moved last  ·  then Apply (Esc cancels)';
                if tlState.bars
                    t = 'Drag the orange ends to the first and last lap to keep  ·  the map shows the lap at that end  ·  then Apply (Esc cancels)';
                end
            case 'add'
                t = 'Drag the orange ends over the stretch to make into a run, or type the times. Then Apply  ·  Esc cancels  ·  scroll to zoom';
            case 'split'
                if strcmp(splitHow.Value, 'click')
                    t = 'Click to add a split point, drag to move one, right-click to remove one. Then Apply  ·  Esc cancels';
                else
                    t = 'The new runs are the moving stretches between stops longer than the time given. Apply to split  ·  Esc cancels';
                end
                if lapsOnMap()
                    t = [t '  ·  point at a lap to see it on the map'];
                end
            otherwise
                t = ['Select runs in the tree or click them on the timeline (Shift-click for several)  ·  scroll to zoom  ·  ', ...
                    'hover to see the car on the map  ·  map: drag to move, scroll to zoom, double-click to fit'];
                if tlState.bars
                    t = 'Point at a bar to see that lap on the map  ·  scroll to zoom  ·  map: drag to move, scroll to zoom, double-click to fit';
                elseif lapsOnMap()
                    t = 'Point at a lap to see it on the map (white band)  ·  scroll to zoom  ·  map: drag to move, scroll to zoom, double-click to fit';
                end
        end
        edHint.Text = t;
    end

    function t = snapToLap(t, k)
        % On the lap bars, end k of a crop goes between laps (or to the
        % run's own ends). Outside the run it goes where it is put.
        R = S.seg.runs(tool.run, :);
        if t >= R(1) && t <= R(2)
            L = S.res.laps(S.res.laps(:, LAP.run) == tool.run, :);
            e = [R(:); reshape(S.res.t(L(:, [LAP.startIdx, LAP.endIdx])), [], 1)];
            if k == 1
                e = e(e < tool.rng(2) - 1);
            else
                e = e(e > tool.rng(1) + 1);
            end
            if isempty(e)
                t = tool.rng(k);
                return;
            end
            [~, q] = min(abs(e - t));
            t = e(q);
        end
        if k == 1
            t = min(t, tool.rng(2) - 1);
        else
            t = max(t, tool.rng(1) + 1);
        end
        t = min(max(t, tool.lim(1)), tool.lim(2));
    end

    function [rng, kept, n] = barCrop()
        % The crop on the lap bars, with a little slack at ends that are
        % exactly between laps, so that cutting the run again finds the same
        % laps: n valid laps chosen, kept left afterwards
        rng = tool.rng;
        R = S.seg.runs(tool.run, :);
        want = lapsInside(S.res, rng);
        n = numel(want);
        kept = n;
        e = reshape(S.res.t(S.res.laps(S.res.laps(:, LAP.run) == tool.run, [LAP.startIdx, LAP.endIdx])), [], 1);
        on = [any(abs(e - rng(1)) < 0.02), any(abs(e - rng(2)) < 0.02)];
        if n == 0 || isequal(rng, R), return; end
        [rng, kept] = safeLapEnds(S.prep, S.P, S.seg.runLine(tool.run, :), want, rng, [min(R(1), rng(1)), max(R(2), rng(2))], on);
    end

    function applyTool()
        if isempty(tool.kind), return; end
        R = S.seg.runs;
        r = tool.run;
        switch tool.kind
            case 'crop'
                rng = sort(tool.rng);
                note = '';
                if diff(rng) < 1
                    edMsg.Text = 'A run must be at least 1 s long.';
                    return;
                end
                if tlState.bars
                    [rng, kept, n] = barCrop();
                    if kept < n
                        note = sprintf(' %d of %d valid laps kept.', kept, n);
                    end
                end
                remember('Crop');
                % keep cutting laps where they were cut: from the first one left
                L = S.res.laps(S.res.laps(:, LAP.run) == r, :);
                t0 = reshape(S.res.t(L(:, LAP.startIdx)), [], 1);
                t0 = t0(t0 >= rng(1) & reshape(S.res.t(L(:, LAP.endIdx)), [], 1) <= rng(2));
                old = S.seg.lapStarts >= R(r, 1) & S.seg.lapStarts <= R(r, 2);
                if ~isempty(t0)
                    S.seg.lapStarts = [S.seg.lapStarts(~old); t0(1)];
                end
                S.seg.runs(r, :) = rng;
                endTool('', false);
                commitEdit(true, rng);
                edMsg.Text = ['Run cropped.' note S.dropNote];
            case 'add'
                rng = sort(tool.rng);
                tMid = mean(rng);                       % keep clear of the neighbouring runs
                before = R(:, 2) <= tMid;
                after = R(:, 1) >= tMid;
                if any(before)
                    rng(1) = max(rng(1), max(R(before, 2)));
                end
                if any(after)
                    rng(2) = min(rng(2), min(R(after, 1)));
                end
                if diff(rng) < 1 || any(R(:, 1) < tMid & R(:, 2) > tMid)
                    edMsg.Text = 'That stretch is inside an existing run.';
                    return;
                end
                remember('Add run');
                S.seg.runs(end + 1, :) = rng;
                S.seg.runName{end + 1, 1} = '';
                S.seg.group{end + 1, 1} = '';
                S.seg.runLine(end + 1, :) = NaN;
                S.selGroup = '';
                endTool('', false);
                commitEdit(true, rng);
                % else runSegment said why it was dropped
                if ~isempty(S.sel)
                    edMsg.Text = 'Run added.';
                end
            case 'split'
                P = toolPieces();
                n = size(P, 1);
                if n < 2
                    edMsg.Text = 'Nothing to split yet - place at least one split point.';
                    return;
                end
                remember('Split');
                nm = S.seg.runName{r};
                g = S.seg.group{r};
                isDefault = isempty(nm) || ~isempty(regexp(nm, '^Run \d+$', 'once'));
                names = repmat({''}, n, 1);
                if ~isDefault
                    names = arrayfun(@(q) sprintf('%s %c', nm, 'a' + q - 1), (1:n)', 'UniformOutput', false);
                end
                if isempty(g) && keepChk.Value
                    if isDefault
                        g = sprintf('Stint %s-%s', clockStr(S.res, R(r, 1)), clockStr(S.res, R(r, 2)));
                    else
                        g = nm;
                    end
                    g = uniqueGroupName(g);
                end
                S.seg.runs = [R(1:r - 1, :); P; R(r + 1:end, :)];
                S.seg.runName = [S.seg.runName(1:r - 1); names; S.seg.runName(r + 1:end)];
                S.seg.group = [S.seg.group(1:r - 1); repmat({g}, n, 1); S.seg.group(r + 1:end)];
                S.seg.runLine = [S.seg.runLine(1:r - 1, :); repmat(S.seg.runLine(r, :), n, 1); S.seg.runLine(r + 1:end, :)];
                if keepChk.Value
                    S.selGroup = g;
                else
                    S.selGroup = '';
                end
                endTool('', false);
                commitEdit(true, R(r, :));
                edMsg.Text = [sprintf('%s split into %d runs.', nm, n) S.dropNote];
        end
    end

    % ---- 3.10 Lap line ------------------------------------------------------
    function onLineButton()
        % Start (or cancel) drawing the lap line on the map. It is for the
        % selected runs, or every run when the whole session is selected:
        % each run has its own (S.seg.runLine)
        if isempty(S.res) || ~isempty(tool.kind), return; end
        if lineDraw.step > 0
            stopLineDraw();
            edMsg.Text = 'Lap line cancelled.';
        else
            lineDraw.step = 1;
            lineDraw.pt = [];
            edMsg.Text = sprintf('Lap line for %s: click the first end on the map (either side of the track).', lineRunsText());
        end
        setEditorButtons();
    end

    function stopLineDraw()
        lineDraw.step = 0;
        delete(lineDraw.marks(isgraphics(lineDraw.marks)));
        lineDraw.marks = [];
    end

    function placeLinePoint(x, y)
        if lineDraw.step == 1
            lineDraw.pt = [x y];
            lineDraw.step = 2;
            lineDraw.marks = plot(axMap, x, y, 'r+', 'MarkerSize', 14, 'LineWidth', 2, 'HitTest', 'off');
            edMsg.Text = 'Now click the other end of the lap line.';
            return;
        end
        L = [lineDraw.pt; x y];
        stopLineDraw();
        if norm(diff(L)) < 1
            edMsg.Text = 'The two ends were less than 1 m apart - press Draw lap line to try again.';
            setEditorButtons();
            return;
        end
        rr = lineRuns();
        who = lineRunsText();
        remember('Lap line');
        ll = xyToLatLon(L, S.res.posOrigin);
        S.seg.runLine(rr, :) = repmat(reshape(ll', 1, 4), numel(rr), 1);
        commitEdit(false);
        % runs that cross it: laps cut at the line (the rest keep gyro laps, or skidpad circles)
        crossed = unique(S.res.laps(S.res.laps(:, LAP.src) == 2, LAP.run));
        n = nnz(ismember(rr, crossed));
        if n == numel(rr)
            edMsg.Text = sprintf('Lap line set for %s (%.0f m long): laps are cut where the car crosses it.', who, norm(diff(L)));
        elseif isscalar(rr)
            edMsg.Text = sprintf(['Lap line set for %s, but the car doesn''t cross it twice in that run: ', ...
                'its laps stay cut from the gyro heading (or skidpad circles).'], who);
        else
            edMsg.Text = sprintf(['Lap line set for %s; %d of %d cross it twice and are cut there. ', ...
                'The rest keep their gyro laps (or skidpad circles).'], who, n, numel(rr));
        end
    end

    function rr = lineRuns()
        % The runs a lap line is drawn or cleared for: the selected ones, or all
        rr = S.sel;
        if isempty(rr)
            rr = 1:size(S.seg.runs, 1);
        end
    end

    function s = lineRunsText()
        if isempty(S.sel)
            s = 'every run';
        elseif isscalar(S.sel)
            s = S.res.runName{S.sel};
        else
            s = sprintf('the %d selected runs', numel(S.sel));
        end
    end

    function onClearLine()
        % Remove the lap line of the selected runs (or of every run)
        rr = lineRuns();
        if ~any(isfinite(S.seg.runLine(rr, 1))), return; end
        who = lineRunsText();
        remember('Clear lap line');
        S.seg.runLine(rr, :) = NaN;
        commitEdit(false);
        edMsg.Text = sprintf('Lap line removed for %s: laps are cut from the gyro heading.', who);
    end

    % ---- 3.11 Overview & runs: timeline -------------------------------------
    function drawEditor()
        % Timeline + map on the Overview & runs tab
        if isempty(S.res), return; end
        hasInv = any(isfinite(S.res.vInv));
        names = {'Lap times', 'GNSS speed', 'Inverter speed', 'Both speeds'};
        vals = {'laps', 'gnss', 'inv', 'both'};
        n = 2 + 2 * hasInv;                             % no inverter speed in this log: not offered
        if numel(tlSpeed.Items) ~= n
            set(tlSpeed, 'Items', names(1:n), 'ItemsData', vals(1:n));
        end
        redrawTimeline();
        stopLineDraw();                                 % the runs it was for have changed
        drawToolMap();
        showSelected();
        setHint();
        setEditorButtons();
    end

    function onTimelineView()
        % Lap times / speed dropdown
        if isempty(S.res), return; end
        redrawTimeline();
        drawToolMap();
        setHint();
        setEditorButtons();
    end

    function redrawTimeline()
        % Just the timeline (e.g. the speed dropdown changed): the map,
        % selection and tool state stay as they are
        if isempty(S.res), return; end
        tlState.bars = barView();
        if tlState.bars
            tlState.h = plotLapBars(axTl, S.res, S.sel);
        else
            tlState.h = plotRunTimeline(axTl, S.res, S.sel, strrep(tlSpeed.Value, 'laps', 'gnss'), speedNote());
        end
        markTimelineLap(tlState.h, S.res, lapShown());
        zoomTimeline(tlState.xl);
        tool.ov = gobjects(0);
        drawToolOverlay();
    end

    function tf = barView()
        % Should the timeline show lap bars? If chosen in the dropdown and a
        % selected run has laps (Add run works on parked time, which hasn't)
        tf = strcmp(tlSpeed.Value, 'laps') && ~strcmp(tool.kind, 'add') && selHasLaps();
    end

    function tf = lapsOnMap()
        % Does the map show one lap at a time, the one pointed at on the
        % timeline? Always on the lap bars; on the speed view when "One lap
        % at a time" is ticked, unless Crop or Add run is open (they show
        % their ends on the map instead)
        tf = tlState.bars || (lapChk.Value && ~twoEndTool() && selHasLaps());
    end

    function tf = twoEndTool()
        % Is Crop or Add run open? On the speed view they show the end being moved on the map
        tf = any(strcmp(tool.kind, {'crop', 'add'}));
    end

    function note = speedNote()
        % "Lap times" chosen, but the timeline shows the speed (the selected
        % runs have no laps, the whole session is selected, or Add run is
        % open): say why, above the timeline's title
        note = '';
        if strcmp(tlSpeed.Value, 'laps')
            note = 'Lap bars need selected runs with laps: showing GNSS speed';
        end
    end

    function tf = selHasLaps()
        tf = ~isempty(S.res) && ~isempty(S.sel) && any(ismember(S.res.laps(:, LAP.run), S.sel));
    end

    function setEditorButtons()
        has = ~isempty(S.res);
        idle = has && isempty(tool.kind) && lineDraw.step == 0;
        hasPos = has && ~isempty(S.res.posOrigin);
        cropBtn.Enable = idle && isscalar(S.sel);
        splitBtn.Enable = idle && isscalar(S.sel);
        addBtn.Enable = idle;
        mergeBtn.Enable = idle && numel(S.sel) >= 2;
        delBtn.Enable = idle && ~isempty(S.sel);
        lineBtn.Enable = hasPos && isempty(tool.kind);
        clearLineBtn.Enable = hasPos && isempty(tool.kind) && any(isfinite(S.seg.runLine(lineRuns(), 1)));
        if lineDraw.step > 0
            lineBtn.Text = 'Cancel line';
        else
            lineBtn.Text = 'Draw lap line';
        end
        lineBtn.Tooltip = LINE_TIP;
        if has && ~hasPos
            lineBtn.Tooltip = 'Needs GNSS position (latitude/longitude, CAN ID 0xD1) in the log';
        end
        % options that would do nothing now are greyed out: the lap bars always show
        % one lap at a time, a run without laps never does, and the grey runs always
        % show when nothing is selected or Crop / Add run shows one end
        lapChk.Enable = hasPos && ~tlState.bars && ~twoEndTool() && selHasLaps();
        othersChk.Enable = hasPos && (lapsOnMap() || ~(twoEndTool() || (isempty(S.sel) && isempty(tool.kind))));
        keepChk.Enable = has && ~(isscalar(S.sel) && ~isempty(S.seg.group{S.sel}));       % parts of a group stay in it
        undoBtn.Enable = has && ~isempty(editHist.undo);
        redoBtn.Enable = has && ~isempty(editHist.redo);
        undoBtn.Tooltip = 'Undo the last edit to the runs, names, lap line or hand lap times (Ctrl+Z)';
        redoBtn.Tooltip = 'Redo the edit just undone (Ctrl+Y)';
        if ~isempty(editHist.undo)
            undoBtn.Tooltip = sprintf('Undo: %s (Ctrl+Z)', editHist.undo{end}.what);
        end
        if ~isempty(editHist.redo)
            redoBtn.Tooltip = sprintf('Redo: %s (Ctrl+Y)', editHist.redo{end}.what);
        end
    end

    function zoomTimeline(xl)
        % Set the timeline's x range (empty = whole log)
        if isempty(S.res), return; end
        full = tToX(S.res, S.res.t([1 end]))';
        if isempty(xl)
            xl = full;
        end
        xl = xl(:)';
        w = min(diff(xl), diff(full));
        xl = min(max(xl(1), full(1)), full(2) - w) + [0 w];
        tlState.xl = xl;
        xlim(axTl, xl);
        if tlState.bars
            setLapTicks(axTl, S.res, S.sel);
        else
            setTimeTicks(axTl, S.res);
        end
        % scroll bar: its value is the left edge of the view; off when the
        % whole log is shown
        if w < diff(full) * 0.999
            tlScroll.Limits = [full(1), full(2) - w];
            tlScroll.Value = min(max(xl(1), full(1)), full(2) - w);
            tlScroll.Enable = 'on';
        else
            tlScroll.Enable = 'off';
            tlScroll.Limits = [0 1];
            tlScroll.Value = 0;
        end
        if ~tlState.sliding                          % zoom slider: 0 = whole log, 1 = closest
            tlZoom.Value = min(max(log(w / diff(full)) / log(closest() / diff(full)), 0), 1);
        end
    end

    function w = closest()
        % Closest zoom of the timeline slider: 5 s wide
        w = diff(tToX(S.res, S.res.t(1) + [0 5]));
    end

    function tlZoomed(v)
        % Timeline zoom slider: keeps the middle of the view in place, or, if
        % that isn't in a run (e.g. logger off), heads for the nearest run.
        % From the whole log it heads for the selected runs.
        if isempty(S.res), return; end
        full = diff(tToX(S.res, S.res.t([1 end])));
        w = full * (closest() / full) ^ v;
        tlState.sliding = true;
        mid = mean(axTl.XLim);
        if ~isempty(S.res.runStart)
            a = tToX(S.res, S.res.t(S.res.runStart));
            b = tToX(S.res, S.res.t(S.res.runEnd));
            if ~isempty(S.sel) && diff(axTl.XLim) > 0.99 * full
                mid = (min(a(S.sel)) + max(b(S.sel))) / 2;
            elseif ~any(mid >= a(:) & mid <= b(:))
                centre = (a(:) + b(:)) / 2;
                [~, k] = min(abs(centre - mid));
                mid = centre(k);
            end
        end
        zoomTimeline(mid + [-0.5 0.5] * w);
        tlState.sliding = false;
    end

    function onTlScroll(left)
        % Scroll bar dragged: keep the zoom, move the view
        if isempty(S.res) || isempty(tlState.xl), return; end
        zoomTimeline(left + [0 diff(tlState.xl)]);
    end

    % ---- 3.12 Overview & runs: GNSS map -------------------------------------
    function drawToolMap()
        % GNSS map: the tool's preview if a tool is open, else the selection
        if isempty(S.res), return; end
        mapState.stale = false;
        sel = S.sel;
        rng = zeros(0, 2);
        ttl = '';
        lap = lapShown();
        if lap > 0
            sel = [];                                   % one lap at a time, drawn below
        elseif any(strcmp(tool.kind, {'crop', 'add'}))
            % just the 20 s inside the end being moved: the whole run would
            % be every lap on top of each other
            sel = [];
            w = min(20, diff(tool.rng));
            if tool.end == 1
                rng = tool.rng(1) + [0 w];
                ttl = sprintf('First %.0f s of the run (green = start)', w);
            else
                rng = tool.rng(2) - [w 0];
                ttl = sprintf('Last %.0f s of the run (white = end)', w);
            end
        elseif strcmp(tool.kind, 'split')
            sel = [];
            rng = toolPieces();
        end
        % same runs as when the map was drawn: only recolour the highlight
        % (much faster than redrawing every GNSS fix in the log)
        if mapState.ver ~= S.resVer || isempty(mapState.h) || ~isvalid(mapState.h.marker)
            mapState.h = plotGnssMap(axMap, S.res, sel, rng);
            mapState.ver = S.resVer;
            if ~isempty(ttl)
                gnssHighlight(mapState.h, axMap, S.res, sel, rng, ttl);
            end
        elseif lap == 0
            gnssHighlight(mapState.h, axMap, S.res, sel, rng, ttl);
        end
        if lap > 0
            gnssLap(mapState.h, axMap, S.res, lap);
        end
        markTimelineLap(tlState.h, S.res, lap);         % 0: no lap marked
        restMarker();
        showOthers();
        % the app pans/zooms the map itself (see mapPan / onScroll), so the
        % built-in axes interactions are switched off; keep the user's view
        disableDefaultInteractivity(axMap);
        try
            axMap.Toolbar.Visible = 'off';
        catch
        end
        mapState.raw = [axMap.XLim, axMap.YLim];
        fitMap();
        mapZoomer.Enable = ~isempty(S.res.posOrigin);
        syncMapZoom();
    end

    function restMarker()
        % The map's white marker when the mouse isn't on the timeline: where
        % the run would end if that end is being moved, otherwise hidden
        if isempty(mapState.h) || ~isvalid(mapState.h.marker), return; end
        if any(strcmp(tool.kind, {'crop', 'add'})) && tool.end == 2 && ~tlState.bars
            showOnMap(tool.rng(2));
        else
            set(mapState.h.marker, 'XData', NaN, 'YData', NaN);
        end
    end

    function showOthers()
        % "Other runs" tick box; with nothing selected the grey is all there
        % is, so it always shows
        if isempty(mapState.h) || isempty(mapState.h.grey) || ~isvalid(mapState.h.grey), return; end
        nothing = isempty(S.sel) && isempty(tool.kind);
        oneEnd = twoEndTool();                                   % 20 s on its own would have no track round it
        oneLap = lapsOnMap();
        mapState.h.grey.Visible = ~oneLap && (othersChk.Value || nothing || oneEnd);
        mapState.h.same.Visible = oneLap && othersChk.Value;
        if oneLap
            othersChk.Text = 'Other laps';
        else
            othersChk.Text = 'Other runs';
        end
    end

    function onLapChk()
        % "One lap at a time" ticked or not: only the map, the lap band and
        % the hint change (the timeline itself stays as it is)
        if isempty(S.res), return; end
        drawToolMap();
        setHint();
        setEditorButtons();
    end

    function showOnMap(tt)
        % Move the map's marker to where the car was at time tt
        if isempty(mapState.h) || ~isvalid(mapState.h.marker) || isempty(S.res.posOrigin), return; end
        % look the time up (the clock has gaps where the logger was off, so
        % the sample number can't be worked out from the time)
        t = S.res.t;
        n = numel(t);
        k = find(t >= tt, 1);
        if isempty(k)
            k = n;
        end
        if k > 1 && tt - t(k - 1) < t(k) - tt
            k = k - 1;
        end
        if ~isfinite(S.res.posX(k))
            % no GNSS fix on this sample: nearest one with a fix within 1 s
            w = max(1, k - 100):min(n, k + 100);
            w = w(isfinite(S.res.posX(w)) & abs(t(w) - tt) < 1);
            [~, q] = min(abs(t(w) - tt));
            if isempty(q)
                set(mapState.h.marker, 'XData', NaN, 'YData', NaN);
                return;
            end
            k = w(q);
        end
        set(mapState.h.marker, 'XData', S.res.posX(k), 'YData', S.res.posY(k));
    end

    function mapResized()
        % Refit the map when its space changes. Refitting changes the tick
        % labels, which changes the plot area and calls this again, for ever
        % if allowed: so at most 2 refits for one size of the space.
        if ~isvalid(fig) || ~isvalid(axMap) || strcmp(fig.BeingDeleted, 'on'), return; end      % closing
        p = axMap.OuterPosition(3:4);
        if any(abs(p - mapState.box) > 1)
            mapState.box = p;
            mapState.fits = 0;
        end
        if mapState.fits >= 2, return; end
        mapState.fits = mapState.fits + 1;
        fitMap();
    end

    function fitMap()
        % Set the map's limits so it fills its space: both axes have the same
        % scale, so the range that is too short for the space is widened. A
        % view the user zoomed or moved to keeps its centre and width.
        if isempty(S.res) || isempty(mapState.raw) || isempty(S.res.posOrigin), return; end
        p = axMap.InnerPosition;
        if any(p(3:4) < 20), return; end
        L = mapState.raw;
        k = p(4) / p(3);
        dx = max(diff(L(1:2)), diff(L(3:4)) / k);
        mapState.fit = [mean(L(1:2)) + [-0.5 0.5] * dx, mean(L(3:4)) + [-0.5 0.5] * dx * k];
        v = mapState.fit;
        if ~isempty(mapState.view)
            v = [mapState.view(1:2), mean(mapState.view(3:4)) + [-0.5 0.5] * diff(mapState.view(1:2)) * k];
        end
        now = [axMap.XLim, axMap.YLim];
        if max(abs(now - v)) < 0.005 * diff(v(1:2)), return; end      % already there (also stops this repeating itself)
        axMap.XLim = v(1:2);
        axMap.YLim = v(3:4);
        syncMapZoom();
    end

    function setMapShare(f)
        % Give the map the fraction f of the width, the timeline the rest
        f = min(max(f, 0.2), 0.8);
        edPlots.ColumnWidth = {sprintf('%.3fx', 1 - f), 8, sprintf('%.3fx', f)};
    end

    function mapPan(stage)
        % Drag on the map to move it: 'start' on mouse down, 'move', 'stop'
        switch stage
            case 'start'
                mapState.pan = struct('p0', fig.CurrentPoint, 'xl', axMap.XLim, 'yl', axMap.YLim);
                fig.Pointer = 'fleur';
            case 'move'
                p = axMap.InnerPosition;                  % pixels; with equal axes the larger
                s = max(diff(mapState.pan.xl) / p(3), diff(mapState.pan.yl) / p(4));   % ratio is the real scale
                d = (fig.CurrentPoint - mapState.pan.p0) * s;
                axMap.XLim = mapState.pan.xl - d(1);
                axMap.YLim = mapState.pan.yl - d(2);
            case 'stop'
                mapState.pan = [];
                mapState.view = [axMap.XLim, axMap.YLim];
                fig.Pointer = 'arrow';
        end
    end

    function mapZoom(x, y, f)
        % Zoom the map by factor f (> 1 = out) about the point (x, y)
        axMap.XLim = x + (axMap.XLim - x) * f;
        axMap.YLim = y + (axMap.YLim - y) * f;
        mapState.view = [axMap.XLim, axMap.YLim];
        syncMapZoom();
    end

    function mapZoomed(z)
        % Map zoom slider: z = times the fitted view was doubled in scale;
        % zooms about the middle of the map
        if isempty(S.res) || isempty(mapState.fit) || isempty(S.res.posOrigin), return; end
        mapState.sliding = true;
        mapZoom(mean(axMap.XLim), mean(axMap.YLim), diff(mapState.fit(1:2)) / 2 ^ z / diff(axMap.XLim));
        mapState.sliding = false;
    end

    function syncMapZoom()
        % Put the slider where the map's zoom is (scroll wheel, fit, new run)
        if mapState.sliding || isempty(mapState.fit), return; end
        z = log2(diff(mapState.fit(1:2)) / diff(axMap.XLim));
        mapZoomer.Value = min(max(z, mapZoomer.Limits(1)), mapZoomer.Limits(2));
    end

    function mapResetView()
        mapState.view = [];
        drawToolMap();
    end

    function q = lapShown()
        % Lap on the map while it shows one lap at a time (row of
        % S.res.laps; 0 = not, see lapsOnMap): the last one pointed at, or to
        % begin with the best valid lap of the selected runs
        q = 0;
        if ~lapsOnMap(), return; end
        L = S.res.laps;
        if mapState.lapVer == S.resVer && mapState.lap > 0 && ismember(L(mapState.lap, LAP.run), S.sel)
            q = mapState.lap;
            return;
        end
        k = find(ismember(L(:, LAP.run), S.sel));
        if any(S.res.lapValid(k))
            k = k(S.res.lapValid(k) > 0);
        end
        [~, b] = min(L(k, LAP.time));
        q = k(b);
        mapState.lap = q;
        mapState.lapVer = S.resVer;
    end

    function followLap(t)
        % The pointer (or a dragged end) is at time t: put that lap on the map
        L = S.res.laps;
        q = find(reshape(S.res.t(L(:, LAP.startIdx)), [], 1) <= t & reshape(S.res.t(L(:, LAP.endIdx)), [], 1) > t & ismember(L(:, LAP.run), S.sel), 1);
        if isempty(q) || q == lapShown(), return; end
        sameRun = L(q, LAP.run) == L(lapShown(), LAP.run);
        mapState.lap = q;
        mapState.lapVer = S.resVer;
        if sameRun && ~mapState.stale && mapState.ver == S.resVer      % only the lap changes: much quicker
            markTimelineLap(tlState.h, S.res, q);
            showLapSoon(q);
        else
            drawToolMap();
        end
    end

    function showLapSoon(q)
        % Put lap q on the map once the pointer has stayed on it for a moment:
        % redrawing the map for every lap passed on the way is slow
        if isempty(mapState.lapTimer) || ~isvalid(mapState.lapTimer)
            mapState.lapTimer = timer('StartDelay', 0.15, 'ExecutionMode', 'singleShot', 'TimerFcn', @(~, ~) showPendingLap());
        end
        mapState.lapPending = q;
        stop(mapState.lapTimer);
        start(mapState.lapTimer);
    end

    function showPendingLap()
        if ~isvalid(fig) || isempty(S.res) || ~lapsOnMap() || mapState.ver ~= S.resVer, return; end
        q = mapState.lapPending;
        mapState.lapPending = 0;
        if q == 0 || q ~= mapState.lap || isempty(mapState.h) || isempty(mapState.h.hi) || ~isvalid(mapState.h.hi), return; end   % moved on since, or no map
        gnssLap(mapState.h, axMap, S.res, q, false);
    end

    % ---- 3.13 Overview & runs: mouse and keys on the timeline and map -------
    % mouse handling for the preview (called from onMouseDown/Move/Up)
    function [inside, x, y] = pointerIn(ax)
        cp = ax.CurrentPoint;
        x = cp(1, 1);
        y = cp(1, 2);
        xl = ax.XLim;
        yl = ax.YLim;
        inside = x >= xl(1) && x <= xl(2) && y >= yl(1) && y <= yl(2);
    end

    function tolT = edgeTolT()
        % 6 pixels on the timeline, in seconds
        px = axTl.InnerPosition(3);
        tolX = 6 * diff(axTl.XLim) / max(px, 50);
        tolT = abs(xToT(S.res, tolX) - xToT(S.res, 0));
    end

    function k = nearHandle(t)
        % Which draggable line of the open tool is within 6 px of time t (0 = none)
        k = 0;
        if any(strcmp(tool.kind, {'crop', 'add'}))
            h = tool.rng;
        elseif strcmp(tool.kind, 'split') && strcmp(splitHow.Value, 'click')
            h = tool.pts;
        else
            return;
        end
        if isempty(h), return; end
        [d, kk] = min(abs(h - t));
        if d <= edgeTolT()
            k = kk;
        end
    end

    function editorDown()
        if isempty(S.res) || isempty(tlState.h), return; end
        if lineDraw.step > 0
            [onMap, mx, my] = pointerIn(axMap);
            if onMap
                placeLinePoint(mx, my);
            end
            return;
        end
        if ~isempty(S.res.posOrigin) && pointerIn(axMap)
            % map: drag to move it, double-click to fit it to the data again
            if strcmp(fig.SelectionType, 'open')
                mapResetView();
            else
                mapPan('start');
            end
            return;
        end
        [onTl, x] = pointerIn(axTl);
        if ~onTl, return; end
        how = fig.SelectionType;
        t = xToT(S.res, x);
        switch tool.kind
            case ''
                pickOnTimeline(t, how);
            case {'crop', 'add'}
                % grab the nearest end, or move it to where you clicked
                [~, k] = min(abs(tool.rng - t));
                if tlState.bars
                    tool.drag = k;
                    editorMove();
                    return;
                end
                tool.rng(k) = t;
                clampRange();
                [~, tool.drag] = min(abs(tool.rng - t));
                drawToolOverlay();
                updateToolInfo();
            case 'split'
                if ~strcmp(splitHow.Value, 'click')
                    edMsg.Text = 'Switch to "At points I click" to place split points by hand.';
                    return;
                end
                k = nearHandle(t);
                if k > 0 && strcmp(how, 'alt')
                    tool.pts(k) = [];
                    refreshTool();
                elseif k > 0
                    tool.drag = k;
                elseif t > tool.rng(1) + 1 && t < tool.rng(2) - 1
                    tool.pts(end + 1) = t;
                    tool.drag = numel(tool.pts);
                    drawToolOverlay();
                    updateToolInfo();
                end
        end
    end

    function pickOnTimeline(t, how)
        % Click on a run: select it; Shift/Ctrl-click: add or remove it
        R = S.seg.runs;
        r = find(t >= R(:, 1) & t <= R(:, 2), 1);
        if isempty(r), return; end
        if any(strcmp(how, {'extend', 'alt'}))
            if ismember(r, S.sel)
                S.sel = setdiff(S.sel, r);
            else
                S.sel = unique([S.sel, r]);
            end
        else
            S.sel = r;
        end
        S.selGroup = '';
        selectTreeNodes();
        applySelection(false);
    end

    function editorMove()
        if isempty(S.res) || isempty(tlState.h) || ~isvalid(tlState.h.cursor)
            fig.Pointer = 'arrow';
            return;
        end
        if ~isempty(mapState.pan)
            mapPan('move');
            return;
        end
        [onTl, x] = pointerIn(axTl);
        xl = axTl.XLim;
        x = min(max(x, xl(1)), xl(2));
        t = xToT(S.res, x);
        if tool.drag > 0
            if any(strcmp(tool.kind, {'crop', 'add'}))
                if tlState.bars
                    t = snapToLap(t, tool.drag);
                    x = tToX(S.res, t);
                    followLap(t + 0.05 * (3 - 2 * tool.drag));      % the lap just inside this end
                end
                tool.rng(tool.drag) = min(max(t, tool.lim(1)), tool.lim(2));
                if tool.rng(1) > tool.rng(2)
                    tool.rng = fliplr(tool.rng);
                    tool.drag = 3 - tool.drag;
                end
                xr = tToX(S.res, tool.rng);
                if numel(tool.ov) >= 3 && all(isgraphics(tool.ov(1:3)))
                    tool.ov(1).XData = bandX();
                    tool.ov(2).XData = xr([1 1]);
                    tool.ov(3).XData = xr([2 2]);
                end
                updateToolInfo();
            else
                tool.pts(tool.drag) = min(max(t, tool.rng(1) + 1), tool.rng(2) - 1);
                drawToolOverlay();
            end
        end
        if onTl || tool.drag > 0
            if tool.drag == 0 && lapsOnMap()
                followLap(t);
            end
            tlState.h.cursor.XData = [x x];
            showOnMap(t);
            if tool.drag > 0 || nearHandle(t) > 0
                fig.Pointer = 'left';
            else
                fig.Pointer = 'arrow';
            end
        else
            tlState.h.cursor.XData = [NaN NaN];
            restMarker();
            onMap = pointerIn(axMap) && ~isempty(S.res.posOrigin);
            if lineDraw.step > 0 && onMap
                fig.Pointer = 'crosshair';
            elseif onMap
                fig.Pointer = 'hand';
            else
                fig.Pointer = 'arrow';
            end
        end
    end

    function editorUp()
        if ~isempty(mapState.pan)
            mapPan('stop');
            return;
        end
        if tool.drag == 0, return; end
        if any(strcmp(tool.kind, {'crop', 'add'}))
            setEnd(tool.drag);
        end
        tool.drag = 0;
        if strcmp(tool.kind, 'split')
            tool.pts = sort(tool.pts);
        end
        refreshTool();
        if strcmp(tool.kind, 'crop') && tlState.bars
            [~, kept, n] = barCrop();
            if kept < n
                cropInfo.Text = sprintf('%s: %d of them kept', cropInfo.Text, kept);
            end
        end
    end

    function onScroll(~, evt)
        % Scroll over the timeline or the map: zoom in/out around the pointer
        if isempty(S.res) || tabs.SelectedTab ~= tabRuns, return; end
        [onMap, mx, my] = pointerIn(axMap);
        if onMap && ~isempty(S.res.posOrigin)
            mapZoom(mx, my, 1.25 ^ evt.VerticalScrollCount);
            return;
        end
        [onTl, x] = pointerIn(axTl);
        if ~onTl, return; end
        f = 1.25 ^ evt.VerticalScrollCount;
        zoomTimeline(x + (axTl.XLim - x) * f);
    end

    function onKey(~, evt)
        % Ctrl+S saves, Ctrl+Z undoes, Ctrl+Y redoes; Esc cancels the open
        % tool or the lap line
        if any(strcmp(evt.Modifier, 'control'))
            switch evt.Key
                case 's'
                    onSave();
                    return;
                case 'z'
                    onUndo();
                    return;
                case 'y'
                    onRedo();
                    return;
            end
        end
        if ~strcmp(evt.Key, 'escape'), return; end
        if ~isempty(tool.kind)
            endTool('Cancelled.');
        end
        if lineDraw.step > 0
            onLineButton();
        end
    end

    % ---- 3.14 Corners tab filters -------------------------------------------
    function onCornerRunPicked()
        % Rebuild the Run and Corner dropdowns (the corner list depends on
        % the run), keeping the current choices where possible.
        res = S.view;
        if isempty(res), return; end
        prevRun = sameRun(cfRun, res);
        prevCorner = cfCorner.Value;
        n = numel(res.runName);
        cfRun.Items = [{'All runs'}, res.runName(:)'];
        cfRun.ItemsData = num2cell(0:n);
        cfRun.Value = prevRun;
        r = cfRun.Value;
        if r == 0
            turnNos = res.corners(:, CRN.turn);
        else
            turnNos = res.corners(res.corners(:, CRN.run) == r, CRN.turn);
        end
        nums = unique(turnNos(turnNos > 0))';
        cfCorner.Items = [{'All corners'}, arrayfun(@(q) sprintf('T%d', q), nums, 'UniformOutput', false), {'Unnamed'}];
        cfCorner.ItemsData = num2cell([0, nums, -1]);   % 0 = all, -1 = unnamed
        if isnumeric(prevCorner) && ismember(prevCorner, [0, nums, -1])
            cfCorner.Value = prevCorner;
        end
        updateCorners();
    end

    function keep = cornerMask()
        % true for the corner passes that pass every filter
        C = S.view.corners;
        keep = true(size(C, 1), 1);
        if cfRun.Value ~= 0
            keep = keep & C(:, CRN.run) == cfRun.Value;
        end
        if cfCorner.Value > 0
            keep = keep & C(:, CRN.turn) == cfCorner.Value;
        end
        if cfCorner.Value == -1
            keep = keep & C(:, CRN.turn) == 0;
        end
        if cfDir.Value ~= 0
            keep = keep & C(:, CRN.dir) == cfDir.Value;
        end
        keep = keep & C(:, CRN.radius)  >= cfRmin.Value & C(:, CRN.radius)  <= cfRmax.Value;
        keep = keep & C(:, CRN.apexKmh) >= cfVmin.Value & C(:, CRN.apexKmh) <= cfVmax.Value;
        keep = keep & C(:, CRN.peakG)   >= cfGmin.Value;
        if cfValid.Value
            keep = keep & S.cValid;
        end
    end

    function updateCorners()
        if isempty(S.view), return; end
        keep = cornerMask();
        C = S.view.corners;
        if strcmp(cfView.Value, 'sum')
            cornTable.Data = cornersTable(S.view, C(keep & C(:, CRN.turn) > 0, :));
            cfCount.Text = sprintf('%d passes', nnz(keep & C(:, CRN.turn) > 0));
            if any(keep & C(:, CRN.turn) == 0)
                cfCount.Text = sprintf('%s (%d unnamed left out)', cfCount.Text, nnz(keep & C(:, CRN.turn) == 0));
            end
        else
            cornTable.Data = passesTable(S.view, keep, S.cValid);
            cfCount.Text = sprintf('%d of %d passes', nnz(keep), numel(keep));
        end
        fillColumns(cornTable, repmat({'1x'}, 1, width(cornTable.Data)));
    end

    function resetCornerFilters()
        cfRun.Value = 0;
        cfDir.Value = 0;
        cfRmin.Value = 0;
        cfRmax.Value = 60;
        cfVmin.Value = 0;
        cfVmax.Value = 200;
        cfGmin.Value = 0;
        cfValid.Value = false;
        onCornerRunPicked();
        cfCorner.Value = 0;
        updateCorners();
    end

    % ---- 3.15 g-g & roll tab ------------------------------------------------
    function drawGG()
        if isempty(S.view), return; end
        sets = compareSets();
        plotGG(axGG, S.view, ggRun.Value, ggOnly.Value, sets);
        plotRoll(axRoll, S.view, ggRun.Value, ggOnly.Value, sets);
    end

    function sets = compareSets()
        % What "Compare selected runs" compares: one item per node selected
        % in the tree. A selected group is one item made of all its runs
        % (e.g. a skidpad's LH + RH together); a selected run is one item.
        % Run numbers are those of S.view (the selected runs, in order).
        % Empty = nothing (or the whole log) selected: compare run by run.
        sets = struct('name', {}, 'runs', {});
        nodes = tree.SelectedNodes;
        if isempty(nodes) || isempty(S.sel), return; end
        inGroup = zeros(1, 0);
        for q = 1:numel(nodes)
            d = nodes(q).NodeData;
            if strcmp(d.kind, 'log')
                sets = sets([]);
                return;
            end
            if strcmp(d.kind, 'group')
                inGroup = [inGroup, d.runs]; %#ok<AGROW>
            end
        end
        for q = 1:numel(nodes)
            d = nodes(q).NodeData;
            if strcmp(d.kind, 'group')
                nm = S.seg.group{d.runs(1)};
            elseif ismember(d.runs, inGroup)
                continue;                                  % already in a selected group
            else
                nm = S.res.runName{d.runs};
            end
            [ok, v] = ismember(d.runs, S.sel);            % S.res run -> S.view run
            if any(ok)
                sets(end + 1) = struct('name', nm, 'runs', v(ok)); %#ok<AGROW>
            end
        end
        % one group alone: compare its runs
        if numel(sets) < 2
            sets = sets([]);
        end
    end

    % ---- 3.16 Plot tabs -----------------------------------------------------
    % Each has its own controls on the left (name, run, x axis, start, channels
    % to tick, layout, style, probes, max / min) and its plot on the right, with
    % the probe and max / min tables under it. Its choices are kept in
    % plotTabs(k).cfg and saved with the log or session.
    function k = findPlotTab(tb)
        k = find(arrayfun(@(p) p.tab == tb, plotTabs), 1);
    end

    function tb = addPlotTab(cfg)
        % New plot tab showing cfg, after the tabs already open
        cfg = plotTabCfg(cfg);
        tb = uitab(tabs, 'Title', cfg.title);
        addTabMenu(tb);
        g1 = uigridlayout(tb, [1 2]);
        g1.ColumnWidth = {250, '1x'};
        c = uigridlayout(g1, [13 2]);
        c.Padding = [0 0 0 0];
        c.RowSpacing = 5;
        c.ColumnWidth = {58, '1x'};
        c.RowHeight = {24, 24, 24, 24, 24, 20, '1x', 24, 24, 24, 24, 24, 26};
        edited = @(~, ~) onPlotEdit(tb);
        h = struct();
        uilabel(c, 'Text', 'Name:');
        h.name = uieditfield(c, 'text', 'Value', cfg.title, 'ValueChangedFcn', edited);
        uilabel(c, 'Text', 'Run:');
        h.run = uidropdown(c, 'Items', {'-'}, 'ItemsData', {-1}, 'ValueChangedFcn', @(~, ~) onPlotRun(tb), ...
            'Tooltip', ['The run this plot shows. It stays the same whatever is selected in the session tree, ', ...
            'unless you pick "Follow the session tree".']);
        uilabel(c, 'Text', 'Lap:');
        g4 = uigridlayout(c, [1 3]);
        g4.Padding = [0 0 0 0];
        g4.ColumnSpacing = 4;
        g4.ColumnWidth = {'1x', 24, 24};
        h.lap = uidropdown(g4, 'Items', {'Whole run'}, 'ItemsData', {0}, 'ValueChangedFcn', @(~, ~) onPlotLap(tb), ...
            'Tooltip', 'Show the whole run, all its laps on top of each other, or only one lap (with laps, time and distance count from the start of the lap)');
        h.prev = uibutton(g4, 'Text', char(9664), 'ButtonPushedFcn', @(~, ~) onStepLap(tb, -1), 'Tooltip', 'Previous lap (keeps the zoom)');
        h.next = uibutton(g4, 'Text', char(9654), 'ButtonPushedFcn', @(~, ~) onStepLap(tb, 1), 'Tooltip', 'Next lap (keeps the zoom)');
        uilabel(c, 'Text', 'X axis:');
        h.x = uidropdown(c, 'ValueChangedFcn', edited, 'Tooltip', 'Time and distance count from the start of the run, or of the lap if Lap shows laps');
        uilabel(c, 'Text', 'Start:');
        g2 = uigridlayout(c, [1 2]);
        g2.Padding = [0 0 0 0];
        g2.ColumnSpacing = 4;
        g2.ColumnWidth = {'1x', 46};
        h.start = uidropdown(g2, 'Items', {'Run start', 'Speed (km/h):'}, 'ItemsData', {'run', 'speed'}, ...
            'ValueChangedFcn', edited, 'Tooltip', ['Where time and distance count from, for whole runs: the start of the run (crop it to move that), ', ...
            'or reaching the speed on the right. Runs that never reach it are left out.']);
        h.startV = uieditfield(g2, 'numeric', 'Value', 20, 'Limits', [0.1 500], 'ValueChangedFcn', edited);
        if isnumeric(cfg.start)
            h.startV.Value = min(max(cfg.start, 0.1), 500);
        end
        lb = uilabel(c, 'Text', 'Y axis: tick channels, or a whole group');
        lb.Layout.Column = [1 2];
        h.y = uitree(c, 'checkbox', 'CheckedNodesChangedFcn', edited);
        h.y.Layout.Column = [1 2];
        uilabel(c, 'Text', 'Layout:');
        h.layout = uidropdown(c, 'Items', {'One plot', 'A panel per unit'}, 'ItemsData', {'one', 'stack'}, ...
            'Value', cfg.layout, 'ValueChangedFcn', edited, 'Tooltip', ...
            ['One plot: a second unit uses the right-hand y axis (three or more units always get a panel each). ', ...
            'A panel per unit: stacked plots that zoom together in x.']);
        uilabel(c, 'Text', 'Style:');
        h.style = uidropdown(c, 'Items', {'Automatic', 'Lines', 'Dots'}, 'ItemsData', {'auto', 'line', 'dots'}, ...
            'Value', cfg.style, 'ValueChangedFcn', edited, 'Tooltip', ...
            'Automatic: lines against time or distance, dots when one channel is plotted against another');
        h.probe = uicheckbox(c, 'Text', 'Probe', 'ValueChangedFcn', edited);
        g3 = uigridlayout(c, [1 2]);
        g3.Padding = [0 0 0 0];
        g3.ColumnSpacing = 4;
        g3.ColumnWidth = {'1x', 46};
        h.at = uieditfield(g3, 'text', 'Placeholder', 'e.g. 25, 50, 75', 'ValueChangedFcn', edited, 'Tooltip', ...
            'Probe positions on the x axis. On the plot: click to add one, drag to move it, right-click to remove it.');
        h.clear = uibutton(g3, 'Text', 'Clear', 'ButtonPushedFcn', @(~, ~) onClearProbes(tb), 'Tooltip', 'Remove every probe');
        uilabel(c, 'Text', 'Gaps to:');
        h.ref = uidropdown(c, 'Items', {'-'}, 'ItemsData', {0}, 'ValueChangedFcn', @(~, ~) onProbeRef(tb), ...
            'Tooltip', 'The run or lap the gaps in the probe table are measured from');
        uilabel(c, 'Text', 'Max/min:');
        h.peaks = uidropdown(c, 'Items', {'Off', 'Max', 'Min', 'Max and min'}, 'ItemsData', {'off', 'max', 'min', 'both'}, ...
            'Value', cfg.peaks, 'ValueChangedFcn', edited, 'Tooltip', ...
            ['Mark the highest / lowest recorded sample of each line in the part of the x axis on show. Nothing is filtered: ', ...
            'if it is a spike, zoom in past it. While this is on, zooming and dragging move the x axis only.']);
        btns = uigridlayout(c, [1 2]);
        btns.Padding = [0 0 0 0];
        btns.ColumnSpacing = 6;
        btns.Layout.Column = [1 2];
        uibutton(btns, 'Text', 'Duplicate', 'ButtonPushedFcn', @(~, ~) onDuplicatePlot(tb), ...
            'Tooltip', 'New plot tab starting from this one');
        uibutton(btns, 'Text', 'Close tab', 'ButtonPushedFcn', @(~, ~) onCloseTab(tb));
        h.right = uigridlayout(g1, [3 1]);
        h.right.Padding = [0 0 0 0];
        h.right.RowHeight = {'1x', 0, 0};                      % a table's row opens with the probes, or max / min
        h.panel = uipanel(h.right, 'BorderType', 'none');
        h.table = uitable(h.right, 'RowName', {});
        h.peakTable = uitable(h.right, 'RowName', {});
        plotTabs(end + 1) = struct('tab', tb, 'cfg', cfg, 'h', h, 'tl', [], 'axs', [], 'view', [], 'probe', NO_PROBES, 'peak', NO_PEAKS);
        S.stale = [S.stale, tb];
        fillPlotTab(numel(plotTabs));
    end

    function fillPlotTab(k)
        % List the runs and the channels this log has, keeping the tab's
        % choices. Run dropdown: a run number, 0 = overlay the runs selected
        % now, -2 = the overlay it shows, -3 = follow the tree
        h = plotTabs(k).h;
        cfg = plotTabs(k).cfg;
        V = S.res;
        if isempty(V) || isempty(V.runName)
            h.run.Items = {'-'};
            h.run.ItemsData = {-1};
        else
            r = plotRuns(k);
            items = [V.runName(:)', {'Runs selected in the tree now (overlaid)', 'Follow the session tree'}];
            vals = num2cell([1:numel(V.runName), 0, -3]);
            if cfg.follow
                now = -3;
            elseif isscalar(r)
                now = r;
            else
                now = -2;
                items = [{[strjoin(V.runName(r), ' + ') ' (overlaid)']}, items];
                vals = [{-2}, vals];
            end
            h.run.Items = items;
            h.run.ItemsData = vals;
            h.run.Value = now;
            % lap dropdown: a lap number, 0 = whole run, -1 = best lap, -2 = all laps
            if isscalar(r)
                [items, vals] = lapItems(V, r);
                best = 'Best lap (none in this run)';
                if V.bestLap(r) > 0
                    best = sprintf('Best lap (lap %d)', V.bestLap(r));
                end
                items = [{'Whole run', 'All laps (overlaid)', best}, items];
                vals = [{0, -2, -1}, vals];
            else
                items = {'Whole runs', 'All laps of each run (overlaid)', 'Best lap of each run'};
                vals = {0, -2, -1};
            end
            now = plotLaps(k, r);
            now = now(1);
            if strcmp(cfg.lap, 'best')
                now = -1;
            elseif strcmp(cfg.lap, 'each')
                now = -2;
            end
            h.lap.Items = items;
            h.lap.ItemsData = vals;
            h.lap.Value = now;
        end
        [xi, xk, yi, yk, yg] = plotTabItems(V);
        if ~ismember(cfg.x, xk)                                % saved channel this log doesn't have
            xi{end + 1} = [cfg.x ' (not in this log)'];
            xk{end + 1} = cfg.x;
        end
        h.x.Items = xi;
        h.x.ItemsData = xk;
        h.x.Value = cfg.x;
        nodes = channelNodes(h.y);
        fresh = ~isequal(arrayfun(@(nd) nd.NodeData, nodes, 'UniformOutput', false), yk);
        if fresh
            delete(h.y.Children);
            nodes = gobjects(1, numel(yk));
            for q = 1:numel(yk)
                parent = h.y;
                if ~isempty(yg{q})
                    parent = findobj(h.y.Children, 'flat', 'Text', yg{q});
                    if isempty(parent)
                        parent = uitreenode(h.y, 'Text', yg{q});
                    end
                end
                nodes(q) = uitreenode(parent, 'Text', yi{q}, 'NodeData', yk{q});
            end
        end
        on = ismember(yk, cfg.y);
        if any(on)
            h.y.CheckedNodes = nodes(on);
        else
            h.y.CheckedNodes = [];
        end
        if fresh                                               % open the groups in use; later the user's own choice stays
            for nd = nodes(on)
                if nd.Parent ~= h.y
                    expand(nd.Parent);
                end
            end
        end
        fillProbeControls(k);
    end

    function nodes = channelNodes(tr)
        % The channels in a plot tab's y list, top to bottom, without the
        % group headings (which have no NodeData)
        nodes = gobjects(1, 0);
        for top = reshape(tr.Children, 1, [])
            if isempty(top.NodeData)
                nodes = [nodes, reshape(top.Children, 1, [])]; %#ok<AGROW>
            else
                nodes = [nodes, top]; %#ok<AGROW>
            end
        end
    end

    function fillProbeControls(k)
        % Start and probe controls of plot tab k: what is chosen, and greyed
        % out where they mean nothing
        h = plotTabs(k).h;
        cfg = plotTabs(k).cfg;
        whole = isequal(h.lap.Value, 0);                       % 0 = whole run (see fillPlotTab): laps have their own start (a lap that is gone shows the whole run)
        h.start.Enable = whole;
        h.start.Value = 'speed';
        if ischar(cfg.start)
            h.start.Value = cfg.start;
        end
        h.startV.Enable = whole && isnumeric(cfg.start);
        h.layout.Enable = numUnits(cfg.y) == 2;                % one unit: one plot; three or more: a panel each
        h.prev.Enable = lapBeside(k, -1) > 0;
        h.next.Enable = lapBeside(k, 1) > 0;
        kind = probeAxis(cfg.x);
        can = ~isempty(kind);
        h.probe.Enable = can;
        h.probe.Value = can && cfg.probeOn;
        set([h.at, h.clear, h.ref], 'Enable', h.probe.Value);
        h.at.Value = '';
        if can
            h.probe.Tooltip = 'Read every curve where it first reaches a point on the x axis, in a table under the plot';
            h.at.Value = strjoin(compose('%.6g', cfg.probes.(kind)), ', ');
        else
            h.probe.Tooltip = 'Needs time, distance or speed on the x axis: any other channel takes the same value many times';
        end
    end

    function r = plotRuns(k)
        % The runs plot tab k shows (rows of S.res.runName). A chosen run is
        % found again by time: the run that overlaps it most. If none does
        % (nothing chosen yet, or deleted): the first run selected now, with
        % laps if it shows all laps.
        cfg = plotTabs(k).cfg;
        res = S.res;
        sel = S.sel;
        if isempty(sel)
            sel = 1:numel(res.runName);
        end
        if cfg.follow
            r = sel;
            return;
        end
        a = reshape(res.t(res.runStart), [], 1);
        b = reshape(res.t(res.runEnd), [], 1);
        r = zeros(1, 0);
        for q = 1:size(cfg.runs, 1)
            [both, m] = max(min(b, cfg.runs(q, 2)) - max(a, cfg.runs(q, 1)));
            if both > 0
                r(end + 1) = m; %#ok<AGROW>
            end
        end
        r = unique(r);
        if ~isempty(r), return; end
        if strcmp(cfg.lap, 'each')
            sel = [sel(ismember(sel, res.laps(:, LAP.run))), sel];
        end
        r = sel(1);
    end

    function n = plotLaps(k, r)
        % The lap of each run r that plot tab k shows (0 = the whole run, -1 = every lap). A
        % chosen lap is found again by time, so it survives a crop.
        res = S.res;
        n = zeros(1, numel(r));
        want = plotTabs(k).cfg.lap;
        if strcmp(want, 'best')
            n(:) = res.bestLap(r);
            return;
        end
        if strcmp(want, 'each')
            n(:) = -1;
            return;
        end
        if ~isnumeric(want) || ~isscalar(r), return; end
        L = res.laps(res.laps(:, LAP.run) == r, :);
        if isempty(L), return; end
        a = reshape(res.t(L(:, LAP.startIdx)), [], 1);
        b = reshape(res.t(L(:, LAP.endIdx)), [], 1);
        [both, m] = max(min(b, want(2)) - max(a, want(1)));
        if both > 0.5 * diff(want)
            n = L(m, LAP.num);
        end
    end

    function onPlotLap(tb)
        % A lap chosen in a plot tab's Lap dropdown
        k = findPlotTab(tb);
        v = plotTabs(k).h.lap.Value;
        res = S.res;
        if isempty(res), return; end
        if v == 0
            plotTabs(k).cfg.lap = 'all';
        elseif v == -1
            plotTabs(k).cfg.lap = 'best';
        elseif v == -2
            plotTabs(k).cfg.lap = 'each';
        else
            q = find(res.laps(:, LAP.run) == plotRuns(k) & res.laps(:, LAP.num) == v, 1);
            plotTabs(k).cfg.lap = reshape(res.t(res.laps(q, [LAP.startIdx LAP.endIdx])), 1, 2);
        end
        plotTabs(k).cfg.ref = [];
        fillProbeControls(k);
        setDirty(true);
        rememberTabs();
        drawPlotTab(k);
    end

    function n = numUnits(y)
        % How many different units the channels y have (those this log has)
        n = 0;
        res = S.res;
        if isempty(res) || isempty(res.runName), return; end
        [~, ~, ~, keys] = plotTabItems(res);
        y = y(ismember(y, keys));
        u = cell(1, numel(y));
        for q = 1:numel(y)
            [~, ~, u{q}] = channelValues(res, y{q}, res.runStart(1), 1);
        end
        n = numel(unique(u));
    end

    function n = lapBeside(k, step)
        % The lap before (step = -1) or after (1) the one plot tab k shows, 0 = none.
        % From the whole run or all its laps, the next one is its first lap.
        n = 0;
        if isempty(S.res) || isempty(S.res.runName), return; end
        r = plotRuns(k);
        if ~isscalar(r), return; end
        nums = sort(S.res.laps(S.res.laps(:, LAP.run) == r, LAP.num));
        now = max(plotLaps(k, r), 0);
        if step > 0
            n = min([nums(nums > now); Inf]);
        else
            n = max([nums(nums < now); 0]);
        end
        if isinf(n)
            n = 0;
        end
    end

    function onStepLap(tb, step)
        % The arrows beside a plot tab's Lap dropdown. A zoomed-in x axis stays
        % where it is, to look at the same corner lap after lap.
        k = findPlotTab(tb);
        n = lapBeside(k, step);
        if n == 0, return; end
        p = plotTabs(k);
        xl = [];
        if ~isempty(p.view) && ~isempty(p.axs) && all(isvalid(p.axs)) && max(plotLaps(k, plotRuns(k))) > 0 && ~isequal(p.axs(1).XLim, p.view.full)
            xl = p.axs(1).XLim;
        end
        p.h.lap.Value = n;
        onPlotLap(tb);
        if ~isempty(xl)
            xlim(plotTabs(k).axs(1), xl);
        end
    end

    function keepPlotRuns(k)
        % Write down the runs plot tab k shows, so it goes on showing them
        if plotTabs(k).cfg.follow, return; end
        r = plotRuns(k);
        plotTabs(k).cfg.runs = [reshape(S.res.t(S.res.runStart(r)), [], 1), reshape(S.res.t(S.res.runEnd(r)), [], 1)];
    end

    function onPlotRun(tb)
        % A run chosen in a plot tab's Run dropdown
        k = findPlotTab(tb);
        v = plotTabs(k).h.run.Value;
        res = S.res;
        if isempty(res) || v == -1 || v == -2, return; end
        plotTabs(k).cfg.follow = v == -3;
        plotTabs(k).cfg.ref = [];
        % that lap was of the old run
        if isnumeric(plotTabs(k).cfg.lap)
            plotTabs(k).cfg.lap = 'all';
        end
        if v == 0
            v = S.sel;
            if isempty(v)
                v = 1:numel(res.runName);
            end
        end
        if ~plotTabs(k).cfg.follow
            plotTabs(k).cfg.runs = [reshape(res.t(res.runStart(v)), [], 1), reshape(res.t(res.runEnd(v)), [], 1)];
        end
        setDirty(true);
        fillPlotTab(k);
        rememberTabs();
        drawPlotTab(k);
    end

    function tf = plotIsCurrent(k)
        % Does plot tab k already show its runs, as analysed now?
        p = plotTabs(k);
        r = plotRuns(k);
        tf = ~isempty(p.view) && ~isempty(p.axs) && all(isvalid(p.axs)) && isequal(p.view.key, {p.cfg.x, r, plotLaps(k, r), S.resVer, S.res.runName(r), p.cfg.start});
    end

    function drawPlotTab(k)
        if isempty(k) || isempty(S.view), return; end
        keepPlotRuns(k);
        p = plotTabs(k);
        r = plotRuns(k);
        n = plotLaps(k, r);
        % changing the channels or layout keeps the x zoom; a new run,
        % lap, start or x axis starts from the full range
        key = {p.cfg.x, r, n, S.resVer, S.res.runName(r), p.cfg.start};
        xl = [];
        if ~isempty(p.view) && isequal(p.view.key, key) && all(isvalid(p.axs)) && ~isequal(p.axs(1).XLim, p.view.full)
            xl = p.axs(1).XLim;
        end
        [p.tl, p.axs] = plotXY(p.h.panel, S.res, r, p.cfg, n);
        p.view = struct('key', {key}, 'full', p.axs(1).XLim);
        if ~isempty(xl)
            xlim(p.axs(1), xl);
        end
        plotTabs(k) = p;
        showProbes(k);
        showPeaks(k);
    end

    function showPeaks(k)
        % Max / min marks and table of plot tab k, on the plot just drawn.
        % They are worked out again each time the x axis is zoomed.
        p = plotTabs(k);
        delete(p.peak.h(isgraphics(p.peak.h)));
        p.peak = NO_PEAKS;
        on = ~strcmp(p.cfg.peaks, 'off');
        if on
            r = plotRuns(k);
            p.peak.K = peakLines(S.res, r, plotLaps(k, r), p.cfg);
            on = ~isempty(p.peak.K);
        end
        for ax = p.axs                                         % x only, so a mark never goes off the top
            ax.InteractionOptions.LimitsDimensions = 'xyz';
            if on
                ax.InteractionOptions.LimitsDimensions = 'x';
            end
        end
        n = 0;
        if on
            n = max([p.peak.K.curve]);
        end
        many = n > 1;                                          % several runs or laps: table instead of labels
        p.h.right.RowHeight{3} = many * min(180, 50 + 22 * n);
        p.h.peakTable.Data = {};
        p.axs(1).XAxis.LimitsChangedFcn = '';
        if on
            p.peak.h = plotPeaks(p.axs, p.peak.K, ~many);
            tb = p.tab;
            p.axs(1).XAxis.LimitsChangedFcn = @(~, ~) followPeaks(findPlotTab(tb));
        end
        plotTabs(k) = p;
        followPeaks(k);
    end

    function followPeaks(k)
        % The marks and table of plot tab k, for the part of the x axis on show
        if isempty(k) || isempty(plotTabs(k).peak.K) || ~all(isgraphics(plotTabs(k).peak.h(:))), return; end
        p = plotTabs(k);
        pts = peakPoints(p.peak.K, p.axs(1).XLim);
        movePeaks(p.peak.h, p.peak.K, pts, p.cfg.peaks);
        if max([p.peak.K.curve]) > 1
            [D, heads] = peakCells(p.peak.K, pts, p.cfg);
            p.h.peakTable.ColumnName = heads;
            p.h.peakTable.Data = D;
        end
    end

    function showProbes(k)
        % Probe lines, table and mouse of plot tab k, on the plot just drawn
        p = plotTabs(k);
        delete(p.probe.h(isgraphics(p.probe.h)));
        delete(p.probe.cursor(isgraphics(p.probe.cursor)));
        p.probe = NO_PROBES;
        kind = probeAxis(p.cfg.x);
        on = p.cfg.probeOn && ~isempty(kind);
        if on
            r = plotRuns(k);
            p.probe.C = plotCurves(S.res, r, plotLaps(k, r), p.cfg.start);
            on = ~isempty(p.probe.C) && ~isempty(p.cfg.y);
            if ~on
                p.probe = NO_PROBES;
            end
        end
        if on
            p.probe.h = plotProbes(p.axs, p.cfg.probes.(kind), kind);
            p.probe.cursor = plotProbes(p.axs, NaN, kind);
            set(p.probe.cursor, 'LineStyle', ':');
            p.h.ref.Items = {p.probe.C.name};
            p.h.ref.ItemsData = num2cell(1:numel(p.probe.C));
        else
            p.h.ref.Items = {'-'};
            p.h.ref.ItemsData = {0};
        end
        p.h.right.RowHeight{2} = 180 * on;
        % with probes on, a click places one instead of a data tip (scroll still zooms)
        for ax = p.axs
            if on && ~isappdata(ax, 'mouse')
                setappdata(ax, 'mouse', ax.Interactions);
                ax.Interactions = zoomInteraction('Dimensions', 'x');
            elseif ~on && isappdata(ax, 'mouse')
                ax.Interactions = getappdata(ax, 'mouse');
                rmappdata(ax, 'mouse');
            end
        end
        plotTabs(k) = p;
        fillProbeTable(k);
    end

    function q = probeRef(k)
        % The curve plot tab k's gaps are to: the one at time cfg.ref, or the first
        C = plotTabs(k).probe.C;
        q = 1;
        for c = 1:numel(C) * ~isempty(plotTabs(k).cfg.ref)
            t = S.res.t(C(c).jj([1 end]));
            if plotTabs(k).cfg.ref >= t(1) && plotTabs(k).cfg.ref <= t(2)
                q = c;
                return;
            end
        end
    end

    function fillProbeTable(k)
        p = plotTabs(k);
        if isempty(p.probe.C) || isempty(p.cfg.probes.(probeAxis(p.cfg.x)))
            p.h.table.ColumnName = {''};
            p.h.table.Data = {'No probes yet: click the plot, or type positions beside Probe'};
            p.h.table.ColumnWidth = {'1x'};
        else
            T = probeTable(S.res, p.probe.C, p.cfg, probeRef(k));
            p.h.table.ColumnName = T.Properties.VariableNames;
            p.h.table.Data = probeCells(T, probeRef(k));
            p.h.table.ColumnWidth = 'auto';
        end
        if ~isempty(p.probe.C)
            p.h.ref.Value = probeRef(k);
        end
    end

    function setProbes(k, at)
        % New probe positions for plot tab k (its present x axis): only the
        % lines and the table change
        kind = probeAxis(plotTabs(k).cfg.x);
        plotTabs(k).cfg.probes.(kind) = reshape(unique(at), 1, []);
        fillProbeControls(k);
        showProbes(k);
        setDirty(true);
        rememberTabs();
    end

    function onClearProbes(tb)
        setProbes(findPlotTab(tb), zeros(1, 0));
    end

    function onProbeRef(tb)
        k = findPlotTab(tb);
        q = plotTabs(k).h.ref.Value;
        if q < 1, return; end
        plotTabs(k).cfg.ref = mean(S.res.t(plotTabs(k).probe.C(q).jj([1 end])));
        fillProbeTable(k);
        setDirty(true);
    end

    function [k, x, near] = probeUnderPointer()
        % The plot tab with probes under the pointer (k, empty = none), the
        % x value there, and the probe within 6 pixels (0 = none)
        near = 0;
        x = NaN;
        k = findPlotTab(tabs.SelectedTab);
        if isempty(k) || isempty(plotTabs(k).probe.C)
            k = [];
            return;
        end
        inside = false;
        for ax = plotTabs(k).axs
            if ~inside && isvalid(ax)
                [inside, x] = pointerIn(ax);
                over = ax;
            end
        end
        if ~inside
            k = [];
            return;
        end
        at = plotTabs(k).cfg.probes.(probeAxis(plotTabs(k).cfg.x));
        px = getpixelposition(over);
        [d, q] = min(abs(at - x));
        if ~isempty(at) && d <= 6 * diff(over.XLim) / px(3)
            near = q;
        end
    end

    function x = roundProbe(k, x)
        % To 0.01 s, 0.1 m or 0.1 km/h, and not before the start
        n = 1 + strcmp(probeAxis(plotTabs(k).cfg.x), 't');
        x = max(0, round(x, n));
    end

    function probeDown()
        % Mouse down on a plot tab: grab the probe there, add one, or with
        % the right button remove it
        [k, x, near] = probeUnderPointer();
        if isempty(k), return; end
        kind = probeAxis(plotTabs(k).cfg.x);
        at = plotTabs(k).cfg.probes.(kind);
        if strcmp(fig.SelectionType, 'alt')
            if near > 0
                at(near) = [];
                setProbes(k, at);
            end
            return;
        end
        if near == 0
            x = roundProbe(k, x);
            setProbes(k, [at, x]);
            near = find(plotTabs(k).cfg.probes.(kind) == x, 1);
        end
        plotTabs(k).probe.drag = near;
    end

    function probeMove()
        % Mouse moved on a plot tab: drag the probe held, or show the x value
        k = findPlotTab(tabs.SelectedTab);
        if isempty(k) || isempty(plotTabs(k).probe.C), return; end
        kind = probeAxis(plotTabs(k).cfg.x);
        q = plotTabs(k).probe.drag;
        cursor = plotTabs(k).probe.cursor;
        [over, x, near] = probeUnderPointer();
        if q > 0
            if isempty(over), return; end
            x = roundProbe(k, x);
            plotTabs(k).cfg.probes.(kind)(q) = x;              % sorted when let go
            set(plotTabs(k).probe.h(q, :), 'Value', x);
            plotTabs(k).probe.h(q, 1).Label = probeText(x, kind);
            fillProbeTable(k);
            drawnow('limitrate');
        elseif isempty(over) || near > 0
            set(cursor, 'Value', NaN);
        else
            x = roundProbe(k, x);
            set(cursor, 'Value', x);
            cursor(1).Label = probeText(x, kind);
        end
        if near > 0 || q > 0
            fig.Pointer = 'left';
        end
    end

    function probeUp()
        k = findPlotTab(tabs.SelectedTab);
        if isempty(k) || plotTabs(k).probe.drag == 0, return; end
        plotTabs(k).probe.drag = 0;
        setProbes(k, plotTabs(k).cfg.probes.(probeAxis(plotTabs(k).cfg.x)));
    end

    function onPlotEdit(tb)
        % A control on a plot tab was changed
        k = findPlotTab(tb);
        h = plotTabs(k).h;
        old = plotTabs(k).cfg;
        nodes = channelNodes(h.y);
        listed = arrayfun(@(nd) nd.NodeData, nodes, 'UniformOutput', false);
        ticked = {};
        for nd = reshape(h.y.CheckedNodes, 1, [])
            if ~isempty(nd.NodeData)                           % not a group heading
                ticked{end + 1} = nd.NodeData; %#ok<AGROW>
            end
        end
        cfg = old;
        cfg.x = h.x.Value;
        cfg.layout = h.layout.Value;
        cfg.style = h.style.Value;
        cfg.peaks = h.peaks.Value;
        % channels in list order; ones this log lacks stay chosen for logs that have them
        cfg.y = [listed(ismember(listed, ticked)), old.y(~ismember(old.y, listed))];
        cfg.start = h.start.Value;
        if strcmp(cfg.start, 'speed')
            cfg.start = h.startV.Value;
        end
        kind = probeAxis(old.x);                               % what the typed positions are for
        if ~isempty(kind)
            cfg.probeOn = h.probe.Value;
            [at, ok] = parseProbes(h.at.Value);
            if ok
                cfg.probes.(kind) = at;
            else
                uialert(fig, 'Type probe positions as numbers separated by commas, for example 25, 50, 75.', 'Probe', 'Icon', 'warning');
            end
        end
        if isempty(strtrim(h.name.Value))
            h.name.Value = old.title;
        end
        cfg.title = strtrim(h.name.Value);
        plotTabs(k).cfg = cfg;
        fillProbeControls(k);
        tb.Title = cfg.title;
        drawTabBar();
        setDirty(true);
        rememberTabs();
        drawPlotTab(k);
    end

    function onPickPlot(q)
        % A new plot from the "+" tab; names already used get a number
        names = {};
        if ~isempty(plotTabs)
            a = [plotTabs.cfg];
            names = {a.title};
        end
        cfg = PLOTS{q, 3};
        cfg.title = PLOTS{q, 1};
        if ~isempty(S.res) && ~any(isfinite(S.res.vInv)) && isfield(cfg, 'x')     % no inverter data: GNSS speed instead
            cfg.x = strrep(cfg.x, 'inv', 'gnss');
            cfg.y = unique(strrep(cfg.y, 'inv', 'gnss'), 'stable');
        end
        n = 1;
        while ismember(cfg.title, names)
            n = n + 1;
            cfg.title = sprintf('%s %d', PLOTS{q, 1}, n);
        end
        showNewPlot(addPlotTab(cfg));
    end

    function onDuplicatePlot(tb)
        p = plotTabs(findPlotTab(tb));
        p.cfg.title = [p.cfg.title ' (copy)'];
        new = addPlotTab(p.cfg);
        showNewPlot(new);
    end

    function showNewPlot(tb)
        showTab(tb);
        setDirty(true);
        rememberTabs();
        onTabChanged();
    end

    % ---- 3.17 Opening and closing tabs --------------------------------------
    function tf = isOpen(tb)
        tf = any(tabs.Children == tb);
    end

    function showTab(tb)
        tabs.SelectedTab = tb;
        drawTabBar();
        if tb == tabRuns && mapState.stale
            drawToolMap();
        end
    end

    function drawTabBar()
        % One button per tab under a coloured line (blue = the tab you are
        % on), plus a close button on those that can be closed. Rebuilt only when tabs were opened or closed; otherwise
        % just the names and the highlight are updated.
        kids = tabs.Children;
        n = numel(kids);
        if numel(bar.tabs) ~= n || ~all(bar.tabs == kids)
            delete(tabBar.Children);
            bar.tabs = kids;
            bar.btn = gobjects(1, n);
            bar.x = gobjects(1, n);
            bar.line = gobjects(1, n);
            bar.on = NaN(1, n);
            for q = 1:n
                % "+", Overview & runs, Processing, Log
                tb = kids(q);
                fixed = q <= FIXED_TABS;
                bar.line(q) = uilabel(tabBar, 'Text', '');
                bar.line(q).Layout.Row = 1;
                bar.line(q).Layout.Column = 3 * q - [2 1];
                b = uibutton(tabBar, 'Text', tb.Title, 'ButtonPushedFcn', @(~, ~) onBarClicked(tb));
                b.Layout.Row = 2;
                b.Layout.Column = 3 * q - 2;
                if fixed
                    b.Layout.Column = 3 * q - [2 1];
                end
                bar.btn(q) = b;
                if q == 1
                    b.Tooltip = 'Pick the tabs you want';
                end
                if fixed, continue; end
                b.ContextMenu = tb.ContextMenu;
                b = uibutton(tabBar, 'Text', char(10005), 'Tooltip', 'Close this tab', 'ButtonPushedFcn', @(~, ~) onCloseTab(tb));
                b.Layout.Row = 2;
                b.Layout.Column = 3 * q - 1;
                bar.x(q) = b;
            end
        end
        for q = 1:n
            on = kids(q) == tabs.SelectedTab;
            if bar.on(q) == on && strcmp(bar.btn(q).Text, kids(q).Title), continue; end      % already right
            bar.on(q) = on;
            look = {'FontColor', [0.5 0.5 0.5]};
            bar.line(q).BackgroundColor = [0.6 0.6 0.6];
            if on || q == 1                                    % (a grey "+" would look switched off)
                look = {'FontColorMode', 'auto'};              % the light/dark theme's own colour
            end
            if on
                bar.line(q).BackgroundColor = [0.13 0.55 0.9];
            end
            set(bar.btn(q), 'Text', kids(q).Title, look{:});
            if q > FIXED_TABS
                set(bar.x(q), look{:});
            end
        end
        fitTabBar();
    end

    function fitTabBar()
        % Widths of the tab buttons: name, close button, gap. If they don't
        % all fit, the long names are cut short (the tooltip has them in full)
        % and only the tab you are on keeps its close button, so there is
        % never a scroll bar over the names. Right-click still closes any tab.
        n = numel(bar.btn);
        if n == 0 || ~all(isvalid(bar.btn)), return; end
        W = repmat({'fit', 26, 5}, 1, n);
        full = arrayfun(@(b) 6.4 * numel(b.Text) + 16, bar.btn);      % about the width of each name
        room = getpixelposition(tabs);
        room = room(3) - 5 * n - 4;
        on = bar.on == 1;
        crowded = sum(full) + 26 * (n - 3) > room;
        if crowded
            room = room - full(on) - 26;
            w = full(~on);
            lim = max(full);
            while sum(min(w, lim)) > room && lim > 26
                lim = lim - 1;
            end
            w = min(full, lim);
            w(on) = full(on);
            W(1:3:end) = num2cell(w);
            W(2:3:end) = num2cell(26 * on);
            % no close button here
            W(5) = {0};
            W(8) = {0};
        end
        if ~isequal(tabBar.ColumnWidth, W)
            tabBar.ColumnWidth = W;
        end
        for q = 4:n
            tip = '';
            if crowded
                tip = bar.btn(q).Text;
            end
            if ~strcmp(bar.btn(q).Tooltip, tip)
                bar.btn(q).Tooltip = tip;
            end
        end
    end

    function onBarClicked(tb)
        showTab(tb);
        onTabChanged();
    end

    function onPickView(q)
        % Open a ready-made view, or go to it if it is already open
        if ~isOpen(VIEWS{q, 2})
            VIEWS{q, 2}.Parent = tabs;
            rememberTabs();
        end
        showTab(VIEWS{q, 2});
        onTabChanged();
    end

    function addTabMenu(tb)
        % Right-click menu of a tab that can be closed
        cm = uicontextmenu(fig);
        uimenu(cm, 'Text', 'Close', 'MenuSelectedFcn', @(~, ~) onCloseTab(tb));
        uimenu(cm, 'Text', 'Close others', 'MenuSelectedFcn', @(~, ~) onCloseOthers(tb));
        tb.ContextMenu = cm;
    end

    function onCloseTab(tb)
        % a plot's choices are lost; a view's are kept
        if ~isempty(findPlotTab(tb))
            setDirty(true);
        end
        closeTab(tb);
        rememberTabs();
        onTabChanged();
    end

    function onCloseOthers(tb)
        % not Overview & runs, Processing, Log, "+"
        kids = tabs.Children;
        kids = kids(FIXED_TABS + 1:end);
        kids = kids(kids ~= tb);
        showTab(tb);
        for q = 1:numel(kids)
            if ~isempty(findPlotTab(kids(q)))
                setDirty(true);
            end
            closeTab(kids(q));
        end
        rememberTabs();
        onTabChanged();
    end

    function closeTab(tb)
        if tabs.SelectedTab == tb                 % show the tab on its left
            kids = tabs.Children;
            showTab(kids(find(kids == tb) - 1));
        end
        k = findPlotTab(tb);
        if isempty(k)
            tb.Parent = [];
            return;
        end
        if ~isempty(S.stale)
            S.stale(S.stale == tb) = [];
        end
        plotTabs(k) = [];
        delete(tb.ContextMenu);
        delete(tb);
    end

    function list = openTabs()
        % The optional tabs now open, in order, as saved with a log or
        % session: struct('view', key) for a ready-made view, or a plotTabCfg
        kids = tabs.Children;
        kids = kids(FIXED_TABS + 1:end);
        list = cell(1, numel(kids));
        for q = 1:numel(kids)
            k = findPlotTab(kids(q));
            if ~isempty(k)
                list{q} = plotTabs(k).cfg;
            else
                list{q} = struct('view', VIEWS{cellfun(@(v) v == kids(q), VIEWS(:, 2)), 1});
            end
        end
    end

    function restoreTabs(list)
        % Swap the optional tabs for a saved list (see openTabs). Anything
        % but a list (none saved) leaves the open ones as they are.
        if ~iscell(list), return; end
        kids = tabs.Children;
        for q = FIXED_TABS + 1:numel(kids)
            closeTab(kids(q));
        end
        for q = 1:numel(list)
            if ~isstruct(list{q}), continue; end
            if isfield(list{q}, 'view')
                k = find(strcmp(VIEWS(:, 1), list{q}.view), 1);
                if ~isempty(k)
                    VIEWS{k, 2}.Parent = tabs;
                end
            else
                addPlotTab(list{q});
            end
        end
        drawTabBar();
    end

    function rememberTabs()
        % Keep the open tabs as a MATLAB preference: the next start, and
        % logs with no tabs saved, use them
        list = openTabs();
        for q = 1:numel(list)                           % run times mean nothing in another log
            if isfield(list{q}, 'runs')
                list{q}.runs = zeros(0, 2);
            end
            if isfield(list{q}, 'lap') && isnumeric(list{q}.lap)
                list{q}.lap = 'all';
            end
            if isfield(list{q}, 'ref')
                list{q}.ref = [];
            end
        end
        setpref('IMUAnalyser', 'tabs', jsonencode(struct('tabs', {list})));
    end

    % ---- 3.18 Pop out and Export --------------------------------------------
    function onPopOut()
        % Redraw the current tab's plot in a normal figure window
        if isempty(S.view), return; end
        sel = tabs.SelectedTab;
        [~, base] = fileparts(S.file);
        if sel == tabProc
            [D, nm] = procData();
            plotStep(axes(figure('Name', ['Processing - ' base])), D, nm);
        elseif sel == tabGvsR
            plotGvsR(axes(figure('Name', ['Lat g vs radius - ' base])), S.view, S.P);
        elseif sel == tabApex
            plotApex(axes(figure('Name', ['Apex speed - ' base])), S.view, S.P);
        elseif sel == tabLaps
            plotLapTimes(axes(figure('Name', ['Lap times - ' base])), S.view, handFor(S.view));
        elseif sel == tabGG
            fg = figure('Name', ['g-g and roll - ' base]);
            plotGG(subplot(1, 2, 1, 'Parent', fg), S.view, ggRun.Value, ggOnly.Value, compareSets());
            plotRoll(subplot(1, 2, 2, 'Parent', fg), S.view, ggRun.Value, ggOnly.Value, compareSets());
        elseif sel == tabRuns
            fg = figure('Name', ['Overview and runs - ' base]);
            tl = tiledlayout(fg, 1, 5);
            axA = nexttile(tl, [1 3]);
            axB = nexttile(tl, [1 2]);
            if tlState.bars
                hA = plotLapBars(axA, S.res, S.sel);
                xlim(axA, axTl.XLim);
                setLapTicks(axA, S.res, S.sel);
            else
                hA = plotRunTimeline(axA, S.res, S.sel, strrep(tlSpeed.Value, 'laps', 'gnss'), speedNote());
                xlim(axA, axTl.XLim);
                setTimeTicks(axA, S.res);
            end
            q = lapShown();
            markTimelineLap(hA, S.res, q);
            if q > 0
                gnssLap(plotGnssMap(axB, S.res, []), axB, S.res, q);
            else
                plotGnssMap(axB, S.res, S.sel);
            end
        elseif sel == tabTrack
            r = runDrop.Value;
            if ~isnumeric(r) || r == 0, return; end
            ax = axes(figure('Name', sprintf('Track map %s - %s', S.view.runName{r}, base)));
            plotTrack(ax, S.view, r, lapDrop.Value, colDrop.Value);
            showTurnMarkers(ax, turnChk.Value);
        elseif ~isempty(findPlotTab(sel))
            k = findPlotTab(sel);
            p = plotTabs(k);
            r = plotRuns(k);
            [~, axs] = plotXY(figure('Name', [p.cfg.title ' - ' base]), S.res, r, p.cfg, plotLaps(k, r));
            if ~isempty(p.probe.C)
                kind = probeAxis(p.cfg.x);
                plotProbes(axs, p.cfg.probes.(kind), kind);
            end
            if ~isempty(p.peak.K)                              % they follow the zoom there too
                K = p.peak.K;
                hP = plotPeaks(axs, K, max([K.curve]) == 1);
                follow = @(ruler, ~) movePeaks(hP, K, peakPoints(K, ruler.Limits), p.cfg.peaks);
                axs(1).XAxis.LimitsChangedFcn = follow;
                follow(axs(1).XAxis, []);
            end
        else
            uialert(fig, 'Pick a tab with a plot (any tab except Corners and Log).', ...
                'No plot on this tab', 'Icon', 'info');
        end
    end

    function onExport()
        % Save every plot as PNG and all tables to one .xlsx
        if isempty(S.view), return; end
        folder = uigetdir(fileparts(S.file), 'Folder to save plots and tables');
        figure(fig);
        if isequal(folder, 0), return; end
        [~, base] = fileparts(S.file);
        base = regexprep(base, '[^\w\-\.]', '_');
        % a new spreadsheet each time: writing into an old one would leave its
        % extra rows and sheets behind
        xl = fullfile(folder, sprintf('%s_results.xlsx', base));
        if isfile(xl)
            warnState = warning('off', 'MATLAB:DELETE:Permission');
            delete(xl);
            warning(warnState);
            if isfile(xl)
                uialert(fig, sprintf('%s is open in another program (Excel?). Close it and Export again.', ...
                    [base '_results.xlsx']), 'Export', 'Icon', 'warning');
                return;
            end
        end
        dlg = uiprogressdlg(fig, 'Title', 'Exporting', 'Indeterminate', 'on');
        drawAllTabs();                          % every plot shows the current selection
        cleanup = onCleanup(@() close(dlg));

        plotsToSave = {axTl, 'overview_runs';  axMap, 'gnss_map'};       % plots: the open tabs only
        if isOpen(tabGvsR)
            plotsToSave(end + 1, :) = {axGR, 'latg_vs_radius'};
        end
        if isOpen(tabApex)
            plotsToSave(end + 1, :) = {axApex, 'apex_speed'};
        end
        if isOpen(tabLaps)
            plotsToSave(end + 1, :) = {axLaps, 'lap_times'};
        end
        if isOpen(tabGG)
            plotsToSave(end + 1, :) = {axGG, 'gg_diagram'};
            plotsToSave(end + 1, :) = {axRoll, 'roll_vs_latg'};
        end
        for k = 1:numel(plotTabs)               % plot tabs: numbered, as names can repeat
            plotsToSave(end + 1, :) = {plotTabs(k).tl, sprintf('plot%d_%s', k, regexprep(plotTabs(k).cfg.title, '[^\w\-]', '_'))}; %#ok<AGROW>
        end
        for k = 1:size(plotsToSave, 1)
            exportgraphics(plotsToSave{k, 1}, fullfile(folder, sprintf('%s_%s.png', base, plotsToSave{k, 2})), 'Resolution', 200);
        end
        % track maps: every run whole, plus its best lap if it has laps (a run
        % named like an earlier one gets _1, _2... so neither overwrites the other)
        runFiles = matlab.lang.makeUniqueStrings(regexprep(S.view.runName(:)', '[^\w\-]', '_'));
        for r = 1:numel(S.view.runName) * isOpen(tabTrack)
            rn = runFiles{r};
            plotTrack(axTrack, S.view, r, 0, colDrop.Value);
            showTurnMarkers(axTrack, turnChk.Value);
            exportgraphics(axTrack, fullfile(folder, sprintf('%s_track_%s.png', base, rn)), 'Resolution', 200);
            if S.view.bestLap(r) > 0
                plotTrack(axTrack, S.view, r, S.view.bestLap(r), colDrop.Value);
                showTurnMarkers(axTrack, turnChk.Value);
                exportgraphics(axTrack, fullfile(folder, sprintf('%s_track_%s_bestlap.png', base, rn)), 'Resolution', 200);
            end
        end
        trackKey = {};
        % put the on-screen track map back
        if isOpen(tabTrack)
            drawTrack();
        end

        try
            writeResultsXlsx(xl, S.view, cornerMask(), S.cValid, handFor(S.view), probeSheets());
        catch err
            delete(cleanup);
            uialert(fig, sprintf('The plots were saved, but not %s:\n%s', [base '_results.xlsx'], err.message), 'Export');
            return;
        end
        delete(cleanup);
        what = 'the whole session';
        if ~isempty(S.sel) && numel(S.sel) < numel(S.res.runName)
            what = sprintf('the %d selected runs', numel(S.sel));
        end
        uialert(fig, sprintf('Saved the plots on your open tabs and %s (%s) to\n%s', [base '_results.xlsx'], what, folder), 'Export done', 'Icon', 'success');
    end

    function P = probeSheets()
        % The probe tables of the open plot tabs, for the spreadsheet: {tab name, table}
        P = cell(0, 2);
        for k = 1:numel(plotTabs)
            p = plotTabs(k);
            if ~isempty(p.probe.C) && ~isempty(p.cfg.probes.(probeAxis(p.cfg.x)))
                P(end + 1, :) = {p.cfg.title, probeTable(S.res, p.probe.C, p.cfg, probeRef(k))}; %#ok<AGROW>
            end
        end
    end

    % ---- 3.19 Draggable dividers (and the window's mouse callbacks) ----------
    function k = hitDivider()
        % Which divider is under the mouse: 1 = main, 2 = lap times, 3 = map, 0 = none
        k = 0;
        if ~isempty(startScreen), return; end
        cp = fig.CurrentPoint;
        p = mainSplit.Position;                       % in figure pixels
        if cp(1) >= p(1) - 4 && cp(1) <= p(1) + p(3) + 4 && cp(2) >= p(2) && cp(2) <= p(2) + p(4)
            k = 1;
            return;
        end
        if tabs.SelectedTab == tabRuns
            p = getpixelposition(edSplit, true);
            if cp(1) >= p(1) - 3 && cp(1) <= p(1) + p(3) + 3 && cp(2) >= p(2) && cp(2) <= p(2) + p(4)
                k = 3;
            end
        elseif tabs.SelectedTab == tabLaps
            % q is relative to the tab
            tp = getpixelposition(tabs, true);
            q = lapSplit.Position;
            x0 = tp(1) + q(1);
            if cp(1) >= x0 - 4 && cp(1) <= x0 + q(3) + 6 && cp(2) >= tp(2) && cp(2) <= tp(2) + tp(4) - 30
                k = 2;
            end
        end
    end

    function onMouseDown(~, ~)
        k = hitDivider();
        if k == 0
            if tabs.SelectedTab == tabRuns
                editorDown();
            else
                probeDown();
            end
            return;
        end
        if k == 1 && strcmp(fig.SelectionType, 'open')         % double-click
            showLeft(~left.Visible);
            return;
        end
        drag.active = k;
        drag.x0 = fig.CurrentPoint(1);
        drag.dx = 0;
        switch k
            case 1
                drag.w0 = main.ColumnWidth{1};
            case 2
                drag.w0 = lapGrid.ColumnWidth{3};
            case 3
                p = getpixelposition(edPlots, true);
                q = getpixelposition(edSplit, true);
                drag.w0 = p(1) + p(3) - q(1) - q(3);
                drag.total = p(3) - q(3);
        end
        % only a line follows the mouse; the panels are resized once, on release
        % (resizing them on every move redraws every plot each time)
        if ~isempty(drag.ghost) && isvalid(drag.ghost)
            delete(drag.ghost);
        end
        bars = [mainSplit lapSplit edSplit];
        r = getpixelposition(bars(k), true);
        drag.gx = r(1);
        drag.ghost = uipanel(fig, 'Position', [r(1) r(2) max(r(3), 4) r(4)], 'BackgroundColor', [0.16 0.42 0.72], 'BorderType', 'none');
    end

    function onMouseMove(~, ~)
        if drag.active == 0
            % not dragging a divider: resize cursor over one, else the run editor
            if tool.drag == 0 && hitDivider() > 0
                fig.Pointer = 'left';
            elseif tabs.SelectedTab == tabRuns
                editorMove();
            else
                fig.Pointer = 'arrow';
                probeMove();
            end
            return;
        end
        % how far the divider has moved, kept within the limits of each side
        dx = fig.CurrentPoint(1) - drag.x0;
        if drag.active == 1
            if ~left.Visible                                   % hidden: a pull to the right brings it back
                w = (dx > 20) * leftFits();
            elseif drag.w0 + dx < 150                          % far enough left: hide it
                w = 0;
            else
                w = min(max(drag.w0 + dx, 260), fig.Position(3) - 400);
            end
            dx = w - drag.w0;
        elseif drag.active == 3
            dx = drag.w0 - min(max((drag.w0 - dx) / drag.total, 0.2), 0.8) * drag.total;
        else
            dx = drag.w0 - min(max(drag.w0 - dx, 200), tabs.Position(3) - 250);
        end
        drag.dx = dx;
        if ~isempty(drag.ghost) && isvalid(drag.ghost)
            drag.ghost.Position(1) = drag.gx + dx;
        end
    end

    function onMouseUp(~, ~)
        if ~isempty(drag.ghost) && isvalid(drag.ghost)
            delete(drag.ghost);
        end
        drag.ghost = [];
        if drag.active == 1
            w = drag.w0 + drag.dx;
            if left.Visible && w > 0
                leftWidth = w;
            end
            showLeft(w > 0);
        elseif drag.active == 2
            lapGrid.ColumnWidth = {'1x', 8, drag.w0 - drag.dx};
        elseif drag.active == 3
            setMapShare((drag.w0 - drag.dx) / drag.total);
            f = sscanf(edPlots.ColumnWidth{3}, '%f');
            setpref('IMUAnalyser', 'mapShare', f);
            fitMap();
        end
        drag.active = 0;
        editorUp();
        probeUp();
    end

    function showLeft(on)
        % Show the left panel at its last width, or hide it (the grey bar stays)
        left.Visible = on;
        main.ColumnWidth = {on * leftFits(), 8, '1x'};
    end

    function onTabsResized()
        % The window changed size: keep the left panel within it
        if left.Visible && main.ColumnWidth{1} ~= leftFits()
            showLeft(true);
        end
        fitTabBar();
    end

    function w = leftFits()
        % The left panel's width, less if the window has become too small for it
        w = max(min(leftWidth, fig.Position(3) - 400), 150);
    end

    % ---- 3.20 Processing tab ------------------------------------------------

    function X = getProc()
        % The settings on the Processing tab, as fields of P
        X = struct('speedSource', speedDrop.Value, 'attitude', attDrop.Value);
        for k = 1:size(PROCESSING, 1)
            X.(PROCESSING{k, 1}) = proc.box.(PROCESSING{k, 1}).Value;
        end
    end

    function setProc(X)
        speedDrop.Value = X.speedSource;
        attDrop.Value = X.attitude;
        for k = 1:size(PROCESSING, 1)
            proc.box.(PROCESSING{k, 1}).Value = X.(PROCESSING{k, 1});
        end
    end

    function onProcReset()
        X = cell2struct(PROCESSING(:, 3), PROCESSING(:, 1));
        X.speedSource = 'wheel';
        X.attitude = 'corr';
        setProc(X);
        drawProc();
    end

    function onProcStep(key)
        % A step was clicked, or its setting changed: show its graph
        proc.step = key;
        drawProc();
    end

    function [D, nm] = procData()
        % The chosen step before and after, on the first of the selected runs
        nm = 'No runs';
        jj = [];
        proc.run = [];
        r = min([S.sel(:); numel(S.res.runName)]);
        if isempty(S.sel)
            r = min(1, numel(S.res.runName));
        end
        if r > 0
            nm = S.res.runName{r};
            jj = (S.res.runStart(r):S.res.runEnd(r))';
            proc.run = [S.res.runStart(r), S.res.runEnd(r)];
            if numel(S.sel) > 1
                nm = sprintf('%s (first of the %d runs selected)', nm, numel(S.sel));
            end
        end
        D = stepSignals(S.prep, S.P, getSettings(), proc.step, procShow.Value, jj);
    end

    function drawProc()
        % The rows (chosen step, what each did) and the graph. The settings
        % typed are only tried out on the graph: Analyse uses them.
        k = find(strcmp(STEPS(:, 1), proc.step));
        for q = 1:size(STEPS, 1)
            set(proc.btn(q), 'FontWeight', 'normal', 'FontColorMode', 'auto');
        end
        set(proc.btn(k), 'FontWeight', 'bold', 'FontColor', [0.13 0.55 0.9]);
        sig = STEPS{k, 5};
        if ~isequal(procShow.ItemsData, sig(:, 1)')
            was = procShow.Value;
            procShow.Items = sig(:, 2)';
            procShow.ItemsData = sig(:, 1)';
            if ismember(was, sig(:, 1))
                procShow.Value = was;
            end
        end
        set([procShow procShowLbl], 'Visible', size(sig, 1) > 1);
        if isempty(S.res) || isempty(S.prep), return; end
        did = stepResults(S.prep, S.P);
        for q = 1:size(STEPS, 1)
            proc.did(q).Text = did.(STEPS{q, 1});
        end
        ran = proc.run;                                          % same run: the zoom stays
        xl = axProc.XLim;
        zoomed = strcmp(axProc.Visible, 'on') && ~isequal(getappdata(axProc, 'whole'), xl);
        [D, nm] = procData();
        plotStep(axProc, D, nm);
        setappdata(axProc, 'whole', axProc.XLim);
        if zoomed && isequal(ran, proc.run) && ~isempty(D.before)
            axProc.XLim = xl;
        end
        axProc.Interactions = [zoomInteraction('Dimensions', 'x'), panInteraction('Dimensions', 'x')];
        X = getProc();
        changed = any(cellfun(@(q) ~isequaln(X.(q), S.P.(q)), fieldnames(X)));
        procNote.Text = 'The settings apply to the whole log, not just this run.';
        procNote.FontColor = [0.5 0.5 0.5];
        if changed
            procNote.Text = 'Changed, preview only: press Analyse (top bar) to use the new settings on the whole log.';
            procNote.FontColor = [0.85 0.45 0.1];
        end
        if ~isempty(D.before) && ~isempty(D.note)
            procNote.Text = [D.note '. ' procNote.Text];
        end
    end
end

% The analysis (section 4), tables (5), plots (6), files (7) and helpers (8) are in
% the "private" folder next to this file, one function per file. MATLAB
% finds them automatically for this app (and only for it), so nothing
% needs adding to the path. Start with private/imuPrepare.m and
% private/imuSegment.m for the analysis.
