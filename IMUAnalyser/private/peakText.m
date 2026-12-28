function s = peakText(y, unit)
% A max / min value as text: g and PDOP to 2 decimals, satellites and lap
% numbers whole, the rest to 1; a dash if there is none
fmt = '%.1f';
if ismember(unit, {'g', 'pdop'})
    fmt = '%.2f';
elseif ismember(unit, {'sats', 'lap'})
    fmt = '%d';
end
s = char(8211);
if ~isnan(y)
    s = sprintf(fmt, y);
end
end
