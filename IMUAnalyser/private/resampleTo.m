function y = resampleTo(tNew, tOld, data)
% Linear interpolation of data (rows at times tOld) onto times tNew.
% Duplicate timestamps are dropped; outside the data range gives 0.
[tu, iu] = unique(tOld(:));
y = interp1(tu, data(iu, :), tNew, 'linear', 0);
end
