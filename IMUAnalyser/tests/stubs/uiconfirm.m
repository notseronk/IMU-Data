function a = uiconfirm(varargin)
% Stand-in for the app's question boxes while smokeTest runs (only on the
% path then): always answers with the first option, and says so.
k = find(strcmp(varargin, 'Options'), 1);
if isempty(k), a = 'OK'; else, a = varargin{k + 1}{1}; end
fprintf('  (question "%s" answered "%s")\n', varargin{3}, a);
end
