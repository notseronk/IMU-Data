function s = runOf(res, idx)
% Run name for samples idx ("parked" outside runs)
s = repmat("parked", numel(idx), 1);
r = res.runSel(idx(:));
s(r > 0) = string(res.runName(r(r > 0)));
end
