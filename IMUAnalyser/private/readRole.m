function d = readRole(file, ds, cache, grp, names)
% Read signals "names" from channel group "grp" of the MF4 "file".
% Returns d.t (time, s, column) and d.d (one column per signal).
% ds: the file's mdfDatastore (used only if mdfRead fails). cache: a
% containers.Map of groups already read; this adds to it, so reading the
% same signals again (re-analysing) is instant.
key = sprintf('%d|%s', grp, strjoin(names, ','));
if isKey(cache, key)
    d = cache(key);
    return;
end
% mdfRead of just these channels is several times faster than the
% datastore's readall of the whole group; same values and times
try
    C = mdfRead(file, GroupNumber=grp, Channel=names);
    T = C{1};
catch
    ds.SelectedChannelGroupNumber = grp;
    reset(ds);
    T = readall(ds);
end
vars = T.Properties.VariableNames;
miss = names(~ismember(names, vars));
if ~isempty(miss)
    error('Group %d has no signal(s) %s. It has: %s', grp, strjoin(miss, ', '), strjoin(vars, ', '));
end
if istimetable(T)
    tt = T.Properties.RowTimes;
else
    tt = T.time;
end
if isduration(tt)
    d.t = seconds(tt);
else
    d.t = double(tt);
end
d.t = d.t(:);
d.d = zeros(numel(d.t), numel(names));
for q = 1:numel(names)
    d.d(:, q) = double(T.(names{q}));
end
cache(key) = d;                                    %#ok<NASGU> a handle: this adds to the caller's cache
end
