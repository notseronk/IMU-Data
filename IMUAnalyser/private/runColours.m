function cols = runColours(n)
% One colour per run when runs are compared (g-g and roll plots)
cols = lines(7);
if n > 7
    cols = 0.15 + 0.8 * turbo(n);
end
cols = cols(mod(0:n - 1, size(cols, 1)) + 1, :);
end
