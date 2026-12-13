function sets = compareItems(res, runs, sets)
% Items to compare on the g-g and roll plots: the given sets (struct array
% name, runs), or one per run if none were given.
if isempty(sets)
    sets = struct('name', reshape(res.runName(runs), 1, []), 'runs', num2cell(runs(:)'));
end
end
