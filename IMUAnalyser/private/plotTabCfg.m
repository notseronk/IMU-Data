function cfg = plotTabCfg(c)
% What a plot tab shows, as saved with the log or session:
%   title   tab name
%   x       x axis (a key of plotTabItems)
%   y       cell array of y channels (keys of plotTabItems)
%   layout  'one' = one plot (second y axis for a second unit), 'stack' = a panel per unit
%   style   'auto' (lines against time/distance, dots otherwise), 'line' or 'dots'
%   runs    the runs it shows, rows of [start end] (logger time, s), so that a
%           renamed, cropped or renumbered run is still found; empty = not
%           chosen yet
%   follow  true = shows whatever is selected in the session tree instead
%   start   where a whole run's time and distance count from: 'run' (its
%           start) or a speed in km/h (see runZero)
%   probeOn true = probes on, with their table under the plot
%   probes  their positions: .t (s), .d (m), .v (km/h), one list per kind of x axis
%   peaks   mark the highest / lowest sample of each line in view: 'off', 'max', 'min' or 'both'
%   ref     the curve the probe gaps are to: a time (s, logger) inside it; empty = the first
%   lap     'all' = the whole run, 'each' = every lap, overlaid, 'best' = its
%           best lap, or one lap as
%           [start end] (logger time, s)
% plotTabCfg()  = a new plot; plotTabCfg(c) = c with anything missing or
% unknown (e.g. a hand-edited file) replaced by the default.
cfg = struct('title', 'Plot', 'x', 'tRunS', 'y', {{'gnss', 'lat'}}, 'layout', 'one', 'style', 'auto', ...
    'runs', zeros(0, 2), 'follow', false, 'lap', 'all', ...
    'start', 'run', 'probeOn', false, 'probes', struct('t', zeros(1, 0), 'd', zeros(1, 0), 'v', zeros(1, 0)), 'ref', [], 'peaks', 'off');
if nargin < 1 || ~isstruct(c), return; end
[~, xKeys, ~, yKeys] = plotTabItems([]);
if isfield(c, 'x') && ismember(char(c.x), {'tLap', 'dLap'})      % saved when into run / into lap were separate x axes
    if ~isfield(c, 'lap') || isequal(c.lap, 'all')
        c.lap = 'each';
    end
    c.x = strrep(strrep(char(c.x), 'tLap', 'tRunS'), 'dLap', 'dRun');
end
if isfield(c, 'x') && strcmp(c.x, 'speed')             % saved when the speed used in the analysis was a channel too
    c.x = 'inv';
end
if isfield(c, 'title') && ~isempty(c.title)
    cfg.title = char(c.title);
end
if isfield(c, 'x') && ismember(char(c.x), xKeys)
    cfg.x = char(c.x);
end
if isfield(c, 'y')
    y = cellstr(string(c.y));
    y(strcmp(y, 'speed')) = {'inv'};
    y = unique(y, 'stable');
    cfg.y = reshape(y(ismember(y, yKeys)), 1, []);
end
if isfield(c, 'layout') && ismember(char(c.layout), {'one', 'stack'})
    cfg.layout = char(c.layout);
end
if isfield(c, 'style') && ismember(char(c.style), {'auto', 'line', 'dots'})
    cfg.style = char(c.style);
end
if isfield(c, 'runs') && isnumeric(c.runs) && mod(numel(c.runs), 2) == 0 && ~isempty(c.runs)
    % JSON turns one row into a column
    if numel(c.runs) == 2
        cfg.runs = reshape(c.runs, 1, 2);
    else
        cfg.runs = c.runs;
    end
end
if isfield(c, 'follow') && isscalar(c.follow)
    cfg.follow = isequal(logical(c.follow), true);
end
if isfield(c, 'lap')
    if isnumeric(c.lap) && numel(c.lap) == 2
        cfg.lap = reshape(c.lap, 1, 2);
    elseif (ischar(c.lap) || isstring(c.lap)) && ismember(char(c.lap), {'best', 'each'})
        cfg.lap = char(c.lap);
    end
end
if isfield(c, 'start')
    if isnumeric(c.start) && isscalar(c.start) && c.start > 0
        cfg.start = double(c.start);
    end
end
if isfield(c, 'probeOn') && isscalar(c.probeOn)
    cfg.probeOn = isequal(logical(c.probeOn), true);
end
if isfield(c, 'probes') && isstruct(c.probes) && isscalar(c.probes)
    for f = {'t', 'd', 'v'}
        if isfield(c.probes, f{1}) && isnumeric(c.probes.(f{1}))
            at = double(reshape(c.probes.(f{1}), 1, []));
            cfg.probes.(f{1}) = reshape(unique(at(isfinite(at) & at >= 0)), 1, []);
        end
    end
end
if isfield(c, 'peaks') && (ischar(c.peaks) || isstring(c.peaks)) && ismember(char(c.peaks), {'off', 'max', 'min', 'both'})
    cfg.peaks = char(c.peaks);
end
if isfield(c, 'ref') && isnumeric(c.ref) && isscalar(c.ref)
    cfg.ref = double(c.ref);
end
end
