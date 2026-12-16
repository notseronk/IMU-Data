function [t0, t1, nums] = lapsInside(res, rng)
% Start and end times (logger time, s) of the valid laps wholly inside rng,
% and the numbers of all laps inside, mis-cut ones too
[LAP, ~] = columnIndex();
a = reshape(res.t(res.laps(:, LAP.startIdx)), [], 1);  b = reshape(res.t(res.laps(:, LAP.endIdx)), [], 1);
in = a >= rng(1) - 0.02 & b <= rng(2) + 0.02;
nums = res.laps(in, LAP.num);
in = in & res.lapValid(:) > 0;
t0 = a(in);  t1 = b(in);
end
