function s = hmsStr(sec, nDec)
% Seconds since midnight -> "HH:MM:SS" (nDec = 0) or "HH:MM:SS.FFF"
% (nDec = 3), exactly as datestr gives them (rounded to the millisecond,
% then cut to whole seconds for HH:MM:SS) but built as one character block,
% far faster than datestr or compose for the thousands of data tips a plot has.
sec = mod(sec(:), 86400);
if nDec == 0
    u = floor(mod(round(sec * 1000), 86400 * 1000) / 1000);   % rounded to ms, then whole seconds
else
    u = mod(round(sec * 1000), 86400 * 1000);          % whole milliseconds
end
if nDec == 0
    hh = floor(u / 3600);
    mm = floor(mod(u, 3600) / 60);
    ss = mod(u, 60);
else
    ms = mod(u, 1000);
    u = (u - ms) / 1000;
    hh = floor(u / 3600);
    mm = floor(mod(u, 3600) / 60);
    ss = mod(u, 60);
end
d2 = @(v) [floor(v / 10), mod(v, 10)];                 % two digits
D = [d2(hh), d2(mm), d2(ss)];
C = repmat(':', numel(sec), 8);
C(:, [1 2 4 5 7 8]) = char('0' + D);
if nDec > 0
    C(:, 9) = '.';
    C(:, 10:12) = char('0' + [floor(ms / 100), mod(floor(ms / 10), 10), mod(ms, 10)]);
end
s = string(C);
if isempty(sec)
    s = strings(0, 1);
end
end
