function [f, p, k] = uiputfile(varargin)
% Stand-in for the Save as dialog while smokeTest runs (only on the path
% then): answers with the file and file type smokeTest put in SMOKE_ANSWERS.
global SMOKE_ANSWERS %#ok<GVMIS> a stand-in must take the same inputs as the real dialog
[p, n, e] = fileparts(SMOKE_ANSWERS.put);  f = [n e];  p = [p filesep];  k = SMOKE_ANSWERS.putKind;
end
