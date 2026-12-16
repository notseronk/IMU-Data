function cfg = plotTabCfg(c)
% What a plot tab shows, as saved with the log or session:
%   title   tab name
%   x       x axis (a key of plotTabItems)
%   y       cell array of y channels (keys of plotTabItems)
%   layout  'one' = one plot (second y axis for a second unit), 'stack' = a panel per unit
%   style   'auto' (lines against time/distance, dots otherwise), 'line' or 'dots'
% plotTabCfg()  = a new plot; plotTabCfg(c) = c with anything missing or
% unknown (e.g. a hand-edited file) replaced by the default.
cfg = struct('title', 'Plot', 'x', 'tRunS', 'y', {{'gnss', 'lat'}}, 'layout', 'one', 'style', 'auto');
if nargin < 1 || ~isstruct(c), return; end
[~, xKeys, ~, yKeys] = plotTabItems([]);
if isfield(c, 'title') && ~isempty(c.title), cfg.title = char(c.title); end
if isfield(c, 'x') && ismember(char(c.x), xKeys), cfg.x = char(c.x); end
if isfield(c, 'y')
    y = cellstr(string(c.y));  cfg.y = reshape(y(ismember(y, yKeys)), 1, []);
end
if isfield(c, 'layout') && ismember(char(c.layout), {'one', 'stack'}), cfg.layout = char(c.layout); end
if isfield(c, 'style') && ismember(char(c.style), {'auto', 'line', 'dots'}), cfg.style = char(c.style); end
end
