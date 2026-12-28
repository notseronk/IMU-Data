function [at, ok] = parseProbes(txt)
% Probe positions typed as text ("25, 50, 75") -> sorted row, repeats
% dropped. ok = false if part of it isn't a number of 0 or more.
parts = regexp(strtrim(char(txt)), '[\s,;]+', 'split');
parts = parts(~cellfun(@isempty, parts));
at = str2double(parts);
ok = all(isfinite(at) & at >= 0 & imag(at) == 0);
at = reshape(unique(at), 1, []);
end
