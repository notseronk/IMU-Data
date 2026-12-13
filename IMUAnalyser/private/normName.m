function n = normName(c)
% Normalise signal names for matching: lower case, drop a trailing
% "(unit)", drop spaces/underscores/punctuation.
n = lower(regexprep(cellstr(c), '\s*\([^()]*\)\s*$', ''));
n = regexprep(n, '[^a-z0-9]', '');
end
