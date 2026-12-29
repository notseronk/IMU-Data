function s = maxGap()
% Longest time between two readings (s) that may be joined by a straight
% line. Anything longer is missing data: it is left empty (NaN) everywhere,
% never filled in, and nothing is added up across it.
s = 0.5;
end
