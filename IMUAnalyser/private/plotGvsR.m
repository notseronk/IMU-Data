function plotGvsR(ax, res, P)
% Lateral g against corner radius, with the 95th-percentile envelope and
% dashed lines of constant speed. Drawn again in the same axes, only the
% data is changed: several times quicker than starting over.
n = numel(res.Rs);
old = getappdata(ax, 'gvsr');
if n > 0 && ~isempty(old) && old.rMax == P.rMax && old.hasEnv == ~isempty(res.envG) && all(isvalid(old.h))
    delete(findall(ax, 'Type', 'datatip'));
    fillIn(ax, old.h, res, P);
    return;
end
resetAx(ax);
if n == 0
    title(ax, 'No cornering samples');
    return;
end
h = gobjects(1, 1 + 2 * ~isempty(res.envG));           % dots, envelope line, its label
h(1) = plot(ax, NaN, NaN, 'o', 'MarkerSize', 3, 'MarkerFaceColor', pal('grey'), 'MarkerEdgeColor', 'none');
Rl = logspace(log10(2), log10(P.rMax), 200);
for kmh = 15:5:35
    gl = (kmh / 3.6) ^ 2 ./ (Rl * 9.81);              % g = v^2 / (R g)
    guide(plot(ax, Rl, gl, '--', 'Color', pal('dash')));
    k = find(gl < 1.55, 1);
    if ~isempty(k)
        text(ax, Rl(k), gl(k), sprintf(' %d km/h', kmh), 'FontSize', 9, 'Color', pal('dash'), 'VerticalAlignment', 'bottom');
    end
end
if ~isempty(res.envG)
    h(2) = plot(ax, NaN, NaN, '-o', 'Color', pal('blue'), 'LineWidth', 2, 'MarkerFaceColor', pal('blue'));
    h(3) = text(ax, NaN, NaN, '', 'FontWeight', 'bold');
end
set(ax, 'XScale', 'log', 'XTick', [2 3 5 10 20 30 60], 'XTickLabel', {'2', '3', '5', '10', '20', '30', '60'});
grid(ax, 'on');
xlabel(ax, 'Corner radius (m, log scale)');
ylabel(ax, 'Lateral g');
fillIn(ax, h, res, P);
setappdata(ax, 'gvsr', struct('rMax', P.rMax, 'hasEnv', ~isempty(res.envG), 'h', h));
end

function fillIn(ax, h, res, P)
% Put this selection's data in: h = dots, envelope line, envelope label
n = numel(res.Rs);
pick = round(linspace(1, n, min(n, 3000)));           % at most 3000 dots
si = res.sampIdx(pick);
set(h(1), 'XData', res.Rs(pick), 'YData', res.gS(pick));
addTips(h(1), 'Radius (m)', res.Rs(pick), 'Lat g (g)', res.gS(pick), 'Speed (km/h)', res.v(si) * 3.6, ...
    'Run', runOf(res, si), 'Lap', res.lapOf(si), 'Time', tStr(res, res.t(si)));
if ~isempty(res.envG)
    set(h(2), 'XData', res.envR, 'YData', res.envG);
    addTips(h(2), 'Band centre radius (m)', res.envR, '95th pct lat g (g)', res.envG);
    [gm, im] = max(res.envG);
    set(h(3), 'Position', [res.envR(im), gm + 0.06, 0], 'String', sprintf('%.2f g at %.1f m', gm, res.envR(im)));
end
xlim(ax, [2 P.rMax]);
ylim(ax, [0 1.6]);
title(ax, {sprintf('Lateral g against corner radius: grip ceiling about %.2f g from 4 m to 10 m', res.gCeiling), ...
    'Grey: 0.1 s cornering samples. Blue: 95th percentile per radius band. Dashed: constant speed.'}, 'FontWeight', 'normal');
end
