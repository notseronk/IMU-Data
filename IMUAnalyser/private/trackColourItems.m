function [items, keys, groups] = trackColourItems(res)
% What the track map can be coloured by (only those this log has data for).
% groups: the heading each is listed under on the plot tabs ('' = none).
% Channels of a group must be next to each other.
L = {
    'inv',     'Inverter speed',                 'Speed'
    'gnss',    'GNSS speed',                     'Speed'
    'gnssRaw', 'GNSS speed (as logged)',         'Speed'
    'slip',    'Wheel slip (inverter - GNSS)',   'Speed'
    'latAbs',  'Lateral g (absolute)',           'Acceleration'
    'lat',     'Lateral g (left + / right -)',   'Acceleration'
    'lon',     'Long g (accel + / brake -)',     'Acceleration'
    'comb',    'Combined g',                     'Acceleration'
    'vert',    'Vertical g (1 = parked)',        'Acceleration'
    'radius',  'Corner radius',                  'Cornering & attitude'
    'yaw',     'Yaw rate',                       'Cornering & attitude'
    'roll',    'Roll angle',                     'Cornering & attitude'
    'pitch',   'Pitch angle',                    'Cornering & attitude'
    'thr',     'Throttle',                       'Driver inputs'
    'brk',     'Brake',                          'Driver inputs'
    'str',     'Steering (right + / left -)',    'Driver inputs'
    'sats',    'Satellites',                     'GNSS quality'
    'hacc',    'GNSS accuracy (m)',              'GNSS quality'
    'pdop',    'PDOP (lower = better)',          'GNSS quality'
    'lapNo',   'Lap number',                     ''
    'tRun',    'Time into run',                  ''
    };
hasInv = any(isfinite(res.vInv));
ok = true(size(L, 1), 1);
ok(ismember(L(:, 1), {'inv', 'slip'})) = hasInv;
ok(ismember(L(:, 1), {'roll', 'pitch'})) = any(isfinite(res.roll));
for q = {'thr', 'throttle';  'brk', 'brake';  'str', 'steering';  'vert', 'vertG'; ...
        'gnssRaw', 'gnssRaw';  'sats', 'gnssSats';  'hacc', 'gnssAcc';  'pdop', 'gnssPdop'}'
    ok(strcmp(L(:, 1), q{1})) = isfield(res, q{2}) && any(isfinite(res.(q{2})));
end
items = L(ok, 2)';
keys = L(ok, 1)';
groups = L(ok, 3)';
end
