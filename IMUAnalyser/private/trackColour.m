function [c, lbl, lim, cmap] = trackColour(res, key, jj, r)
% Values to colour track-map samples jj by, with colour bar label, limits
% and colour map. Diverging quantities use a blue-white-red map centred on 0.
div = [linspace(0.17, 1, 128)', linspace(0.45, 1, 128)', linspace(0.82, 1, 128)'; ...
    linspace(1, 0.84, 128)', linspace(1, 0.2, 128)', linspace(1, 0.15, 128)'];
cmap = pal('blues');  sym = false;  lim = [];
switch key
    case 'lat',    c = res.latG(jj);                         lbl = 'Lateral g (+ = left turn)';       sym = true;
    case 'lon',    c = res.lonG(jj);                         lbl = 'Long g (+ = accelerating)';       sym = true;
    case 'comb',   c = hypot(res.latG(jj), res.lonG(jj));    lbl = 'Combined g';                      lim = [0 1.5];
    case 'speed',  c = res.v(jj) * 3.6;                      lbl = 'Speed used in the analysis (km/h)';
    case 'gnss',   c = res.vG(jj) * 3.6;                     lbl = 'GNSS speed (km/h)';
    case 'inv',    c = res.vInv(jj) * 3.6;                   lbl = 'Inverter (rear wheel) speed (km/h)';
    case 'slip',   c = (res.vInv(jj) - res.vG(jj)) * 3.6;    lbl = 'Wheel speed - GNSS speed (km/h, + = wheelspin)'; sym = true;
    case 'radius', c = res.R(jj);                            lbl = 'Corner radius (m; gaps = straight)'; lim = [0 30];
        cmap = flipud(cmap);                                 % tight corners dark
    case 'yaw',    c = res.yaw(jj);                          lbl = 'Yaw rate (deg/s, + = left)';      sym = true;
    case 'roll',   c = res.roll(jj);                         lbl = 'Roll (deg, + = rolled right)';    sym = true;
    case 'pitch',  c = res.pitch(jj);                        lbl = 'Pitch (deg)';                     sym = true;
    case 'lapNo',  c = res.lapOf(jj);  c(c == 0) = NaN;      lbl = 'Lap number (gaps = not on a lap)';
        cmap = parula(256);
    case 'tRun',   c = (res.t(jj) - res.t(res.runStart(r))) / 60;  lbl = 'Time into run (min)';
        cmap = parula(256);
    otherwise,     c = abs(res.latG(jj));                    lbl = 'Lateral g (absolute)';            lim = [0 1.3];
end
c = c(:);
f = c(isfinite(c));
if sym
    cmap = div;
    m = max([pctile(abs(f), 98), eps]);  lim = [-m m];
elseif isempty(lim)
    if isempty(f), lim = [0 1];
    else, lim = [pctile(f, 2), pctile(f, 98)];  if diff(lim) <= 0, lim = lim + [-0.5 0.5]; end
    end
end
end
