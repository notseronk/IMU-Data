function [c, lbl, lim, cmap] = trackColour(res, key, jj, r)
% Values to colour track-map samples jj by, with colour bar label, limits
% and colour map. Diverging quantities use a blue-white-red map centred on 0.
[c, lbl] = channelValues(res, key, jj, r);
cmap = pal('heat');
lim = [];
switch key
    case 'latAbs'
        lim = [0 1.3];
    case 'comb'
        lim = [0 1.5];
    % tight corners bright
    case 'radius'
        lim = [0 30];
        cmap = flipud(cmap);
    case {'lapNo', 'tRun'}
        cmap = parula(256);
end
f = c(isfinite(c));
if ismember(key, {'lat', 'lon', 'slip', 'yaw', 'roll', 'pitch', 'str'})
    cmap = [linspace(0.17, 1, 128)', linspace(0.45, 1, 128)', linspace(0.82, 1, 128)'; ...
        linspace(1, 0.84, 128)', linspace(1, 0.2, 128)', linspace(1, 0.15, 128)'];
    m = max([pctile(abs(f), 98), eps]);
    lim = [-m m];
elseif ismember(key, {'thr', 'brk'})                             % from 0, so released pedals are always the same colour
    lim = [0, max([pctile(f, 98), 5])];
elseif isempty(lim)
    if isempty(f)
        lim = [0 1];
    else
        lim = [pctile(f, 2), pctile(f, 98)];
        if diff(lim) <= 0
            lim = lim + [-0.5 0.5];
        end
    end
end
end
