function t = parseClock(res, str)
% Inverse of clockStr: "HH:MM:SS(.s)" time of day (or "123 s" / "123"
% without a GNSS clock) to logger time. NaN if it can't be read or is not a
% time (e.g. 10:99:00).
str = strtrim(char(string(str)));
t = NaN;
if res.clockOK
    % HH:MM or HH:MM:SS(.s). (Split on ':' rather than one regexp: MATLAB
    % drops a token inside an optional group, which lost the seconds.)
    if isempty(regexp(str, '^\d{1,2}:\d{2}(:\d{2}(\.\d*)?)?$', 'once')), return; end
    parts = str2double(strsplit(str, ':'));
    if numel(parts) < 3
        parts(3) = 0;
    end
    if parts(1) > 23 || any(parts(2:3) >= 60), return; end
    t = parts(1) * 3600 + parts(2) * 60 + parts(3) - res.clockOff;
else
    t = str2double(regexprep(str, '\s*s$', ''));
    if ~isfinite(t) || imag(t) ~= 0
        t = NaN;
    end
end
end
