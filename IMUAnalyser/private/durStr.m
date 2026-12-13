function s = durStr(sec)
% A duration for reading: "45 s", "12 min 05 s", "1 h 02 min"
if sec < 60
    s = sprintf('%.0f s', sec);
elseif sec < 3600
    s = sprintf('%d min %02d s', floor(sec / 60), round(mod(sec, 60)));
else
    s = sprintf('%d h %02d min', floor(sec / 3600), round(mod(sec, 3600) / 60));
end
end
