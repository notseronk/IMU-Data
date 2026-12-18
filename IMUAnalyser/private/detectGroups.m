function [M, groupList] = detectGroups(ds, roles)
% For each role (ROLES in the app), find the channel group whose name
% contains its CAN ID (e.g. "CAN2 message ID=0xD4") and whose signals
% match one of the role's naming schemes.
% M: the channel mapping table (see initialMapData), status 'found',
% 'check names' (ID found, signal names differ) or 'missing'.
% groupList: text list of every channel group in the file (Log tab).
CG = ds.ChannelGroups;
groupNums = CG{:, 1};
names = fillmissing(string(CG{:, 3}), 'constant', "(no name)");
groupText = fillmissing(string(CG{:, 2}), 'constant', "") + " " + names;
groupList = cellstr(compose("%3d  %s", groupNums, names));
M = initialMapData(roles);
for k = 1:size(roles, 1)
    idPattern = sprintf('0x0*%X(?![0-9A-Fa-f])', roles{k, 2});   % the ID, not a longer hex number
    candidates = find(~cellfun(@isempty, regexpi(cellstr(groupText), idPattern, 'once')));
    schemes = strtrim(strsplit(roles{k, 3}, '|'));
    M{k, 5} = 'missing';
    for c = candidates(:)'
        vars = groupVars(ds, groupNums(c));
        for sc = 1:numel(schemes)
            want = strtrim(strsplit(schemes{sc}, ','));
            [hit, loc] = ismember(normName(want), normName(vars));
            if all(hit)
                % use the names exactly as they appear in this file
                M{k, 3} = groupNums(c);
                M{k, 4} = strjoin(vars(loc), ', ');
                M{k, 5} = 'found';
                break;
            end
        end
        if strcmp(M{k, 5}, 'found'), break; end
    end
    if strcmp(M{k, 5}, 'missing') && ~isempty(candidates)
        % ID found but signal names differ (different DBC): pre-fill
        % the group so the user only has to fix the names
        M{k, 3} = groupNums(candidates(1));
        M{k, 5} = 'check names';
    end
end
end
