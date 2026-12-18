function env = gripEnvelope(R, latG, runSel, fs, P)
% Take cornering samples at 10 Hz, split them into 15 radius bands
% (log-spaced from 2 m to P.rMax), and find the 95th-percentile |lateral g|
% in each band with at least 8 samples. The grip ceiling is the highest of
% those between 4 m and 10 m.
step = max(1, round(fs / 10));
samp = 1:step:numel(R);
samp = samp(~isnan(R(samp)) & runSel(samp) > 0);
env.sampIdx = samp;
env.Rs = R(samp);
env.gS = abs(latG(samp));
bandEdges = logspace(log10(2), log10(P.rMax), 16);
env.envR = [];
env.envG = [];
for b = 1:numel(bandEdges) - 1
    inBand = env.Rs >= bandEdges(b) & env.Rs < bandEdges(b + 1);
    if nnz(inBand) >= 8
        env.envR(end + 1) = sqrt(bandEdges(b) * bandEdges(b + 1));   % band centre (geometric)
        env.envG(end + 1) = pctile(env.gS(inBand), 95);
    end
end
env.gCeiling = max(env.envG(env.envR >= 4 & env.envR <= 10));
if isempty(env.gCeiling)
    env.gCeiling = max([env.envG, NaN]);
end
end
