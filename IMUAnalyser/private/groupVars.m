function vars = groupVars(ds, grp)
% Signal names in channel group grp of the mdfDatastore ds (reads only a
% few rows)
ds.SelectedChannelGroupNumber = grp;
reset(ds);
try
    T = preview(ds);
catch
    old = ds.ReadSize;
    ds.ReadSize = 10;
    T = read(ds);
    ds.ReadSize = old;
end
reset(ds);
vars = T.Properties.VariableNames;
end
