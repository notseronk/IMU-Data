function c = pal(name)
% Plot colours
switch name
    % data / highlights
    case 'blue'
        c = [0.17 0.45 0.82];
    % background dots
    case 'grey'
        c = [0.75 0.74 0.71];
    % reference lines
    case 'dash'
        c = [0.45 0.45 0.45];
    % corner apexes on the track map
    case 'apex'
        c = [0.10 0.75 0.85];
    % start of a run on a map
    case 'start'
        c = [0.20 0.78 0.35];
    % probe lines on a plot tab
    case 'probe'
        c = [0.95 0.55 0.10];
    % lap line on a map
    case 'lapLine'
        c = [0.85 0.10 0.10];
    case 'heat'                           % map colours, low to high: purple - orange - yellow,
        c = interp1([0 0.35 0.7 1], [0.50 0.30 0.85; 0.85 0.30 0.55; 0.98 0.58 0.20; 1 0.95 0.35], linspace(0, 1, 256));   % clear on dark
    % colour map
    case 'blues'
        c = [linspace(0.87, 0.08, 256)', linspace(0.92, 0.19, 256)', linspace(0.97, 0.42, 256)'];
end
end
