function K = peakLines(res, runs, laps, cfg)
% The lines a plot tab draws, at every recorded sample (the plot itself is
% thinned), for its max / min marks. runs and laps as in plotXY; cfg: the tab
% (plotTabCfg). One element per channel of each run or lap: curve (1, 2...:
% which run or lap), name (of that), lbl and unit (of the channel), colour
% (as plotted), x and y.
C = plotCurves(res, runs, laps, cfg.start);
[~, ~, ~, keys] = plotTabItems(res);
chans = cfg.y(ismember(cfg.y, keys));                  % only what this log has
drawn = unique([C.run], 'stable');
cols = runColours(numel(chans));                       % as in plotXY: a colour per channel, or per run if only one
if isscalar(chans)
    cols = runColours(numel(drawn));
end
K = struct('curve', {}, 'name', {}, 'lbl', {}, 'unit', {}, 'colour', {}, 'x', {}, 'y', {});
for c = 1:numel(C)
    switch cfg.x
        case 'tRunS'
            x = C(c).t;
        case 'dRun'
            x = C(c).d(:);
        otherwise
            x = channelValues(res, cfg.x, C(c).jj, C(c).run);
    end
    for k = 1:numel(chans)
        [y, lbl, unit] = channelValues(res, chans{k}, C(c).jj, C(c).run);
        q = k;
        if isscalar(chans)
            q = find(drawn == C(c).run);
        end
        K(end + 1) = struct('curve', c, 'name', C(c).name, 'lbl', lbl, 'unit', unit, ...
            'colour', cols(q, :), 'x', x, 'y', y); %#ok<AGROW>
    end
end
end
