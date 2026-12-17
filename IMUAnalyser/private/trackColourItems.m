function [items, keys] = trackColourItems(res)
% What the track map can be coloured by (only those this log has data for)
L = {
    'latAbs',  'Lateral g (absolute)'
    'lat',     'Lateral g (left + / right -)'
    'lon',     'Long g (accel + / brake -)'
    'comb',    'Combined g'
    'vert',    'Vertical g (1 = parked)'
    'speed',   'Speed (analysis)'
    'gnss',    'GNSS speed'
    'inv',     'Inverter speed'
    'slip',    'Wheel slip (inverter - GNSS)'
    'radius',  'Corner radius'
    'yaw',     'Yaw rate'
    'roll',    'Roll angle'
    'pitch',   'Pitch angle'
    'thr',     'Throttle'
    'brk',     'Brake'
    'str',     'Steering (right + / left -)'
    'lapNo',   'Lap number'
    'tRun',    'Time into run'
    };
hasInv = any(isfinite(res.vInv));
ok = true(size(L, 1), 1);
ok(ismember(L(:, 1), {'inv', 'slip'})) = hasInv;
ok(ismember(L(:, 1), {'roll', 'pitch'})) = any(isfinite(res.roll));
for q = {'thr', 'throttle';  'brk', 'brake';  'str', 'steering';  'vert', 'vertG'}'
    ok(strcmp(L(:, 1), q{1})) = isfield(res, q{2}) && any(isfinite(res.(q{2})));
end
items = L(ok, 2)';  keys = L(ok, 1)';
end
