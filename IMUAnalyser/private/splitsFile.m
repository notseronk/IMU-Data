function f = splitsFile(logFile)
% Where the runs and lap line for a log are saved: <log name>.splits.json
[p, base] = fileparts(logFile);
f = fullfile(p, [base '.splits.json']);
end
