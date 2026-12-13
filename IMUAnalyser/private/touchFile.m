function touchFile(f)
% Set a file's modified time to now (so the cache trim keeps it)
try
    java.io.File(f).setLastModified(java.lang.System.currentTimeMillis());
catch
end
end
