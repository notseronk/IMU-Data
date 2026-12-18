function data = prepCacheLoad(key)
% Cached data for this key, or [] if there is none (or it can't be read)
data = [];
[h, ok] = prepCacheHash(key);
if ~ok, return; end
f = fullfile(prepCacheDir(), [h '.mat']);
if ~isfile(f), return; end
try
    L = load(f, 'data');
    data = L.data;
    touchFile(f);                                    % mark as recently used
catch
    data = [];
    % unreadable: drop it
    try
        delete(f);
    catch
    end
end
end
