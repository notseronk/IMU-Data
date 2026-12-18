function plotApex(ax, res, P)
% Apex speed against apex radius for every corner on a full lap; hairpins
% in blue, with the speed the grip ceiling would allow at the median hairpin
[~, CRN] = columnIndex();
resetAx(ax);
Rl = logspace(log10(2.5), log10(15), 100);
for gl = [0.6 0.8 1.0 1.2]
    sp = sqrt(gl * 9.81 * Rl) * 3.6;                  % v = sqrt(g R)
    guide(plot(ax, Rl, sp, '--', 'Color', pal('dash')));
    text(ax, Rl(end), sp(end), sprintf(' %.1f g', gl), 'FontSize', 9, 'Color', pal('dash'));
end
Ca = res.corners(res.corners(:, CRN.lap) > 0, :);
if isempty(Ca)
    title(ax, 'No corners on complete laps');
    return;
end
isHairpin = Ca(:, CRN.radius) >= P.hairpinMin & Ca(:, CRN.radius) <= P.hairpinMax;
for grp = [false true]                                % grey = others, blue = hairpins
    Cg = Ca(isHairpin == grp, :);
    if isempty(Cg), continue; end
    col = pal('grey');
    if grp
        col = pal('blue');
    end
    h = plot(ax, Cg(:, CRN.radius), Cg(:, CRN.apexKmh), 'o', 'MarkerSize', 6, 'MarkerFaceColor', col, 'MarkerEdgeColor', 'none');
    cn = "T" + string(Cg(:, CRN.turn));
    cn(Cg(:, CRN.turn) == 0) = "-";
    addTips(h, 'Run', string(res.runName(Cg(:, CRN.run))), 'Lap', Cg(:, CRN.lap), 'Corner', cn, 'Time', tStr(res, res.t(Cg(:, CRN.apexIdx))), ...
        'Radius (m)', Cg(:, CRN.radius), 'Apex speed (km/h)', Cg(:, CRN.apexKmh), 'Apex g (g)', Cg(:, CRN.apexG), 'Peak g (g)', Cg(:, CRN.peakG));
end
if any(isHairpin) && ~isnan(res.gCeiling)
    rH = median(Ca(isHairpin, CRN.radius));
    vH = median(Ca(isHairpin, CRN.apexKmh));
    gH = (vH / 3.6) ^ 2 / (rH * 9.81);
    vPot = sqrt(res.gCeiling * 9.81 * rH) * 3.6;      % speed possible at the grip ceiling
    plot(ax, [rH rH], [vH vPot], 'k-', 'LineWidth', 1);
    plot(ax, rH, vPot, 'k^', 'MarkerFaceColor', 'k');
    text(ax, rH, vPot + 2, {sprintf('Median hairpin: %.1f m at %.1f km/h (%.2f g)', rH, vH, gH), ...
        sprintf('At %.2f g the same radius allows %.1f km/h', res.gCeiling, vPot)}, 'FontSize', 10, 'VerticalAlignment', 'bottom');
end
set(ax, 'XScale', 'log', 'XTick', [2.5 3 4 5 7 10 15], 'XTickLabel', {'2.5', '3', '4', '5', '7', '10', '15'});
xlim(ax, [2.5 15]);
ylim(ax, [0 max(45, max(Ca(:, CRN.apexKmh)) + 5)]);
grid(ax, 'on');
xlabel(ax, 'Corner radius at apex (m, log scale)');
ylabel(ax, 'Apex speed (km/h)');
title(ax, {'Apex speed against corner radius', sprintf(['Each dot is one corner on one lap at its tightest point. ', ...
    'Blue: %g-%g m hairpins. Dashed: constant lateral g.'], P.hairpinMin, P.hairpinMax)}, 'FontWeight', 'normal');
end
