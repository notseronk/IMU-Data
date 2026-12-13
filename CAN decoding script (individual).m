

inputfolder = ("C:\Users\lolym\OneDrive - The University of Nottingham\Third year\FS\IMU Data\data\17_08_25 Jubilee 1 Can Edge 2 Logs");
outputfolder = fullfile(inputfolder,output);
dbc=canDatabase("UoNRacing-2026-01-04.dbc");

if ~exist(outputfolder, "dir")
    mkdir(outputfolder);
end

mf4files = dir(fullfile(inputfolder,"**", "*.mf4"));
fprintf("found %d MF4 files.\n", numel(mf4Files));

for k = 1:numel(mf4Files)
    
    inpath = fullfile(mf4Files(k).folder, mf4files(k).name);
    
    [~, basename, ~]= fileparts(mf4Files(k).name);
    fprintf("[%d/%d] Decoding %s...\n",k,numel(mf4Files),mf4Files(k).name);

    try
        m=mdf(inpath);
        rawTimetable =read(m,1,"Data");

        decodedSignals = canUnpack(rawTimetable,dbc);
        outFile = fullfile(outputfolder, baseName + "_decoded.mat");
        save(outFile, "decodedSignals");
    catch ME
        warning("Failed on %s",mf4files(k).name, ME.message);
    end
end

disp("Done! Decoded files saved to" + outputfolder);
