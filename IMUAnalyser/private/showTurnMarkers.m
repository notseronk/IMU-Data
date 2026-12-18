function showTurnMarkers(ax, on)
% Show or hide the turn markers (apex dots, rings and corner labels) on a
% track map drawn by plotTrack, with the title that goes with them. Nothing
% is redrawn, so the zoom is kept.
set(findobj(ax, 'Tag', 'turnMarker'), 'Visible', on);
T = getappdata(ax, 'turnTitles');                      % {with markers, without}
now = strjoin(cellstr(ax.Title.String), newline);
if isempty(T) || ~any(cellfun(@(t) strcmp(strjoin(cellstr(t), newline), now), T)), return; end      % not a map's title
ax.Title.String = T{2 - logical(on)};
end
