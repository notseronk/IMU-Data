function T = probeTable(res, C, cfg, ref)
% What a plot tab's probes read: one row per probe and curve.
% C: the curves (plotCurves). cfg: the tab (plotTabCfg). ref: which curve the
% gaps are to. Each probe is read where the curve first reaches it,
% interpolated between the samples either side; NaN if it never does (or was
% past it already at the start) or if data is missing there.
% Columns: the probe, Run, Time and Distance (the x axis is left out), the
% gap to the reference, and the tab's channels.
kind = probeAxis(cfg.x);
at = cfg.probes.(kind);
nP = numel(at);
nC = numel(C);
M = NaN(nP * nC, 3 + numel(cfg.y));         % time, distance, gap, channels
for c = 1:nC
    X = xValues(res, C(c), cfg.x);
    for p = 1:nP
        w = whereReached(X, at(p));
        if isnan(w), continue; end
        i = min(floor(w), numel(X) - 1);
        two = [i; i + 1];
        if w > i && diff(C(c).t(two)) > maxGap(), continue; end      % logger off in between
        row = (p - 1) * nC + c;
        M(row, 1) = between(C(c).t(two), w - i);
        M(row, 2) = between(C(c).d(two), w - i);
        for k = 1:numel(cfg.y)
            y = channelValues(res, cfg.y{k}, C(c).jj(two), C(c).run);
            if strcmp(cfg.y{k}, 'lapNo')
                M(row, 3 + k) = y(1);                    % no lap 2.5
            else
                M(row, 3 + k) = between(y, w - i);
            end
        end
    end
end
main = 1 + strcmp(kind, 't');               % gap in time, or in distance if probed by time
for p = 1:nP
    rows = (p - 1) * nC + (1:nC);
    if nC > 0
        M(rows, 3) = M(rows, main) - M(rows(ref), main);
    end
end
heads = {'Time (s)', 'Distance (m)', 'Gap (s)'};
if main == 2
    heads{3} = 'Gap (m)';
end
order = [main, 3, setdiff(1:2, main)];
if ~strcmp(kind, 'v')
    order = order(1:2);                                  % the other one is the x axis
end
for k = 1:numel(cfg.y)
    lbl = cfg.y{k};
    if nC > 0
        [~, lbl] = channelValues(res, cfg.y{k}, C(1).jj(1), C(1).run);
    end
    heads{3 + k} = lbl;
end
order = [order, 3 + (1:numel(cfg.y))];
names = struct('t', 'Probe (s)', 'd', 'Probe (m)', 'v', 'Probe (km/h)');
T = table(reshape(repmat(at(:)', nC, 1), [], 1), reshape(repmat({C.name}', 1, nP), [], 1), ...
    'VariableNames', {names.(kind), 'Run'});
T = [T, array2table(M(:, order), 'VariableNames', matlab.lang.makeUniqueStrings(heads(order)))];
end

function X = xValues(res, c, x)
% The curve's x axis values, never going down (a speed counts once reached)
switch x
    case 'tRunS'
        X = c.t;
    case 'dRun'
        X = c.d;
    otherwise
        raw = channelValues(res, x, c.jj, c.run);
        X = cummax(raw);
        X(isnan(raw)) = NaN;
end
end

function w = whereReached(X, x)
% Position in X (2.5 = halfway from sample 2 to 3) where x is first reached
w = NaN;
i = find(X >= x, 1);
if isempty(i) || numel(X) < 2, return; end
if i == 1
    if X(1) == x
        w = 1;
    end
    return;
end
w = i - 1 + (x - X(i - 1)) / (X(i) - X(i - 1));
end

function y = between(y2, f)
% A fraction f of the way from y2(1) to y2(2)
y = y2(1);
if f > 0
    y = y2(1) + f * (y2(2) - y2(1));
end
end
