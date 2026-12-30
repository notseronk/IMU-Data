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
        % (a name with no file there = one run per logged stretch); radius: the
        % wheel radius (m) the numbers were made with, whatever is saved with the log
        logCase = struct( ...
            'bicester', struct('file', 'Bicester motion data/2026_12_08_Bicester_Motion_Track_Day_Decoded.mf4', 'splits', 'bicester', 'radius', 0.222399490367708, ...
                'expected', struct('runs', 14, 'laps', 58, 'validLaps', 56, 'cornerPasses', 693, ...
                    'bestLap_s', 6.19095, 'meanLap_s', 37.2344116, 'gripCeiling_g', 1.08549951, 'meanPeak_g', 0.82014623, ...
                    'meanRadius_m', 17.0050897, 'meanApex_kmh', 37.0077888, 'rollGradient', 2.71879712)), ...
            'jubileeDry', struct('file', 'Jubliee 2026 data/15.11.26 Dry Test data/Jubilee 16.11.26 DryCombined.mf4', 'splits', 'dry', 'radius', 0.222038333814492, ...
                'expected', struct('runs', 8, 'laps', 185, 'validLaps', 173, 'cornerPasses', 1174, ...
                    'bestLap_s', 15.0223, 'meanLap_s', 20.3044379, 'gripCeiling_g', 0.753557642, 'meanPeak_g', 0.580796054, ...
                    'meanRadius_m', 8.93666163, 'meanApex_kmh', 22.1698149, 'rollGradient', 1.29190624)), ...
            'jubileeWet', struct('file', 'Jubliee 2026 data/15.11.26 Wet Test data/Jubilee 16.11.26 WetCombined.mf4', 'splits', 'wet', 'radius', 0.257371845477063, ...
                'expected', struct('runs', 3, 'laps', 117, 'validLaps', 112, 'cornerPasses', 720, ...
                    'bestLap_s', 15.7023, 'meanLap_s', 18.9294643, 'gripCeiling_g', 0.754176759, 'meanPeak_g', 0.653449198, ...
                    'meanRadius_m', 7.96172117, 'meanApex_kmh', 23.0449562, 'rollGradient', 1.640321)))
    end

    methods (Test)
        function resultsUnchanged(testCase, logCase)
            here = fileparts(mfilename('fullpath'));
            logFile = fullfile(here, '..', 'data', logCase.file);
            testCase.assumeTrue(isfile(logFile), ['Log not on this computer: ' logCase.file]);

            A = openInApp(testCase, logFile, logCase.radius);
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

        function startScreenListsRecentFiles(testCase)
            % Before a log is open: a button for each recent file that still exists
            tmp = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            there = fullfile(tmp.Folder, 'there.mf4');
            fclose(fopen(there, 'w'));
            keepRecent(testCase);
            setpref('IMUAnalyser', 'recent', {there, fullfile(tmp.Folder, 'gone.mf4')});
            fig = openApp(testCase);
            testCase.verifyNumElements(findall(fig, 'Type', 'uibutton', 'Text', 'there.mf4'), 1);
            testCase.verifyEmpty(findall(fig, 'Type', 'uibutton', 'Text', 'gone.mf4'));
        end

        function startScreenStaysIfAFileCannotBeOpened(testCase)
            tmp = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture('LOCALAPPDATA', tmp.Folder));
            bad = fullfile(tmp.Folder, 'bad.mf4');
            fid = fopen(bad, 'w');  fprintf(fid, 'not a log');  fclose(fid);
            keepRecent(testCase);
            setpref('IMUAnalyser', 'recent', {bad});
            fig = openApp(testCase);
            pushButton(fig, 'bad.mf4');
            testCase.verifyNumElements(findall(fig, 'Type', 'uibutton', 'Text', 'Open a log or session...'), 1);
        end

        function logOpensAgainFromTheRecentList(testCase)
            % The second time, everything comes from the cache and the MF4 is
            % not opened; new settings must still read it
            here = fileparts(mfilename('fullpath'));
            src = fullfile(here, '..', 'data', 'Jubliee 2026 data/15.11.26 Wet Test data/Jubilee 16.11.26 WetCombined.mf4');
            testCase.assumeTrue(isfile(src), 'Log not on this computer');
            tmp = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            testCase.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture('LOCALAPPDATA', tmp.Folder));
            keepRecent(testCase);
            setpref('IMUAnalyser', 'recent', {'C:/gone/x.mf4', src});
            typeVehicle(testCase, 0.25);
            first = openApp(testCase);
            pushButton(first, 'Jubilee 16.11.26 WetCombined.mf4');
            A = readApp(first);
            delete(first);
            testCase.verifyEqual(getpref('IMUAnalyser', 'recent'), {fullPath(src), 'C:/gone/x.mf4'});      % moved to the top, once
            testCase.verifyEqual(A.P.lapMinS, 4);

            again = openApp(testCase);
            pushButton(again, 'Jubilee 16.11.26 WetCombined.mf4');
            testCase.verifyEmpty(findall(again, 'Type', 'uibutton', 'Text', 'Open a log or session...'));
            B = readApp(again);
            testCase.verifyEqual(keyNumbers(B.res), keyNumbers(A.res));

            box = findall(again, 'Type', 'uispinner', 'Tag', 'smoothS');     % on the Processing tab
            testCase.assertNumElements(box, 1);
            box.Value = 0.6;
            pushButton(again, 'Analyse');
            C = readApp(again);
            testCase.verifyNotEqual(C.res.latG, A.res.latG);
            testCase.verifyEqual(numel(C.res.runName), numel(A.res.runName));
        end

        function lapLineCrossingsCloserThanTheShortestLapAreIgnored(testCase)
            % 5 s circles through a line: every one counts with 4 s, every other with 8 s
            t = (0:0.01:30)';
            x = 10 * cos(2 * pi * t / 5 + 1);
            y = 10 * sin(2 * pi * t / 5 + 1);
            line = [5 0; 15 0];
            [~, t4] = lineCrossings(t, x, y, line, 4);
            [~, t8] = lineCrossings(t, x, y, line, 8);
            testCase.verifyEqual(diff(t4(:)), 5 * ones(5, 1), 'AbsTol', 0.02);
            testCase.verifyEqual(diff(t8(:)), 10 * ones(2, 1), 'AbsTol', 0.02);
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

        function unreadableRunsAreReportedAndASaveIsWhole(testCase)
            d = tempname;
            mkdir(d);
            testCase.addTeardown(@() rmdir(d, 's'));
            logFile = fullfile(d, 'a.mf4');
            fid = fopen(splitsFile(logFile), 'w');
            fprintf(fid, '{"runs": [{"start_s": 1');               % cut short
            fclose(fid);
            [~, ~, ~, unreadable] = loadSplits(logFile);
            testCase.verifyTrue(unreadable);

            res = threeRuns();
            seg = emptySeg();
            seg.manual = true;
            seg.runs = [res.t(res.runStart), res.t(res.runEnd)];
            seg.runName = {'a'; 'b'; 'c'};
            seg.group = {''; ''; ''};
            seg.runLine = NaN(3, 4);
            res.clockOK = false;
            res.clockOff = 0;
            writeSplitsFile(splitsFile(logFile), seg, 1:3, res, res.t, [], [], {}, [], 0);
            [got, ~, ~, unreadable, car, clock] = loadSplits(logFile);
            testCase.verifyEmpty(car);                          % none typed: asked again next time
            testCase.verifyEqual(clock, 0);
            testCase.verifyFalse(unreadable);
            testCase.verifyEqual(got.runName, seg.runName);
            testCase.verifyEqual(got.runs, seg.runs, 'AbsTol', 1e-6);
            testCase.verifyNumElements(dir(fullfile(d, '*.part')), 0);
        end

        function vehicleValuesAreKeptWithTheLog(testCase)
            d = tempname;
            mkdir(d);
            testCase.addTeardown(@() rmdir(d, 's'));
            f = splitsFile(fullfile(d, 'a.mf4'));
            res = threeRuns();
            res.clockOK = false;
            res.clockOff = 0;
            for radius = [0.231 NaN]                            % NaN: left blank
                car = struct('wheelRadius', radius, 'gearbox', 13.5, 'imuFwd', -0.2, 'imuLeft', 0.05, 'imuUp', 0.1);
                writeSplitsFile(f, emptySeg(), [], res, res.t, [], [], {}, car, 1);
                [~, ~, ~, ~, got, clock] = loadSplits(fullfile(d, 'a.mf4'));
                testCase.verifyEqual(got, car);
                testCase.verifyEqual(clock, 1);
            end
        end

        function impossibleVehicleValuesAreRefused(testCase)
            P = struct();
            for k = {'smoothS', 'yawMinRadius', 'vMin', 'yawMinCorner', 'cornerMinS', 'cornerMinG', 'hairpinMin', 'lapCloseMax', ...
                    'lapClosePct', 'lapLenPct', 'lapMinS', 'skidYaw', 'skidTurns', 'cornerMatchFrac', 'gyroBiasWinMin', 'utcOffsetH'}
                P.(k{1}) = 1;
            end
            P.hairpinMax = 5;  P.rMax = 60;  P.gnssSpeedScale = NaN;
            P.wheelRadius = NaN;  P.gearbox = 14;  P.imuFwd = 0;  P.imuLeft = 0;  P.imuUp = 0;
            testCase.verifyEmpty(settingsProblems(P));
            for bad = {'wheelRadius', 222; 'wheelRadius', 0; 'gearbox', 0; 'gearbox', NaN; 'imuFwd', 300; 'imuUp', NaN; 'imuLeft', Inf}'
                Q = P;
                Q.(bad{1}) = bad{2};
                msg = settingsProblems(Q);
                testCase.verifyEqual(msg(:, 1), bad(1));
            end
        end

        function sessionOfTheFirstVersionGetsTheNewFields(testCase)
            seg = rmfield(emptySeg(), {'lapStarts', 'runLine'});
            seg.runs = [0 10; 20 30];
            got = upgradeSeg(seg);
            testCase.verifyEqual(sort(fieldnames(got)), sort(fieldnames(emptySeg())));
            testCase.verifyEqual(got.runs, seg.runs);
            testCase.verifyEqual(got.runLine, NaN(2, 4));
        end

        function croppedCopyCannotReplaceItsLog(testCase)
            d = tempname;
            mkdir(d);
            testCase.addTeardown(@() rmdir(d, 's'));
            f = fullfile(d, 'a.mf4');
            fclose(fopen(f, 'w'));
            asIs = fullfile(d, '.', 'a.mf4');
            testCase.verifyTrue(sameFile(f, asIs));
            testCase.verifyFalse(sameFile(f, fullfile(d, 'b.mf4')));
            testCase.verifyError(@() writeCroppedMf4(f, asIs, table(), [0 1], []), ?MException);
            testCase.verifyTrue(isfile(f));
        end

        function opensWithAPlotTabThatHasNoChannels(testCase)
            old = getpref('IMUAnalyser', 'tabs', '{}');
            testCase.addTeardown(@() setpref('IMUAnalyser', 'tabs', old));
            cfg = plotTabCfg(struct('title', 'Empty', 'y', {{}}));
            setpref('IMUAnalyser', 'tabs', jsonencode(struct('tabs', {{cfg}})));
            fig = openApp(testCase);
            testCase.verifyNotEmpty(findall(fig, 'Type', 'uicheckboxtree'));
            % whole runs are shown, so their start can be chosen
            start = findall(fig, 'Type', 'uidropdown', '-function', @(d) any(strcmp(d.Items, 'Run start')));
            testCase.verifyEqual(char(start.Enable), 'on');
        end

        function missingReadingsStayEmpty(testCase)
            % Nothing is made up before, after or between readings
            y = resampleTo((0.05:0.1:4)', [1; 1.2; 1.4; 3; 3.2], [1; 2; 3; 40; 50]);
            t = (0.05:0.1:4)';
            has = (t > 1 & t < 1.4) | (t > 3 & t < 3.2);
            testCase.verifyEqual(isfinite(y), has);

            d = distanceAlong(struct('t', [0; 0.1; 0.2; 0.3; 5; 5.1], 'v', 10 * ones(6, 1)), 1:6);
            testCase.verifyEqual(d, [0; 1; 2; 3; NaN; NaN], 'AbsTol', 1e-9);
            d = distanceAlong(struct('t', (0:4)' / 10, 'v', [10; 10; NaN; 10; 10]), 1:5);
            testCase.verifyEqual(d, [0; 1; NaN; NaN; NaN], 'AbsTol', 1e-9);
        end

        function wheelSpeedGapIsNotFilledWhileMoving(testCase)
            % Motor RPM missing from 10 to 20 s; GNSS says standing from 15 s
            t = (0:0.01:30)';
            vG = 10 * ones(size(t));
            vG(t > 15 & t < 20) = 0;
            tr = [0:0.02:10, 20:0.02:30]';
            rpm = struct('t', tr, 'd', 5000 * ones(size(tr)));
            P = struct('gearbox', 14, 'wheelRadius', 0.2, 'speedSource', 'wheel');

            [v, ~, vInv] = vehicleSpeed(struct('invL', rpm, 'invR', rpm), t, vG, P);

            testCase.verifyTrue(all(isnan(vInv(t > 10.01 & t < 19.99))));
            testCase.verifyTrue(all(isnan(v(t > 10.01 & t < 14.99))));
            testCase.verifyEqual(v(t > 15.01 & t < 19.99), zeros(nnz(t > 15.01 & t < 19.99), 1));
            testCase.verifyEqual(v(t < 9.99), vInv(t < 9.99));
        end

        function wheelRadiusIsTheOneTyped(testCase)
            % Never worked out: with none typed there is no wheel speed
            t = (0:0.01:10)';
            vG = 10 * ones(size(t));
            rpm = struct('t', t, 'd', 5000 * ones(size(t)));
            sig = struct('invL', rpm, 'invR', rpm);
            P = struct('gearbox', 14, 'wheelRadius', 0.23, 'speedSource', 'wheel');

            [v, ~, vInv] = vehicleSpeed(sig, t, vG, P);
            testCase.verifyEqual(vInv, 5000 / 14 * 2 * pi / 60 * 0.23 * ones(size(t)), 'RelTol', 1e-12);
            testCase.verifyEqual(v, vInv);

            P.wheelRadius = NaN;
            [v, ~, vInv] = vehicleSpeed(sig, t, vG, P);
            testCase.verifyTrue(all(isnan(vInv)));
            testCase.verifyEqual(v, vG);
        end

        function onlyRealTimesOfDayAreRead(testCase)
            res = struct('clockOK', true, 'clockOff', 36000);
            testCase.verifyEqual(parseClock(res, '10:05:30.5'), 330.5);
            testCase.verifyEqual(parseClock(res, '10:05'), 300);
            for bad = {'10:99:00', '10:00:60', '24:00:00', 'abc', ''}
                testCase.verifyEqual(parseClock(res, bad{1}), NaN);
            end
            res.clockOK = false;
            testCase.verifyEqual(parseClock(res, '12.5 s'), 12.5);
            testCase.verifyEqual(parseClock(res, '5i'), NaN);
        end

        function gnssSpeedWithoutAFixOrInAGlitchIsRemoved(testCase)
            ts = (0:0.1:20)';
            v = 5 * ones(size(ts));
            noFix = ts < 1.95;
            v(noFix) = 0;                           % the receiver sends 0 before its first fix
            v(ts > 9.95 & ts < 11.05) = 30;         % a 1.1 s glitch
            pos = [52 * ~noFix, -1 * ~noFix];
            sig = struct('spd', struct('t', ts, 'd', v), 'pos', struct('t', ts, 'd', pos));
            t = (0:0.01:20)';

            vG = gnssSpeed(sig, t, struct('gnssSpeedScale', 1));

            empty = t < 1.99 | (t > 9.91 & t < 11.09);
            testCase.verifyTrue(all(isnan(vG(empty))));
            testCase.verifyEqual(vG(t > 2.01 & t < 9.89), 5 * ones(nnz(t > 2.01 & t < 9.89), 1));
        end

        function cornersKeepTheirNamesWhenTheLapStartMoves(testCase)
            % Six laps of five corners. The lap start moves on by 0.09 of a
            % lap each time, as it does on laps cut from the gyro.
            [C, laps, frac, turn] = movingLaps([0.05 0.20 0.45 0.60 0.90], [1 -1 1 1 -1]);
            named = nameCorners(C, laps, true(6, 1), 1, frac, NaN, NaN, struct('cornerMatchFrac', 0.08));
            [~, CRN] = columnIndex();
            testCase.verifyEqual(named(:, CRN.turn), turn);
            testCase.verifyEqual(named(:, 1:CRN.turn - 1), C(:, 1:CRN.turn - 1));    % only the names are set
        end

        function cornersThatFitSeveralWaysAreNotNamed(testCase)
            % Four equal corners: no telling which is which on another lap
            [C, laps, frac] = movingLaps([0.1 0.35 0.6 0.85], [1 1 1 1]);
            named = nameCorners(C, laps, true(6, 1), 1, frac, NaN, NaN, struct('cornerMatchFrac', 0.08));
            [~, CRN] = columnIndex();
            testCase.verifyEqual(named(:, CRN.turn), [(1:4)'; zeros(20, 1)]);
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

        function gnssSpeedAsLoggedKeepsEverything(testCase)
            t = (0:0.1:20)';
            v = 10 + 0 * t;
            v(100) = 30;                                        % a false reading
            sig.spd = struct('t', t, 'd', v);
            [vG, ~, raw, did] = gnssSpeed(sig, t, struct('gnssSpeedScale', 1));
            testCase.verifyEqual(raw, v);
            testCase.verifyEqual(vG, 10 + 0 * t, 'AbsTol', 1e-9);
            testCase.verifyEqual(did, struct('glitches', 1, 'noFix', 0));
        end

        function stepGraphsShowBeforeAndAfter(testCase)
            % The preview of each processing step, with settings not analysed yet
            n = 1000;
            t = (0:n - 1)' / 100;
            t(501:end) = t(501:end) + 60;                       % the logger was off
            one = ones(n, 1);
            prep = struct('t', t, 'fs', 100, 'v', 10 * one, 'vG', 9 * one, 'vInv', 10 * one, 'gnssRaw', 8 * one, 'yaw', 20 * one, ...
                'yawS', 20 * one, 'latGunsm', sin(t * 40), 'lonGunsm', cos(t * 40), 'latG', 0.5 * one, 'latGraw', 0.6 * one, 'lonG', 0.1 * one, ...
                'lonGstatic', 0.2 * one, 'gyroDrift', 0 * one, 'roll', one, 'R', 28 * one, ...
                'did', struct('glitches', 2, 'noFix', 0, 'parkedS', 5, 'gravity', 9.8, 'driftSteady', true));
            used = struct('smoothS', 0.3, 'yawMinRadius', 8, 'vMin', 2, 'rMax', 60, 'gyroBiasWinMin', 30, 'speedSource', 'wheel', ...
                'attitude', 'corr', 'wheelRadius', 0.2);
            jj = (1:n)';
            P = used;
            P.smoothS = 0.1;
            D = stepSignals(prep, used, P, 'smooth', 'lat', jj);
            testCase.verifyEqual(D.before, prep.latGunsm);
            testCase.verifyEqual(D.after, movmean(prep.latGunsm, 10));
            P.smoothS = 0;
            D = stepSignals(prep, used, P, 'smooth', 'lon', jj);
            testCase.verifyEqual(D.after, prep.lonGunsm);
            D = stepSignals(prep, used, P, 'speed', 'v', jj);
            testCase.verifyEqual([D.before(1), D.after(1)], [9 10] * 3.6, 'AbsTol', 1e-9);
            P.speedSource = 'gnss';
            D = stepSignals(prep, used, P, 'speed', 'v', jj);
            testCase.verifyEqual([D.before(1), D.after(1)], [10 9] * 3.6, 'AbsTol', 1e-9);
            P.rMax = 20;                                        % the radius is 28.6 m
            D = stepSignals(prep, used, P, 'radius', 'r', jj);
            testCase.verifyEqual(D.before(1), 10 / deg2rad(20), 'AbsTol', 1e-9);
            testCase.verifyTrue(all(isnan(D.after)));
            D = stepSignals(prep, used, P, 'drift', 'yaw', jj);
            testCase.verifyEmpty(D.before);                     % nothing was corrected: no graph made up
            txt = stepResults(prep, used);
            testCase.verifyEqual(txt.drift, 'Already steady: nothing changed');
            testCase.verifyEqual(txt.smooth, 'Average of 30 samples');

            old = stepSignals(rmfield(prep, 'did'), used, P, 'smooth', 'lat', jj);     % a session of an older version
            testCase.verifyEmpty(old.before);
            testCase.verifyNotEmpty(old.note);

            f = figure('Visible', 'off');
            testCase.addTeardown(@() delete(f));
            ax = axes(f);
            plotStep(ax, stepSignals(prep, used, used, 'gnss', 'v', jj), 'Run 1');
            L = findall(ax, 'Type', 'line');
            testCase.verifyEqual(nnz(isnan(L(1).YData)), 1);    % the line is broken where the logger was off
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

function A = openInApp(testCase, logFile, radius)
% Open the log in the app, with an empty cache and this wheel radius (m), and take out its analysis:
% res, prep and P. The window, cache folder and remembered tabs are put back
% as they were afterwards.
tmp = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
testCase.applyFixture(matlab.unittest.fixtures.EnvironmentVariableFixture('LOCALAPPDATA', tmp.Folder));
keepRecent(testCase);
tabs = getpref('IMUAnalyser', 'tabs', '{}');
testCase.addTeardown(@() setpref('IMUAnalyser', 'tabs', tabs));
typeVehicle(testCase, radius);
before = findall(groot, 'Type', 'figure');
IMUAnalyser(logFile);
fig = findall(groot, 'Type', 'figure');
fig = fig(~arrayfun(@(f) any(arrayfun(@(b) isequal(b, f), before)), fig));      % the app and its Settings window
testCase.addTeardown(@() delete(fig));
app = fig(arrayfun(@(f) isappdata(f, 'getAnalysis'), fig));
getAnalysis = getappdata(app, 'getAnalysis');
A = getAnalysis();
if A.P.wheelRadius ~= radius || A.P.gearbox ~= 14 || any([A.P.imuFwd A.P.imuLeft A.P.imuUp])      % others are saved with the log
    b = findall(app, 'Type', 'uibutton', 'Text', 'Vehicle...');
    b.ButtonPushedFcn(b, []);
    A = getAnalysis();
end
end

function typeVehicle(testCase, radius)
% Type this wheel radius (m) in the Vehicle window when it opens. What the user
% typed last (the start for a new log) is put back afterwards.
had = ispref('IMUAnalyser', 'vehicle');
last = getpref('IMUAnalyser', 'vehicle', struct());
if had
    testCase.addTeardown(@() setpref('IMUAnalyser', 'vehicle', last));
else
    testCase.addTeardown(@() rmpref('IMUAnalyser', 'vehicle'));
end
testCase.applyFixture(matlab.unittest.fixtures.PathFixture(fullfile(fileparts(mfilename('fullpath')), 'tests', 'stubs')));
t = answerVehicle(radius);
testCase.addTeardown(@() delete(t));
testCase.addTeardown(@() stop(t));
end

function fig = openApp(testCase)
% The app without a log, and its Settings window; closed after the test
before = findall(groot, 'Type', 'figure');
IMUAnalyser();
fig = findall(groot, 'Type', 'figure');
fig = fig(~arrayfun(@(f) any(arrayfun(@(b) isequal(b, f), before)), fig));
testCase.addTeardown(@() delete(fig(isvalid(fig))));
end

function pushButton(fig, txt)
b = findall(fig, 'Type', 'uibutton', 'Text', txt);
b(1).ButtonPushedFcn(b(1), []);
end

function A = readApp(fig)
app = fig(arrayfun(@(f) isappdata(f, 'getAnalysis'), fig));
getAnalysis = getappdata(app, 'getAnalysis');
A = getAnalysis();
end

function keepRecent(testCase)
% Put the list of recent files back after the test
recent = getpref('IMUAnalyser', 'recent', {});
testCase.addTeardown(@() setpref('IMUAnalyser', 'recent', recent));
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

function [C, laps, frac, turn] = movingLaps(at, dirn)
% Six gyro laps of 1000 samples of a track with corners at fractions "at" of
% a lap, turning "dirn"; each lap starts 0.09 of a lap further on. turn = the
% corner each pass really is.
[LAP, CRN] = columnIndex();
n = numel(at);
laps = zeros(6, 6);
C = zeros(6 * n, 9);
turn = zeros(6 * n, 1);
frac = repmat((0:999)' / 1000, 6, 1);
for q = 1:6
    laps(q, [LAP.run LAP.num LAP.startIdx LAP.endIdx LAP.time LAP.src]) = [1 q 1000 * q - 999 1000 * q 10 1];
    [where, o] = sort(mod(at - 0.09 * (q - 1), 1));
    k = (q - 1) * n + (1:n);
    C(k, CRN.run) = 1;
    C(k, CRN.lap) = q;
    C(k, CRN.apexIdx) = 1000 * (q - 1) + 1 + round(1000 * where);
    C(k, CRN.dir) = dirn(o);
    turn(k) = o;
end
end
