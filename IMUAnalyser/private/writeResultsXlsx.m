function writeResultsXlsx(xl, V, keep, cValid, hand)
% Export's spreadsheet: runs, corners, every corner pass, the passes left
% by the Corners tab filters (if they hide any), laps and the log.
% V: the analysis of the selected runs. keep: true for the corner passes
% the filters show. cValid: true for passes on a valid lap. hand: hand lap
% times for V's laps (see handFor in the app).
[~, CRN] = columnIndex();
writetable(runsTable(V), xl, 'Sheet', 'Runs');
writetable(cornersTable(V, V.corners(V.corners(:, CRN.turn) > 0, :)), xl, 'Sheet', 'Corners');
writetable(passesTable(V, true(size(V.corners, 1), 1), cValid), xl, 'Sheet', 'All corner passes');
if ~all(keep)
    writetable(passesTable(V, keep, cValid), xl, 'Sheet', 'Filtered corner passes');
end
writetable(lapsTable(V, hand), xl, 'Sheet', 'Laps');
writecell(V.log(:), xl, 'Sheet', 'Log');
end
