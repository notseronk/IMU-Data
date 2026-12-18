function ok = recolourTrack(ax, res, r, cKey)
% Recolour the track map that plotRunTrack drew in ax by channel cKey (see
% trackColour), leaving everything else as it is, the zoom included.
% ok = false if there is nothing to recolour (then draw it again instead).
d = getappdata(ax, 'trackDots');
ok = isstruct(d) && isgraphics(d.h) && isgraphics(d.cb) && d.h.Parent == ax;
if ~ok, return; end
[cv, cLbl, cLim, cMap] = trackColour(res, cKey, d.jj, r);
d.h.CData = cv;  colormap(ax, cMap);  clim(ax, cLim);  d.cb.Label.String = cLbl;
fmt = '%.2f';  if contains(cLbl, '(g)') || contains(cLbl, ' g'), fmt = '%.3f'; end      % as addTips
if all(mod(cv(~isnan(cv)), 1) == 0), fmt = '%d'; end
rows = d.h.DataTipTemplate.DataTipRows;
rows(1) = dataTipTextRow(cLbl, cv, fmt);              % the first data-tip row is the colour channel
d.h.DataTipTemplate.DataTipRows = rows;
end
