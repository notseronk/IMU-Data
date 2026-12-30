function f = fullPath(f)
% The full path of a file or folder that exists; anything else is returned as given
[ok, a] = fileattrib(f);
if ok && isscalar(a)
    f = a.Name;
end
end
