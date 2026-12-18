function M = initialMapData(roles)
% Channel mapping table before a file is loaded: one row per role (ROLES in
% the app), first naming scheme, no group yet.
% Columns: role, CAN ID, group number, signal names, status.
M = cell(size(roles, 1), 5);
for k = 1:size(roles, 1)
    schemes = strtrim(strsplit(roles{k, 3}, '|'));
    M(k, :) = {roles{k, 1}, sprintf('0x%X', roles{k, 2}), NaN, schemes{1}, '-'};
end
end
