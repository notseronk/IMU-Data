function allSame = compareSmoke(a, b)
%COMPARESMOKE  Compare everything two smokeTest runs wrote.
%
%   compareSmoke(a, b)   a, b: the folders smokeTest returned
%
% Prints SAME or DIFFERENT for: the analysis at the end (res.mat), the
% steps and their counts, the saved split files, the session file (all
% but its save time), the cropped MF4 (groups, samples, comment; if both
% runs made one), every
% sheet of the Export spreadsheet, and every screenshot (with the share
% of pixels that differ). Returns true if everything is the same.
lab = {'DIFFERENT', 'SAME'};
allSame = true;
    function say(what, same)
        fprintf('%-36s %s\n', what, lab{1 + same});
        allSame = allSame && same;
    end

ra = load(fullfile(a, 'res.mat'));  rb = load(fullfile(b, 'res.mat'));
say('analysis at the end (res)', isequaln(ra.res, rb.res));
for f = ["steps.txt", "saved.splits.json"]
    say(f, strcmp(fileread(fullfile(a, f)), fileread(fullfile(b, f))));
end
sa = load(fullfile(a, 'session.imusession'), '-mat');  sb = load(fullfile(b, 'session.imusession'), '-mat');
sa = rmfield(sa.session, 'saved');  sb = rmfield(sb.session, 'saved');
say('session file (all but save time)', isequaln(sa, sb));
if ~isequaln(sa, sb)
    fn = fieldnames(sa);
    fprintf('   differs: %s\n', strjoin(fn(~cellfun(@(f) isequaln(sa.(f), sb.(f)), fn)), ', '));
end
if isfile(fullfile(a, 'cropped.mf4')) && isfile(fullfile(b, 'cropped.mf4'))
    say("cropped.splits.json", strcmp(fileread(fullfile(a, 'cropped.splits.json')), fileread(fullfile(b, 'cropped.splits.json'))));
    ca = mdfChannelGroupInfo(fullfile(a, 'cropped.mf4'));  cb = mdfChannelGroupInfo(fullfile(b, 'cropped.mf4'));
    say('cropped MF4 groups and samples', isequal(ca.NumSamples, cb.NumSamples) && isequal(ca.AcquisitionName, cb.AcquisitionName));
    ia = mdfInfo(fullfile(a, 'cropped.mf4'));  ib = mdfInfo(fullfile(b, 'cropped.mf4'));
    say('cropped MF4 comment', isequal(ia.Comment, ib.Comment));
else
    fprintf('%-36s %s\n', 'cropped MF4', 'not compared (not made in both)');
end
xa = dir(fullfile(a, 'export', '*_results.xlsx'));
xb = fullfile(b, 'export', xa(1).name);
xa = fullfile(xa(1).folder, xa(1).name);
if ~isequal(sheetnames(xa), sheetnames(xb)), say('Export sheet names', false); end
for s = intersect(sheetnames(xa), sheetnames(xb), 'stable')'
    ta = readtable(xa, 'Sheet', s, 'VariableNamingRule', 'preserve');
    tb = readtable(xb, 'Sheet', s, 'VariableNamingRule', 'preserve');
    say("Export sheet " + s, isequaln(ta, tb));
end
pa = [dir(fullfile(a, '*.png')); dir(fullfile(a, 'export', '*.png'))];
nTop = numel(dir(fullfile(a, '*.png')));                % the rest are in export
for k = 1:numel(pa)
    fa = fullfile(pa(k).folder, pa(k).name);  fb = fullfile(b, pa(k).name);
    if k > nTop, fb = fullfile(b, 'export', pa(k).name); end
    if ~isfile(fb), say("picture " + pa(k).name + " (missing)", false);  continue; end
    A = imread(fa);  B = imread(fb);
    if ~isequal(size(A), size(B)), say("picture " + pa(k).name + " (size)", false);  continue; end
    d = any(A ~= B, 3);
    fprintf('%-36s %s (%.3f%% of pixels differ)\n', "picture " + pa(k).name, lab{1 + ~any(d(:))}, 100 * mean(d(:)));
    allSame = allSame && ~any(d(:));
end
end
