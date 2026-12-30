function items = vehicleItems()
% What the Vehicle window asks for, one row each: field of P it becomes, label,
% value until one is typed (NaN = blank), unit, name in <log>.splits.json, tooltip.
% Measurements of the car that the log can't tell. Kept with each log.
items = {
    'wheelRadius', 'Wheel radius, with tyre',     NaN, 'm',  'wheelRadius_m', 'Axle centre to the ground, tyre on, car standing on its wheels. Turns motor speed into road speed. Blank = not known'
    'gearbox',     'Gearbox ratio (motor:wheel)', 14,  ':1', 'gearbox',       'Motor turns for one turn of the wheel'
    'imuFwd',      'Ahead (- = behind)',          0,   'm',  'imuAhead_m',    'How far the IMU is ahead of the centre of gravity. All three 0 = no correction'
    'imuLeft',     'Left (- = right)',            0,   'm',  'imuLeft_m',     'How far the IMU is left of the centre of gravity. All three 0 = no correction'
    'imuUp',       'Above (- = below)',           0,   'm',  'imuAbove_m',    'How far the IMU is above the centre of gravity. All three 0 = no correction'
    };
end
