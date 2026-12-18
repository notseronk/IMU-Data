function [n, bytes] = prepCacheClear(countOnly)
% Number and total size of cached files; deletes them unless countOnly
L = dir(fullfile(prepCacheDir(), '*.mat'));
n = numel(L);
bytes = sum([L.bytes]);
if countOnly, return; end
for k = 1:n
    try
        delete(fullfile(L(k).folder, L(k).name));
    catch
    end
end
end
