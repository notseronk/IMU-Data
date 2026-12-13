function plotGvsR(ax, res, P)
% Lateral g against corner radius, with the 95th-percentile envelope and
% dashed lines of constant speed
resetAx(ax);
n = numel(res.Rs);
if n == 0, title(ax, 'No cornering samples'); return; end
pick = round(linspace(1, n, min(n, 3000)));           % at most 3000 dots
h = plot(ax, res.Rs(pick), res.gS(pick), 'o', 'MarkerSize', 3, 'MarkerFaceColor', pal('grey'), 'MarkerEdgeColor', 'none');
si = res.sampIdx(pick);
addTips(h, 'Radius (m)', res.Rs(pick), 'Lat g (g)', res.gS(pick), 'Speed (km/h)', res.v(si) * 3.6, ...
    'Run', runOf(res, si), 'Lap', res.lapOf(si), 'Time', tStr(res, res.t(si)));
Rl = logspace(log10(2), log10(P.rMax), 200);
for kmh = 15:5:35
    gl = (kmh / 3.6) ^ 2 ./ (Rl * 9.81);              % g = v^2 / (R g)
    guide(plot(ax, Rl, gl, '--', 'Color', pal('dash')));
    k = find(gl < 1.55, 1);
    if ~isempty(k), text(ax, Rl(k), gl(k), sprintf(' %d km/h', kmh), 'FontSize', 9, 'Color', pal('dash'), 'VerticalAlignment', 'bottom'); end
end
if ~isempty(res.envG)
    he = plot(ax, res.envR, res.envG, '-o', 'Color', pal('blue'), 'LineWidth', 2, 'MarkerFaceColor', pal('blue'));
    addTips(he, 'Band centre radius (m)', res.envR, '95th pct lat g (g)', res.envG);
    [gm, im] = max(res.envG);
    text(ax, res.envR(im), gm + 0.06, sprintf('%.2f g at %.1f m', gm, res.envR(im)), 'FontWeight', 'bold');
end
set(ax, 'XScale', 'log', 'XTick', [2 3 5 10 20 30 60], 'XTickLabel', {'2', '3', '5', '10', '20', '30', '60'});
xlim(ax, [2 P.rMax]);  ylim(ax, [0 1.6]);  grid(ax, 'on');
xlabel(ax, 'Corner radius (m, log scale)');  ylabel(ax, 'Lateral g');
title(ax, {sprintf('Lateral g against corner radius: grip ceiling about %.2f g from 4 m to 10 m', res.gCeiling), ...
    'Grey: 0.1 s cornering samples. Blue: 95th percentile per radius band. Dashed: constant speed.'}, 'FontWeight', 'normal');
end
