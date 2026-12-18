function list = tabsFromJson(J)
% The tabs saved as JSON text, or in an already decoded struct: a cell array
% for restoreTabs in the app, or [] if none were saved. "plotTabs" is the
% older name, from when only plot tabs were saved.
list = [];
if ischar(J) || isstring(J)
    J = jsondecode(char(J));
end
for name = ["tabs", "openTabs", "plotTabs"]
    if ~isfield(J, name), continue; end
    list = J.(name);
    if isstruct(list)
        list = num2cell(list);
    elseif isempty(list)
        list = {};
    end
    return;
end
end
