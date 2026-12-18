function prepCacheSave(key, data)
% Store data under this key, then keep the folder under 2 GB. Failures
% (disk full, no permission) are ignored: the cache is only a speed-up.
[h, ok] = prepCacheHash(key);
if ~ok, return; end
try
    d = prepCacheDir();
    if ~isfolder(d)
        mkdir(d);
    end
    save(fullfile(d, [h '.mat']), 'data', '-v7.3', '-nocompression');   % 0.4 s vs 7 s compressed; ~20 % bigger
    prepCacheTrim(2e9);
catch
end
end
