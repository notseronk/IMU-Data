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
