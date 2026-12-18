function t = parseClock(res, str)
% Inverse of clockStr: "HH:MM:SS(.s)" time of day (or "123 s" / "123"
% without a GNSS clock) to logger time. NaN if it can't be read.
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
    t = parts(1) * 3600 + parts(2) * 60 + parts(3) - res.clockOff;
else
    t = str2double(regexprep(str, '\s*s$', ''));
end
end
