function pts = peakPoints(K, xl)
% The highest and lowest sample of each line of K (peakLines) between the x
% values xl = [from to]. Plain max and min: nothing is filtered, so a spike
% counts. One element per line: max, xMax (where it is), min, xMin; NaN if
% the line has nothing there.
pts = repmat(struct('max', NaN, 'xMax', NaN, 'min', NaN, 'xMin', NaN), 1, numel(K));
for k = 1:numel(K)
    in = K(k).x >= xl(1) & K(k).x <= xl(2);
    x = K(k).x(in);
    y = K(k).y(in);
    if all(isnan(y)), continue; end
    [pts(k).max, i] = max(y);
    pts(k).xMax = x(i);
    [pts(k).min, i] = min(y);
    pts(k).xMin = x(i);
end
end
