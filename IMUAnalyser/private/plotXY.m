function [tl, axs] = plotXY(parent, res, r, cfg, laps)
% A plot tab: the channels cfg.y against cfg.x (see plotTabCfg) for run r
% (several run numbers = overlaid, 0 = all runs). Drawn in parent (a panel or figure), which
% is cleared first, unless it already shows one run with the same choices:
% then only the data is changed, which is much quicker. One plot has a y axis per unit (left and right); with
% more than two units, or cfg.layout = 'stack', each unit gets its own panel
% with the x axes linked. Returns the layout and its axes.
% laps = the lap number to show of each run in r (0 or omitted = whole run,
% -1 = every lap, overlaid).
% Time/distance into run then becomes into lap; of several runs, those
% without a lap to show are left out. Whole runs start at cfg.start (see
% runZero); those that never reach it are left out, and the title says so.
runs = r(:)';
if isequal(r, 0)
    runs = 1:numel(res.runName);
end
if nargin < 5
    laps = zeros(size(runs));
end
every = any(laps == -1);                               % all laps, overlaid
if every
    runs = runs(ismember(runs, res.laps(:, 1)));
    laps = -ones(size(runs));
    cfg.x = regexprep(cfg.x, {'^tRunS$', '^dRun$'}, {'tLap', 'dLap'});
elseif any(laps > 0)
    runs = runs(laps > 0);
    laps = laps(laps > 0);
    cfg.x = regexprep(cfg.x, {'^tRunS$', '^dRun$'}, {'tLap', 'dLap'});
end
zero = NaN(size(runs));                                % whole runs: the sample they start at
missing = '';
if ~every && ~any(laps > 0) && all(runs >= 1 & runs <= numel(res.runName))
    zero = arrayfun(@(r) runZero(res, r, cfg.start), runs);
    missing = strjoin(res.runName(runs(isnan(zero))), ', ');
    runs = runs(~isnan(zero));
    laps = laps(~isnan(zero));
    zero = zero(~isnan(zero));
end
[~, ~, yItems, yKeys] = plotTabItems(res);
y = cfg.y(ismember(cfg.y, yKeys));                % only what this log has
msg = '';
if every && isempty(runs)
    msg = 'No laps here: pick a run with laps, or "Whole run" under Lap';
elseif isempty(runs) && ~isempty(missing)
    msg = sprintf('%g km/h is never reached from below in %s.', cfg.start, missing);
elseif isempty(runs) || any(runs < 1 | runs > numel(res.runName))
    msg = 'No runs selected';
elseif isempty(cfg.y)
    msg = 'Tick one or more channels on the left';
elseif isempty(y)
    msg = 'This log has no data for the ticked channels';
elseif ismember(cfg.x, {'inv', 'slip', 'vert', 'roll', 'pitch', 'thr', 'brk', 'str', 'sats', 'hacc', 'pdop'}) && ~ismember(cfg.x, yKeys)
    msg = 'This log has no data for the x axis channel';
end
if ~isempty(msg)
    tl = startOver(parent);
    axs = nexttile(tl);
    axis(axs, 'off');
    text(axs, 0.5, 0.5, msg, 'Units', 'normalized', 'HorizontalAlignment', 'center');
    return;
end

nY = numel(y);
nR = numel(runs);
runTxt = reshape(res.runName(runs), 1, []);            % run names, with the lap if one is shown
if any(laps > 0)
    for q = 1:nR
        runTxt{q} = sprintf('%s lap %d', runTxt{q}, laps(q));
    end
end
name = cell(1, nY);
lbl = cell(1, nY);
unit = cell(1, nY);
for k = 1:nY
    name{k} = yItems{strcmp(yKeys, y{k})};
    [~, lbl{k}, unit{k}] = channelValues(res, y{k}, res.runStart(runs(1)), runs(1));
end
units = unique(unit, 'stable');
nU = numel(units);
stacked = nU > 1 && (strcmp(cfg.layout, 'stack') || nU > 2);
nP = 1;
if stacked
    nP = nU;
end
% What is already drawn is reused as far as it can be (making axes is slow):
% the same axes (x axis and units) keep their axes; the same lines as well
% (channels, number of runs, style) only get new data.
axSig = {cfg.x, units, stacked};
lineSig = {nR, y, name, cfg.style};
old = getappdata(parent, 'plotXY');
sameAxes = ~isempty(old) && isequal(old.axSig, axSig) && all(isvalid(old.axs));
reuse = sameAxes && isequal(old.lineSig, lineSig) && all(isgraphics(old.hs(:)));
if sameAxes
    tl = old.tl;
    axs = old.axs;
    cuts = old.cuts;
    delete(findall(parent, 'Type', 'datatip'));
    if reuse
        hs = old.hs;
    else
        delete(old.hs(isgraphics(old.hs)));
        hs = gobjects(nY, nR);
    end
    for p = 1:nP                                       % undo any zooming
        axs(p).XLimMode = 'auto';
        for q = 1:numel(axs(p).YAxis)
            axs(p).YAxis(q).LimitsMode = 'auto';
        end
    end
else
    tl = startOver(parent);
    tl.GridSize = [nP 1];
    % cuts: lap lines of each panel
    axs = gobjects(1, nP);
    hs = gobjects(nY, nR);
    cuts = cell(1, nP);
    for p = 1:nP
        axs(p) = nexttile(tl, p);
        hold(axs(p), 'on');
    end
end

% One channel: a colour per run. Several: a colour per channel, and the
% runs told apart by line style (or marker).
if nY == 1
    cols = runColours(nR);
else
    cols = runColours(nY);
end
lineStyles = {'-', '--', ':', '-.'};
markers = {'.', 'x', '+', 'o'};
overTime = ismember(cfg.x, {'tRunS', 'dRun', 'tLap', 'dLap'});
asLine = strcmp(cfg.style, 'line') || (strcmp(cfg.style, 'auto') && overTime);
step = max(10, ceil(sum(res.runEnd(runs) - res.runStart(runs) + 1) / 60000));   % 10 Hz, thinner if very long
for q = 1:nR
    rr = runs(q);
    jj = (res.runStart(rr):step:res.runEnd(rr))';
    if ~isnan(zero(q))                                 % whole run, from its start
        jj = (zero(q):step:res.runEnd(rr))';
    end
    if laps(q) > 0                                     % one lap: every sample
        jj = (res.runStart(rr):res.runEnd(rr))';
        jj = jj(res.lapOf(jj) == laps(q));
    elseif every
        jj = jj(res.lapOf(jj) > 0);
    end
    if ~isnan(zero(q)) && ~strcmp(cfg.start, 'run') && ismember(cfg.x, {'tRunS', 'dRun'})
        [x, xl] = fromStart(res, cfg, jj);
    else
        [x, xl] = channelValues(res, cfg.x, jj, rr);
    end
    % gaps: leave a NaN row where the logger was off or a new lap starts
    cut = diff(res.t(jj)) > maxGap() + step / res.fs;
    if every
        cut = cut | diff(res.lapOf(jj)) ~= 0;
    end
    at = (1:numel(jj))' + [0; cumsum(cut(:))];
    when = strings(at(end), 1);
    when(at) = tStr(res, res.t(jj));
    lap = spread(res.lapOf(jj), at);
    xs = spread(x, at);
    for k = 1:nY
        ys = spread(channelValues(res, y{k}, jj, rr), at);
        if reuse
            set(hs(k, q), 'XData', xs, 'YData', ys);
            addTips(hs(k, q), lbl{k}, ys, xl, xs, 'Run', repmat(res.runName(rr), at(end), 1), 'Lap', lap, 'Time', when);
            continue;
        end
        ax = axs(1);
        if stacked
            ax = axs(strcmp(units, unit{k}));
        elseif nU == 2
            side = 'left';
            if strcmp(unit{k}, units{2})
                side = 'right';
            end
            yyaxis(ax, side);
        end
        c = cols(k, :);
        if nY == 1
            c = cols(q, :);
        end
        s = 1;
        if nY > 1
            s = mod(q - 1, 4) + 1;
        end
        if asLine
            look = {'LineStyle', lineStyles{s}, 'Marker', 'none', 'LineWidth', 1.1};
        else
            look = {'LineStyle', 'none', 'Marker', markers{s}, 'MarkerSize', 5};
        end
        h = plot(ax, xs, ys, 'Color', c, look{:});
        addTips(h, lbl{k}, ys, xl, xs, 'Run', repmat(res.runName(rr), at(end), 1), 'Lap', lap, 'Time', when);
        hs(k, q) = h;
    end
end

% y labels, legends (names can change with the same lines: other runs, laps)
relabel = ~reuse || nR > 1;
common = struct('kmh', 'Speed (km/h)', 'g', 'g', 'm', 'Radius (m)', 'degs', 'Yaw rate (deg/s)', 'deg', 'Angle (deg)', 'lap', 'Lap', 'pct', 'Pedals, steering (%)', ...
    'sats', 'Satellites', 'acc', 'GNSS accuracy (m)', 'pdop', 'PDOP');
for u = 1:nU * relabel
    in = find(strcmp(unit, units{u}));
    txt = common.(regexprep(units{u}, '\W', ''));
    if isscalar(in)
        txt = lbl{in};
    end
    if stacked
        ylabel(axs(u), txt);
        addLegend(axs(u), hs(in, :), name(in), runTxt);
    else
        if nU == 2
            sides = {'left', 'right'};
            yyaxis(axs(1), sides{u});
            c = axs(1).XColor;
            if isscalar(in)
                c = cols(in, :);
            end
            axs(1).YColor = c;                          % axis in its channel's colour
        end
        ylabel(axs(1), txt);
    end
end
if ~stacked && relabel
    if nU == 2
        yyaxis(axs(1), 'left');
    end
    addLegend(axs(1), hs, name, runTxt);
end

% lap cuts (dashed; grey = mis-cut) when one run is drawn along its length
[LAP, ~] = columnIndex();
rows = find(res.laps(:, LAP.run) == runs(1));
xCut = zeros(0, 1);
labels = strings(0, 1);
grey = zeros(0, 1);
if nR == 1 && ismember(cfg.x, {'tRunS', 'dRun'}) && ~isempty(rows)
    x0 = 0;                                            % a later start shifts them
    if ~isnan(zero) && zero > res.runStart(runs)
        x0 = channelValues(res, cfg.x, zero, runs);
    end
    xc = channelValues(res, cfg.x, res.laps(rows, LAP.startIdx), runs) - x0;
    xEnd = channelValues(res, cfg.x, res.laps(rows(end), LAP.endIdx), runs) - x0;
    ok = res.lapValid(rows);
    ok = ok(:);
    xCut = [xc(:); xEnd];
    labels = [compose("L%d", res.laps(rows, LAP.num)); ""];
    grey = [0.4 + 0.3 * ~ok; 0.4];
end
for p = 1:nP
    % lap numbers on the top panel only
    if p > 1
        labels(:) = "";
    end
    cuts{p} = lapLines(axs(p), cuts{p}, xCut, labels, grey);
end

for p = 1:nP
    grid(axs(p), 'on');
end
xlabel(axs(nP), xl);
if nP > 1
    set(axs(1:nP - 1), 'XTickLabel', {});
end
% x range set here rather than by MATLAB: with it fixed, the panels can be
% linked by linkprop, which is far quicker than linkaxes
lo = Inf;
hi = -Inf;
for h = hs(:)'
    lo = min([lo, min(h.XData)]);
    hi = max([hi, max(h.XData)]);
end
if overTime && hi > 0
    set(axs, 'XLim', [0 hi]);
elseif nP > 1 && hi > lo
    set(axs, 'XLim', [lo hi] + [-0.03 0.03] * (hi - lo));
end
% kept with the axes, or the link is lost
if nP > 1 && ~sameAxes
    setappdata(axs(1), 'linkX', linkprop(axs, 'XLim'));
end
ttl = runTxt{1};
if nR > 1
    ttl = sprintf('%d runs', nR);
    if every
        ttl = ['all laps of ' ttl];
    elseif any(laps > 0)
        ttl = ['one lap of ' ttl];
    end
elseif every
    ttl = [ttl ', all laps'];
end
if ~isempty(missing)
    ttl = sprintf('%s (left out, never up to %g km/h: %s)', ttl, cfg.start, missing);
end
title(axs(1), sprintf('%s - %s', cfg.title, ttl), 'FontWeight', 'normal', 'Interpreter', 'none');
setappdata(parent, 'plotXY', struct('axSig', {axSig}, 'lineSig', {lineSig}, 'tl', tl, 'axs', axs, 'hs', hs, 'cuts', {cuts}));
end

function [x, xl] = fromStart(res, cfg, jj)
% Time or distance counted from the first of samples jj (see runZero), not
% from the start of the run
if strcmp(cfg.x, 'tRunS')
    x = reshape(res.t(jj) - res.t(jj(1)), [], 1);
    xl = sprintf('Time since %g km/h (s)', cfg.start);
else
    d = distanceAlong(res, jj(1):jj(end));
    x = d(jj - jj(1) + 1);
    xl = sprintf('Distance since %g km/h (m)', cfg.start);
end
end

function tl = startOver(parent)
% Clear the parent and start a new layout
delete(parent.Children);
setappdata(parent, 'plotXY', []);
tl = tiledlayout(parent, 1, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
end

function z = spread(v, at)
% v placed at rows at, NaN in the rows between
z = NaN(at(end), 1);
z(at) = v;
end

function h = lapLines(ax, h, x, labels, grey)
% Dashed lines at x, reusing the lines h that are there already (making
% them is slow). labels and grey (how light, 0 to 1): one per line.
n = numel(x);
if numel(h) > n
    delete(h(n + 1:end));
    h = h(1:n);
end
if numel(h) < n
    new = xline(ax, x(numel(h) + 1:n)', '--', 'HandleVisibility', 'off', 'FontSize', 8, ...
        'LabelOrientation', 'horizontal', 'LabelHorizontalAlignment', 'right');
    set(new, 'PickableParts', 'none');
    h = [h(:); new(:)];
end
for q = 1:n
    set(h(q), 'Value', x(q), 'Label', labels(q), 'Color', grey(q) * [1 1 1]);
end
end

function addLegend(ax, hs, chan, runName)
% Channel names, run names, or both if there are several of each
[nC, nR] = size(hs);
if nC * nR == 1                                        % the axis label says it
    legend(ax, 'off');                                 % (one may be left from more lines)
    return;
end
if nC > 1 && nC * nR > 12                              % too many to list: channels only
    legend(ax, hs(:, 1), chan, 'Location', 'northeast', 'Interpreter', 'none');
    return;
end
txt = cell(nC, nR);
for k = 1:nC
    for q = 1:nR
        if nR == 1
            txt{k, q} = chan{k};
        elseif nC == 1
            txt{k, q} = runName{q};
        else
            txt{k, q} = sprintf('%s - %s', chan{k}, runName{q});
        end
    end
end
legend(ax, hs(:), txt(:), 'Location', 'northeast', 'Interpreter', 'none');
end
