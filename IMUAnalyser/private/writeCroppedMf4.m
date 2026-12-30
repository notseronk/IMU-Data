function [nWritten, skipped, cancelled] = writeCroppedMf4(src, out, CG, runs, progress)
% Write a copy of the MF4 "src" to "out" with only the time around the runs
% (rows [start end], s): each run plus 60 s before and 30 s after, the
% parked time the IMU levelling and gyro zero use. Each channel group in
% the table CG (rows of the datastore's ChannelGroups) is kept with its
% name and the logger's own timestamps, compressed.
% progress(fraction, message) is called before each group; it returns true
% to cancel, which deletes the part-written file.
% nWritten: groups written. skipped: groups that could not be copied, as
% 'name (reason)'. cancelled: true if progress asked to stop.
assert(~sameFile(src, out), 'the cropped copy can''t replace the log it is made from');
nWritten = 0;
skipped = {};
cancelled = false;
% time to keep, overlapping windows joined
K = sortrows([runs(:, 1) - 60, runs(:, 2) + 30]);
for q = size(K, 1):-1:2
    if K(q, 1) <= K(q - 1, 2)
        K(q - 1, 2) = max(K(q - 1, 2), K(q, 2));
        K(q, :) = [];
    end
end
nG = height(CG);
warnState = warning('off', 'all');      % mdfRead's notes on mixed raw/physical values
restoreWarnings = onCleanup(@() warning(warnState));
if isfile(out)
    delete(out);
end
info = mdfInfo(src);
try
    info.Comment = sprintf('Cropped by IMU Analyser from %s', src);
catch
end
mdfCreate(out, FileInfo=info);
for gi = 1:nG
    if progress((gi - 1) / nG, sprintf('Channel group %d of %d: %s', gi, nG, string(CG.AcquisitionName(gi))))
        if isfile(out)
            delete(out);
        end
        cancelled = true;
        return;
    end
    try
        % read only from the first kept window to the last (mdfRead is
        % also several times faster than the datastore's readall)
        try
            C = mdfRead(src, GroupNumber=CG.GroupNumber(gi), TimeRange=seconds([max(0, K(1, 1)), K(end, 2)]));
        catch
            C = mdfRead(src, GroupNumber=CG.GroupNumber(gi));   % e.g. range past the end of the log
        end
        T = C{1};
        tt = seconds(T.Properties.RowTimes);
        in = false(size(tt));
        for q = 1:size(K, 1)
            in = in | (tt >= K(q, 1) & tt <= K(q, 2));
        end
        if ~any(in), continue; end
        T = T(in, :);
        cp = properties(T.Properties.CustomProperties);
        if ~isempty(cp)
            T = rmprop(T, cp);
        end
        T = mdfAddChannelGroupMetadata(T);
        for p = ["AcquisitionName" "Comment" "SourceName" "SourcePath" "SourceComment"]
            if ismember(p, CG.Properties.VariableNames)
                val = string(CG.(p)(gi));
                if ismissing(val)
                    val = "";
                end
                T.Properties.CustomProperties.("ChannelGroup" + p) = val;
            end
        end
        mdfWrite(out, T, CompressionType="deflate");
        nWritten = nWritten + 1;
    catch err
        skipped{end + 1} = sprintf('%s (%s)', string(CG.AcquisitionName(gi)), err.message); %#ok<AGROW>
    end
end
end
