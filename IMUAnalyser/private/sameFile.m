function tf = sameFile(a, b)
% Are a and b the same file, however the paths are written? A file that
% doesn't exist yet is the same as nothing.
tf = isfile(a) && isfile(b) && strcmpi(fullPath(a), fullPath(b));
end
