classdef IMUAnalyserTest < matlab.unittest.TestCase
    % Regression test: opens each of the three logs in the app and checks
    % the runs, laps, corners and key numbers are still what they were.
    % From this folder:
    %
    %   runtests('IMUAnalyserTest')
    %
    % A failure means a change altered the results. If that was the aim,
    % put the new numbers in "expected" below; if not, the change broke
    % something. The runs come from testData (copies of the saved splits),
    % so editing runs in the app does not affect this test. A log that is
    % not on this computer is skipped. The prepared-data cache is not used,
    % so changes to the slow half (imuPrepare) are caught too.

    properties (TestParameter)
        % file: the log, in the data folder; splits: its runs, in testData
        % (a name with no file there = one run per logged stretch)
        logCase = struct( ...
            'bicester', struct('file', 'Bicester motion data/2026_12_08_Bicester_Motion_Track_Day_Decoded.mf4', 'splits', 'bicester', ...
                'expected', struct('runs', 14, 'laps', 58, 'validLaps', 56, 'cornerPasses', 693, ...
                    'bestLap_s', 6.19095, 'meanLap_s', 37.2344116, 'gripCeiling_g', 1.08553009, 'meanPeak_g', 0.820095243, ...
                    'meanRadius_m', 17.0050897, 'meanApex_kmh', 37.0077888, 'rollGradient', 2.73168904)), ...
            'jubileeDry', struct('file', 'Jubliee 2026 data/15.11.26 Dry Test data/Jubilee 16.11.26 DryCombined.mf4', 'splits', 'dry', ...
                'expected', struct('runs', 8, 'laps', 185, 'validLaps', 173, 'cornerPasses', 1174, ...
                    'bestLap_s', 15.0223, 'meanLap_s', 20.3043228, 'gripCeiling_g', 0.753988857, 'meanPeak_g', 0.580891311, ...
                    'meanRadius_m', 8.93614366, 'meanApex_kmh', 22.1685112, 'rollGradient', 1.29536338)), ...
            'jubileeWet', struct('file', 'Jubliee 2026 data/15.11.26 Wet Test data/Jubilee 16.11.26 WetCombined.mf4', 'splits', 'wet', ...
                'expected', struct('runs', 3, 'laps', 117, 'validLaps', 112, 'cornerPasses', 720, ...
                    'bestLap_s', 15.7023, 'meanLap_s', 18.9292866, 'gripCeiling_g', 0.754065342, 'meanPeak_g', 0.653435523, ...
                    'meanRadius_m', 7.96172117, 'meanApex_kmh', 23.0449217, 'rollGradient', 1.63966376)))
    end

    methods (Test)
        function resultsUnchanged(testCase, logCase)
            here = fileparts(mfilename('fullpath'));
            logFile = fullfile(here, '..', 'data', logCase.file);
            testCase.assumeTrue(isfile(logFile), ['Log not on this computer: ' logCase.file]);

            A = openInApp(testCase, logFile);
            testCase.assertNotEmpty(A.res, 'The app did not analyse the log');
            seg = loadSplits(fullfile(here, 'testData', [logCase.splits '.mf4']));
            actual = keyNumbers(imuSegment(A.prep, seg, A.P));

            testCase.verifyEqual(actual, logCase.expected, 'RelTol', 1e-6);
        end

        function plotTabShowsOnlyTheRunChosen(testCase)
            % One run after all runs, in the same plot tab: nothing of the
            % other runs may be left
            res = threeRuns();
            fig = figure('Visible', 'off');
            testCase.addTeardown(@() delete(fig));
            cfg = plotTabCfg(struct('x', 'tRunS', 'y', {{'gnss'}}));

            plotXY(fig, res, 0, cfg);
            allRuns = findobj(fig, 'Type', 'line');
            plotXY(fig, res, 2, cfg);
            oneRun = findobj(fig, 'Type', 'line');

            testCase.verifyNumElements(allRuns, 3);
            testCase.verifyNumElements(oneRun, 1);
            testCase.verifyEqual(max(oneRun.YData), 2 * 3.6, 'AbsTol', 1e-9);      % run 2 is at 2 m/s
        end

        function peaksAreThePlainHighestAndLowestInView(testCase)
            % Run 2 (20 s at 2 m/s) with one sample jumping to 9 m/s: found when it
            % is in view, although the plot skips it; not when zoomed past
            res = threeRuns();
            res.vG(3003) = 9;
            res.vG(3500) = 1;
            cfg = plotTabCfg(struct('x', 'tRunS', 'y', {{'gnss'}}, 'peaks', 'both'));
            K = peakLines(res, 2, 0, cfg);
            t0 = res.t(res.runStart(2));
            P = peakPoints(K, [0 20]);
            testCase.verifyEqual([P.max P.xMax P.min P.xMin], ...
                [9 * 3.6, res.t(3003) - t0, 3.6, res.t(3500) - t0], 'AbsTol', 1e-9);
            P = peakPoints(K, res.t(3003) - t0 + [0.005 1]);
            testCase.verifyEqual([P.max P.min], [7.2 7.2], 'AbsTol', 1e-9);
            P = peakPoints(K, [100 200]);                                % nothing in view
            testCase.verifyTrue(all(isnan([P.max P.xMax P.min P.xMin])));
        end

        function peaksChoiceIsKeptWhenSaved(testCase)
            for w = {'off', 'max', 'min', 'both'}
                c = plotTabCfg(jsondecode(jsonencode(plotTabCfg(struct('peaks', w{1})))));
                testCase.verifyEqual(c.peaks, w{1});
            end
            testCase.verifyEqual(plotTabCfg(struct('title', 'old')).peaks, 'off');
            testCase.verifyEqual(plotTabCfg(struct('peaks', 'junk')).peaks, 'off');
        end

        function startSpeedIsTheOneThatGoesFastest(testCase)
            % Run 1 creeps to 4 m/s, stops, then goes at 3 m/s^2 from 20 s
            res = madeUpLaunch();
            testCase.verifyEqual(res.t(runZero(res, 1, 0.36)), 20 + 0.1 / 3, 'AbsTol', 0.011);   % 0.36 km/h = 0.1 m/s
            testCase.verifyEqual(res.t(runZero(res, 1, 36)), 20 + 10 / 3, 'AbsTol', 0.011);
            testCase.verifyEqual(runZero(res, 1, 'run'), 1);
            testCase.verifyEqual(runZero(res, 1, 200), NaN);             % never that fast
            testCase.verifyEqual(runZero(res, 2, 0.36), NaN);            % run 2 is above it all the way
        end

        function probesReadConstantAcceleration(testCase)
            % From rest at 3 m/s^2: time to d is sqrt(2 d / 3), speed sqrt(2 * 3 * d)
            res = madeUpLaunch();
            cfg = plotTabCfg(struct('x', 'dRun', 'y', {{'inv'}}, 'start', 0.36, 'probes', struct('d', [25 50 5000])));
            C = plotCurves(res, 1, 0, cfg.start);
            T = probeTable(res, C, cfg, 1);
            testCase.verifyEqual(T.('Time (s)')(1:2), sqrt(2 * [25; 50] / 3), 'AbsTol', 0.05);     % 0 is at 0.1 m/s, not 0
            testCase.verifyEqual(T{1:2, end}, 3.6 * sqrt(6 * [25; 50]), 'RelTol', 1e-3);
            testCase.verifyTrue(isnan(T.('Time (s)')(3)));               % never gets that far

            cfg.x = 'inv';
            cfg.probes.v = 36;
            T = probeTable(res, C, cfg, 1);
            testCase.verifyEqual(T.('Time (s)'), 10 / 3, 'AbsTol', 0.05);
            testCase.verifyEqual(T.('Distance (m)'), 50 / 3, 'AbsTol', 0.05);
        end

        function gnssQualityHoldsTheLastValue(testCase)
            % Values at 0, 0.5 and 5 s: held, but not across the 4.5 s gap; mm become m
            t = [0; 0.4; 0.6; 3; 5; 6];
            s = @(d) struct('t', [0; 0.5; 5], 'd', d);
            [sats, hAcc, pdop] = gnssQuality(struct('sats', s([7; 6; 5]), 'hacc', s([1300; 1400; 4800])), t);
            testCase.verifyEqual(sats, [7; 7; NaN; NaN; 5; NaN]);
            testCase.verifyEqual(hAcc, [1.3; 1.3; NaN; NaN; 4.8; NaN], 'AbsTol', 1e-9);
            testCase.verifyTrue(all(isnan(pdop)));                       % not logged
        end

        function channelsOfAGroupAreTogether(testCase)
            [~, ~, items, keys, groups] = plotTabItems([]);
            testCase.verifyEqual(numel(keys), numel(unique(keys)));
            testCase.verifyEqual([numel(items), numel(groups)], numel(keys) * [1 1]);
            g = groups(~strcmp(groups, ''));
            changes = 1 + nnz(~strcmp(g(1:end - 1), g(2:end)));
            testCase.verifyEqual(changes, numel(unique(g)));
        end

        function probesAreKeptWhenSaved(testCase)
            % Through JSON, as in the splits file: one, several and no probes
            for at = {25, [25 50 75], zeros(1, 0)}
                cfg = plotTabCfg(struct('start', 20, 'probeOn', true, 'probes', struct('d', at{1})));
                testCase.verifyEqual(plotTabCfg(jsondecode(jsonencode(cfg))), cfg);
            end
            cfg = plotTabCfg(struct('x', 'speed', 'y', {{'speed', 'inv', 'lat'}}));      % 'speed': a channel no longer listed
            testCase.verifyEqual({cfg.x, cfg.y}, {'inv', {'inv', 'lat'}});
            cfg = plotTabCfg(struct('start', 30));
            testCase.verifyEqual(plotTabCfg(jsondecode(jsonencode(cfg))).start, 30);
            [at, ok] = parseProbes('75, 25; 50 25');
            testCase.verifyEqual({at, ok}, {[25 50 75], true});
            [~, ok] = parseProbes('25, abc');
            testCase.verifyFalse(ok);
        end
    end
end

function A = openInApp(testCase, logFile)
% Open the log in the app, with an empty cache, and take out its analysis:
% res, prep and P. The window, cache folder and remembered tabs are put back
% as they were afterwards.
tmp = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
testCase.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture('LOCALAPPDATA', tmp.Folder));
tabs = getpref('IMUAnalyser', 'tabs', '{}');
testCase.addTeardown(@() setpref('IMUAnalyser', 'tabs', tabs));
before = findall(groot, 'Type', 'figure');
IMUAnalyser(logFile);
fig = findall(groot, 'Type', 'figure');
fig = fig(~arrayfun(@(f) any(arrayfun(@(b) isequal(b, f), before)), fig));      % the app and its Settings window
testCase.addTeardown(@() delete(fig));
app = fig(arrayfun(@(f) isappdata(f, 'getAnalysis'), fig));
getAnalysis = getappdata(app, 'getAnalysis');
A = getAnalysis();
end

function res = threeRuns()
% Made-up results: three 20 s runs, at a steady 1, 2 and 3 m/s
n = 2000;  z = NaN(3 * n, 1);  run = repelem((1:3)', n);
res = struct('t', (0:3 * n - 1)' / 100, 'fs', 100, 'v', run, 'vG', run, 'vInv', z, 'yaw', z, 'latG', z, 'lonG', z, ...
    'R', z, 'roll', z, 'pitch', z, 'runSel', run, 'lapOf', zeros(3 * n, 1), 'runStart', [1; n + 1; 2 * n + 1], ...
    'runEnd', [n; 2 * n; 3 * n], 'runName', {{'A'; 'B'; 'C'}}, 'laps', zeros(0, 20), 'lapValid', false(0, 1), ...
    'clockOK', false, 'clockOff', 0);
end

function res = madeUpLaunch()
% Made-up results. Run 1: parked, creeps to 4 m/s and stops, launches at
% 3 m/s^2 at 20 s up to 21 m/s, brakes to a stop. Run 2: rolls at 5-15 m/s.
t = (0:0.01:60)';
v = interp1([0 5 7 9 20 27 34 40 45 50 60], [0 0 4 0 0 21 0 0 5 15 5], t);
v(t > 40 & t < 45) = 5;
n = numel(t);
z = NaN(n, 1);
res = struct('t', t, 'fs', 100, 'v', v, 'vG', v, 'vInv', v, 'lonG', z, 'latG', z, 'lapOf', zeros(n, 1), ...
    'runStart', [1; find(t >= 45, 1)], 'runEnd', [find(t >= 38, 1); n], 'runName', {{'A'; 'B'}}, 'laps', zeros(0, 20));
end

function k = keyNumbers(res)
% The results to compare
[LAP, CRN] = columnIndex();
good = res.lapValid(:) > 0;
k = struct('runs', numel(res.runName), 'laps', size(res.laps, 1), 'validLaps', nnz(good), ...
    'cornerPasses', size(res.corners, 1), ...
    'bestLap_s', min(res.laps(good, LAP.time)), 'meanLap_s', mean(res.laps(good, LAP.time)), ...
    'gripCeiling_g', res.gCeiling, 'meanPeak_g', mean(res.corners(:, CRN.peakG), 'omitnan'), ...
    'meanRadius_m', mean(res.corners(:, CRN.radius), 'omitnan'), ...
    'meanApex_kmh', mean(res.corners(:, CRN.apexKmh), 'omitnan'), 'rollGradient', res.rollGrad);
end
