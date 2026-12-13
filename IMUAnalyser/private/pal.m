function c = pal(name)
% Plot colours
switch name
    case 'blue',  c = [0.17 0.45 0.82];   % data / highlights
    case 'grey',  c = [0.75 0.74 0.71];   % background dots
    case 'dash',  c = [0.45 0.45 0.45];   % reference lines
    case 'blues', c = [linspace(0.87, 0.08, 256)', linspace(0.92, 0.19, 256)', linspace(0.97, 0.42, 256)'];   % colour map
end
end
