function T = cornersTable(res, C)
% Medians per named corner over the corner passes in C (rows of res.corners)
[~, CRN] = columnIndex();
keys = unique(C(:, [CRN.run CRN.turn]), 'rows');
n = size(keys, 1);
Run = strings(n, 1);  Corner = strings(n, 1);  Laps = zeros(n, 1);
Radius_m = zeros(n, 1);  Apex_kmh = zeros(n, 1);  Apex_g = zeros(n, 1);  PeakMed_g = zeros(n, 1);  PeakBest_g = zeros(n, 1);
for k = 1:n
    Cn = C(C(:, CRN.run) == keys(k, 1) & C(:, CRN.turn) == keys(k, 2), :);
    Run(k) = res.runName{keys(k, 1)};  Corner(k) = sprintf('T%d', keys(k, 2));
    Laps(k) = size(Cn, 1);
    Radius_m(k)   = round(median(Cn(:, CRN.radius)), 2);
    Apex_kmh(k)   = round(median(Cn(:, CRN.apexKmh)), 1);
    Apex_g(k)     = round(median(Cn(:, CRN.apexG)), 2);
    PeakMed_g(k)  = round(median(Cn(:, CRN.peakG)), 2);
    PeakBest_g(k) = round(max(Cn(:, CRN.peakG)), 2);
end
T = table(Run, Corner, Laps, Radius_m, Apex_kmh, Apex_g, PeakMed_g, PeakBest_g);
end
