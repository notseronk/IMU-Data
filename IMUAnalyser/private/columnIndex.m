function [LAP, CRN] = columnIndex()
% Names for the columns of the lap and corner matrices.
%   res.laps    (one row per lap)
%   res.corners (one row per corner pass)
LAP = struct( ...
    'run',      1, ...   % run number
    'num',      2, ...   % lap number within the run (1 = first full lap)
    'startIdx', 3, ...   % sample index where the lap starts
    'endIdx',   4, ...   % sample index where it ends (= next lap's start)
    'time',     5, ...   % lap time (s)
    'src',      6);      % how it was cut: 1 = gyro heading, 2 = lap line, 3 / 4 = skidpad circle, left / right
CRN = struct( ...
    'run',      1, ...   % run number
    'lap',      2, ...   % lap number (0 = not on a full lap)
    'apexIdx',  3, ...   % sample index of the apex (smallest radius)
    'radius',   4, ...   % radius at the apex (m)
    'apexKmh',  5, ...   % speed at the apex (km/h)
    'apexG',    6, ...   % |lateral g| at the apex
    'peakG',    7, ...   % highest |lateral g| in the corner
    'dir',      8, ...   % 1 = left, -1 = right
    'turn',     9);      % corner name: 1 = T1, 2 = T2, ... 0 = unnamed
end
