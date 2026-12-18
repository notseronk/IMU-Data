function prepCacheTrim(maxBytes)
% Delete the least recently used entries until the folder is under maxBytes
L = dir(fullfile(prepCacheDir(), '*.mat'));
if sum([L.bytes]) <= maxBytes, return; end
[~, o] = sort([L.datenum], 'descend');               % newest first
keep = cumsum([L(o).bytes]) <= maxBytes;
for k = o(~keep)
    try
        delete(fullfile(L(k).folder, L(k).name));
    catch
    end
end
end
