function [h, ok] = prepCacheHash(key)
% Hash of the key, the log's size and modified date and the cache version.
% Bump PREP_CACHE_VERSION whenever imuPrepare (or anything it calls)
% changes its results.
PREP_CACHE_VERSION = 7;          % 2: plain-MATLAB roll/pitch filter; 3: vertical g; 4: GNSS quality; 5: missing data left empty; 6: wheel radius typed, not calculated; 7: signals for the Processing tab
h = '';
ok = false;
fi = dir(key.file);
if isempty(fi) || fi(1).isdir, return; end
key.bytes = fi(1).bytes;
key.modified = fi(1).datenum;
key.version = PREP_CACHE_VERSION;
md = java.security.MessageDigest.getInstance('MD5');
b = typecast(md.digest(unicode2native(jsonencode(key), 'UTF-8')), 'uint8');
h = lower(reshape(dec2hex(b, 2)', 1, []));
ok = true;
end
