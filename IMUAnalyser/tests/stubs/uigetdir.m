function d = uigetdir(varargin)
% Stand-in for the folder dialog (Export) while smokeTest runs (only on the
% path then): answers with the folder smokeTest put in SMOKE_ANSWERS.
global SMOKE_ANSWERS %#ok<GVMIS> a stand-in must take the same inputs as the real dialog
d = SMOKE_ANSWERS.dir;
end
