% IMUAnalyser ===================== 7. HELPERS =======================================

% ---- local cache of prepared data -------------------------------------------
% Opening a log spends most of its time reading channels and running
% imuPrepare; the result only depends on the log file, the channel mapping
% and the settings. It is kept in a cache folder on this computer (not next
% to the log: the logs live in OneDrive, which would upload ~50 MB per log).
% Each entry is <hash>.mat, the hash taken from the key plus the log's size
% and modified date plus PREP_CACHE_VERSION, so a changed log, mapping,
% setting or analysis code never reuses an old entry. The folder is kept
% under 2 GB (oldest used deleted first). Settings > Clear cache empties it.

function d = prepCacheDir()
base = getenv('LOCALAPPDATA');
if isempty(base)
    base = tempdir;
end
d = fullfile(base, 'IMUAnalyser', 'cache');
end
