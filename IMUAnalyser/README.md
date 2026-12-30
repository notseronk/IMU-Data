# IMU Analyser

MATLAB app that analyses cornering from the car's CANedge logs: lateral g,
corner radius, apex speed, laps, runs, g-g and body roll.

## Requirements and start-up
- MATLAB with the **Vehicle Network Toolbox** (reads the MF4). Nothing else: roll/pitch
  correction is built in (the Navigation Toolbox is no longer needed). Developed and
  tested on R2026b; older releases haven't been checked.
- Keep `IMUAnalyser.m` and the `private` folder next to it together; run `IMUAnalyser`.
- For summer tests set **Clock offset from UTC = 1** in Settings, then **Analyse**. **Save** keeps it with the log.

**Opening speed.** The first time a log is opened (or re-analysed with new settings)
its channels are read and prepared, then kept in a cache on this computer
(`%LOCALAPPDATA%\IMUAnalyser\cache`, not in OneDrive; ~60 MB per log, kept under
2 GB, oldest dropped first). Opening it again with the same settings skips that work.
A changed log, channel mapping or setting is prepared afresh automatically.
**Settings → Clear cache** empties it.

## Using it
**Start screen**: until a log is open, there is an Open button and the last five logs or
sessions opened that are still where they were; click one to open it.

**Top bar**: **Open…**, **Save**, **Save as…**, **Analyse**, **Settings…** (channel mapping
found by CAN ID, corner and lap thresholds: see [Settings](#settings)),
**Vehicle…** (wheel radius, gearbox ratio, IMU position: see [Vehicle](#vehicle)),
**Pop out plot** and **Export…** (the plots on the open tabs as PNG, with the Track map tab
open each run's track map whole and on its best lap, and one Excel file
with sheets Runs, Corners, All corner passes, Filtered corner passes (if the Corners
tab is filtered), Laps, Log and one per plot tab with probes, for the current selection).
The name of the open log is at its right; point at it for the folder.

**Left panel** (laid out like MATLAB's Tire Manager): the **session tree**, the log and its
runs, each with its times, laps and best lap (if it has any) and top GNSS speed (the Runs
sheet of Export has the inverter's too). Select one run, several (Ctrl/Shift-click),
a split group, or the log itself (whole session); **every tab shows only what is
selected**. Grey bars can be dragged
to resize panels. To hide the session tree, drag the bar beside it far to the left or
double-click it; drag it right or double-click it to bring the tree back.

**Open… / Save / Save as…** (next to the file name):
- **Open…** takes an MF4 log or a saved `.imusession`.
- Edits aren't saved until you press **Save** (Ctrl+S); the title bar shows `*` until
  then, and closing or opening another file asks first. For an MF4, Save writes
  `<log>.splits.json` next to it, which is loaded with the log next time.
- **Save as…** lets you pick the format:
  - **Session** (`.imusession`, ~50 MB for an 80-min log): runs, splits, names,
    lap line, hand times, settings *and* the analysed data. Reopens in a few seconds
    exactly as you left it, even without the MF4 (only needed to re-analyse).
  - **Cropped MF4, analyser channels only**: just the runs (plus 60 s of parked time
    before each and 30 s after, which the levelling uses) of the channel groups in the
    channel mapping, with their own `.splits.json`. The data is copied as logged, with
    the logger's own timestamps. About 10 s to write, ~20 MB.
  - **Cropped MF4, all channel groups**: the same with every channel group, for
    other tools; takes a few minutes.
  Opening a cropped MF4 re-analyses it, so a few numbers can differ very slightly
  from the full log (levelling and calibration see less parked data). If only some
  runs are selected, it asks whether to include all runs or just those.

| Tab | Shows |
|---|---|
| Track map | Any run, whole (default) or one of its laps, drawn from GNSS position (from wheel speed + gyro heading only for a log without GNSS position). **Colour by** picks what the colour shows: lateral g (absolute or signed), long g, combined g, vertical g, speed (GNSS, inverter), wheel slip (inverter − GNSS), corner radius, yaw rate, roll, pitch, throttle, brake, steering, GNSS satellites, accuracy or PDOP, lap number or time into run. Every apex dotted, named corners labelled (median radius · speed); untick **Turn markers** to hide both |
| Lat g vs radius | Cornering samples + 95th-percentile grip envelope |
| Apex speed | Speed at each corner's tightest point vs radius; hairpins highlighted |
| g-g & roll | Braking vs cornering g; body roll vs lateral g (roll gradient). **Compare selected runs** (default) gives each selected run its own colour and 95th-percentile outline, with its brake / accel / lateral limits in the legend; **All selected runs combined** draws them as one cloud. Selecting groups in the tree compares each group as one item (e.g. Skidpad 12psi vs 10psi, each with its LH + RH runs together); selecting a single group compares its runs. The roll plot follows the same choice: each run gets its own colour and fitted roll gradient in the legend; a run that corners only one way (e.g. a skidpad) is fitted through the roll zero from the whole log and drawn dashed. **Outlines only** hides the dots on both plots |
| Lap times | Per run; × = mis-cut lap; type hand times to compare |
| Overview & runs | Lap times or speed (GNSS, inverter or both) over the session (**Show** dropdown above the timeline; selected runs highlighted) + GNSS map, and the run tools. **Crop** / **Split** (one run) and **Add run** open a preview: drag the orange lines, click split points (right-click removes one) or split at stops longer than N s, or type times; nothing changes until **Apply** (Esc cancels). **Merge** / **Delete** act on the selection. **Undo** / **Redo** (Ctrl+Z / Ctrl+Y) step back and forward through edits to the runs, names, lap line and hand lap times (the last 50; not settings or plot tabs; opening another file clears them). **Keep original** makes a split run a group in the tree (merge the group to undo). Type a name to rename the selected run or group. **Draw lap line** on the map to cut laps at a start/finish line: it is for the selected runs, or every run if the whole session is selected, and each run keeps its own (so runs on different layouts can have different lines). **Clear lap line** removes it from the selected runs (or all). A run that doesn't cross its line twice keeps its gyro laps, and the Log tab names it. The map shows the lap lines of the runs on show. Scroll on the timeline to zoom, or use the upright sliders beside the timeline and the map (up = closer); when zoomed, drag the bar under it to move along the log (**Whole log**, above the timeline, zooms out). On the map the selected runs are coloured by speed (purple slow, yellow fast) with a green dot at the start and arrows for the direction; untick **Other runs** to hide the rest. Drag the grey bar between the timeline and the map to resize them. With **Lap times** chosen in that dropdown (the default), selected runs that have laps show as one bar per lap instead of the speed (height = lap time, orange = mis-cut, the x axis is still time) and the map shows one lap at a time, with the run's other laps faint behind it: point at a bar to see that lap. **Crop** then goes from lap to lap. On the speed view the map shows the 20 s inside the end moved last. **Trim to driving** and **Whole laps** place both ends for you. A cropped run keeps its lap cuts where they were (`lapStarts_s` in the splits file). On the speed view, **One lap at a time** (above the map, ticked by default) does the same for the selected runs' laps: point at a lap and the map shows just that lap, with a white band over it on the timeline; untick it to see the runs whole. Hover the timeline to see the car on the map; drag the map to move it, scroll to zoom, double-click to fit. A view you zoomed or dragged to is kept while you point at laps of the same runs; choosing other runs fits the map to them again. A new log starts as one run per stretch the logger was recording (nothing is split at stops: use Split → "At stops longer than"); deleting `<log>.splits.json` goes back to that |
| Corners | Every corner pass in the selected runs, or a summary per corner (medians); filter by run, corner, direction, radius, apex speed, peak g, or tick "Valid laps only" |
| Log | Calibration and data-quality checks: **read this first** |
| Plot tabs | Your own plots, as many as you like. Start one from the **+** tab, then choose the run and x axis (time, distance or any channel) and tick one or more channels for y. The arrows beside **Lap** go to the previous or next lap and keep the zoom. The channels are in groups (speed, acceleration, cornering & attitude, driver inputs, GNSS quality) that open and close; ticking a group ticks everything in it, and channels the log doesn't have are not listed. Two units share one plot with left and right y axes, or pick *A panel per unit* for stacked plots that zoom together (always used for three or more units). Lines against time/distance, dots otherwise, unless you set the style. Each plot keeps the run it was made with, whatever is selected in the tree, and it is saved with the log. *Runs selected in the tree now* overlays those runs and keeps them; *Follow the session tree* makes the plot change with the selection. **Lap** shows the whole run, all its laps overlaid, its best lap or any one lap; with several runs, all laps or the best lap of each. Time and distance count from the start of the run, or of the lap when laps are shown. Dashed lines = lap cuts (grey = mis-cut). **Start** sets where time and distance count from for whole runs: the run's start (crop the run to move it) or reaching a speed you type; runs that never reach it are left out. **Probe** reads every curve at chosen points of the x axis (see *Probes* below). **Max/min** marks the highest and/or lowest point of each line (see *Max / min* below). Closing a plot tab discards it |

**Choosing tabs.** *Overview & runs*, *Processing* (see [Processing](#processing)) and *Log* are always open. Open the rest from the
**+** tab; close one with its ✕ (closed views keep their settings). The
open tabs are remembered for the next start, and stored with the log by **Save** /
**Save as…**; a log with none stored uses the tabs already open. **Export** saves the
plots on the open tabs; the Excel file always has every table.

**Probes** (plot tabs, with time, distance or a speed on the x axis). Tick **Probe**, then
click the plot to add a probe, drag it to move it and right-click it to remove it, or type
positions such as `25, 50, 75`; **Clear** removes them all. A table under the plot gives,
for each run or lap, the time and distance there, the gap to the one chosen in **Gaps to**,
and every ticked channel. For acceleration runs: crop each to its launch, select them in
the tree, choose *Runs selected in the tree now* under **Run**, and distance as the x axis.
- Values are read from the full 100 Hz data, interpolated between samples. A speed is
  read where it is *first reached*; a dash means the run never gets there.
- Times count from **Start**. If a run reaches a **Start** speed several times, the one
  that leads to the highest speed is used.
- Distance is the speed chosen in Processing integrated (wheel speed by default), so wheelspin makes
  a distance come up too early.
- Probes are kept with the plot (Save, session, next start), drawn in its PNG, and
  exported as a sheet each. While Probe is on, clicking adds a probe instead of a data tip.

**Max / min** (plot tabs). **Max/min** marks the highest and/or lowest recorded sample of
each line, with its value. With several runs or laps overlaid the values are in a table
under the plot instead, a row per run or lap.
- Only the part of the x axis on show counts, so zooming in gives the max and min of that
  part. While it is on, zooming and dragging move the x axis only.
- Nothing is filtered: a spike counts. If the max is one, zoom in past it.
- Every 100 Hz sample is used. Whole runs are drawn at 10 Hz, so a mark can sit a little
  off the line.
- It is saved with the plot and drawn in its PNG; the table is not in the Excel file.

Click any other plot point for a data tip with its details (run, lap, time, g, speed…).

## How the data is processed
**Nothing is made up.** Where a sensor recorded nothing, the app shows nothing. A straight
line joins two neighbouring readings only if they are at most 0.5 s apart (`maxGap`), to
put every channel on one timebase. A longer gap stays empty in every plot, table and
result, and is not filled from another sensor. What can't be known because of a gap is
empty too: distance from the gap on, the radius, and a corner pass that runs into the gap
is left out. A lap with speed or gyro missing can't be checked, so it isn't counted as
valid. The Log tab says what was missing.

1. **Read** only GNSS speed + UTC (0xD2/0xD3), accel (0xD4), gyro (0xD5), motor RPM
   (0x1B0/0x1B1), plus, if logged, GNSS position (0xD1; Overview map, Track map, lap
   line) and throttle, brake and steering (0x1B9; plots only, no result uses them:
   0-100 % pedals, steering in % of full lock, + = right), and GNSS satellites, accuracy
   and PDOP (0xD3; plots only, each value held until the next, 0.6 s later;
   accuracy is the receiver's own estimate (`hAcc`), and it is not confirmed whether it is
   horizontal or height: the CSG10 user guide says height, u-blox uses the name for
   horizontal. No confidence level is given, so use it to compare runs, not as the size
   of the error on the map). Accelerometer and gyro samples that
   are all zero (logger drop-outs, not readings) and duplicate timestamps are removed; everything else
   is interpolated linearly (never across more than 0.5 s) onto the 100 Hz accelerometer timebase. Units are detected:
   accel m/s² or g, GNSS speed mm/s or m/s (setting *GNSS speed to m/s* overrides),
   latitude/longitude in degrees or 1e-7 degrees; gyro must be °/s. GNSS position becomes
   metres east/north of the log's median position, with no fix (0, 0) removed and gaps of
   more than 0.5 s left empty.
2. **Clean GNSS speed:** samples > 4 m/s from a 4 s median are removed (not replaced), and so is
   the 0 the receiver sends before its first fix; 0.5 s median filter.
3. **Level the IMU:** while parked (GNSS speed < 0.1 m/s and gyro < 3 °/s), the
   accelerometer reads gravity, which defines "up"; the mean gyro reading is the bias.
   The gyro's zero about "up" drifts with temperature, so it is re-measured every minute
   from the parked time within ±30 min (*Correct gyro drift* in Processing). Vertical g is the reading along "up" as it is:
   gravity included (1 g parked), no smoothing or roll/pitch correction, plots only. Yaw rate = gyro about "up". The lateral axis
   is fitted to speed × yaw rate, so any mounting orientation works.
4. **Speed** = rear wheel speed (mean of the two motor RPMs ÷ gearbox ratio × wheel radius). You type
   both in [Vehicle](#vehicle). The radius is never worked out from the data: without one, GNSS speed is used and inverter speed stays empty. GNSS speed under-reads
   in tight hairpins. *Wheel or GNSS speed* in Processing can use GNSS speed instead.
   Where motor RPM is missing, wheel speed is empty. Only if GNSS measured the car standing
   (< 1 m/s) is the analysis speed taken as that, so a stop with the inverters off doesn't
   lose the lap's distance.
5. **Roll/pitch correction** (a complementary filter on the gravity direction, aided by
   the known cornering/braking acceleration) removes gravity leaking into g from body
   roll and parking slopes. Optional. Where wheel speed is missing the filter is aided by
   GNSS speed; where the gyro is missing, roll, pitch and corrected g are empty. Same method and thresholds as MATLAB's
   `complementaryFilter` (agrees with it to 0.04° roll and 0.0007 g RMS on the
   Jubilee dry log) but written in plain MATLAB: ~1 s instead of ~60 s per log.
6. **Lateral/longitudinal g:** 0.3 s centred moving average (*Smooth* in Processing). *This
   is the only smoothing on g.* The same window gives the smoothed yaw rate used for
   radius, corners and the lateral axis; lap heading uses the unsmoothed yaw rate. With
   the *IMU position* typed in [Vehicle](#vehicle) (all 0 by default), accelerations are moved
   from the IMU to the centre of gravity.
7. **Radius** = speed ÷ smoothed yaw rate, kept only where yaw > 8 °/s, speed > 2 m/s,
   R < 60 m.

   Steps 1-7 are the slow half of the analysis (`imuPrepare`); their result is cached
   (see *Opening speed*). Steps 8-11 (`imuSegment`) are re-run after every edit.
8. **Runs:** a new log starts as one run per stretch the logger was recording
   (a gap of more than 5 s = logger off), trimmed to where GNSS speed > 1 m/s;
   stretches where the car never moves are left out. Nothing is split at stops
   automatically: crop and split by hand in the Overview & runs tab.
9. **Laps:** every 360° of integrated gyro heading, cut mid-hairpin. A cropped run keeps the cut position it had before the crop. A **skidpad** run (at least 1.5 circles without a break, both left and right) is cut differently: every full circle is a lap and the driving in between is in none; "Cut by" in the Lap times table says left or right. This comes before the lap line, if there is one. The first and last circle of a set include some of the driving in and out, so they often don't close and are flagged as mis-cut: compare the valid ones. Each lap is
   redrawn from speed + heading; if it doesn't close within the larger of 5 m and 4 %
   of the lap length it's flagged *mis-cut*.
   With a **lap line** (needs GNSS position, 0xD1): a lap starts each time the car
   crosses the line in the run's main direction (crossing time interpolated between
   fixes; crossings < 4 s apart ignored). Draw it right across the track; the leg
   driven the other way is ignored. A lap is flagged *mis-cut* if it's more than 10 %
   off the run's median lap length (missed crossing, pit lane, off); with fewer than 3
   laps in the run there is no median to go by, so they must close on themselves instead. Each run has its
   own lap line (or none); a run that doesn't cross its line at least twice keeps its
   gyro laps (the Log tab names it). A splits file or session saved before lap lines
   were per run had one line for the whole log: it goes to the runs that cross it, and
   no others.
10. **Corners:** yaw > 12 °/s one way for ≥ 0.5 s reaching ≥ 0.3 g. Apex = smallest
    radius. Named T1… from the run's best valid lap, matched by distance round the lap.
    Laps cut from the gyro start at a slowly moving point of the track, so each is first
    lined up with the best lap by its corners; if it doesn't clearly fit one way, its
    corners stay unnamed ("-") rather than guessed. Names never change a measured value.
    A pass that runs into missing data is left out.
    A run with no valid lap is named by place instead: passes turning the same way
    with apexes within 6 m (GNSS) are one corner, numbered in the order first reached.
11. **Plots:** overview and g-g/roll at 10 Hz; g-vs-radius shows up to 3,000 samples
    but the envelope (95th percentile per log-spaced radius band) uses all; track map
    drawn from GNSS position (dead reckoning only for a log without GNSS position).

All thresholds are editable in **Processing** (steps 1-7 above) and **Settings** (corners and laps); the defaults match the August report.

A session saved by a version before this rule still holds the values that version filled in:
the app says so when it opens. Press Analyse (the MF4 is needed) to leave the gaps empty.

**What is changed, and what is not.** All of the above happens in memory each time a
log is analysed: the MF4 itself is never changed. Left exactly as logged (only put on
the 100 Hz timebase, gaps left empty): wheel speed, the unsmoothed yaw rate, vertical g, GNSS position
and driver inputs. Written to disk only when you ask:

| Action | Writes |
|---|---|
| **Save** (MF4 open) | `<log>.splits.json` next to the log: run times, names, groups, each run's lap line, lap starts, hand lap times, the open tabs, the vehicle values and the clock offset |
| **Save** (session open), **Save as → Session** | `.imusession`: the above plus settings, channel mapping and the analysed data |
| **Save as → Cropped MF4** | a new MF4 with only the runs (data copied as logged) and its own `.splits.json` |
| **Export…** | PNGs of the plots on the open tabs (with the Track map tab open, each run whole and its best lap) and the results spreadsheet |
| (automatic) | the prepared-data cache in `%LOCALAPPDATA%\IMUAnalyser\cache`, and remembered tabs, panel sizes, and the gearbox ratio and IMU position typed last (MATLAB preferences) |

## Processing
The **Processing** tab lists the steps that turn the logged signals into g, speed and radius, what each did to
this log, and the settings of those that have one. Click a step to see its signal before (grey) and after
(blue) on the run picked in the session tree (the first, if several are selected). **Show** picks the signal
where a step changes more than one. Scroll to zoom, drag to move; the zoom stays while you change a setting.

A new setting is only tried out on the graph until you press **Analyse**, which uses it on the whole log.
The graph works out that one step again and leaves the steps before it as analysed. Smoothing also affects the roll/pitch
correction a little, so its preview is close, not exact. Gyro drift shows only after Analyse.

| Step | Default | Used for |
|---|---|---|
| 1 Clean GNSS speed | always on | GNSS speed, finding when the car is parked. To compare on a plot tab: channel *GNSS speed (as logged)* |
| 2 Level the IMU | always on | Every g value and yaw rate |
| 3 Correct gyro drift | 30 min (0 = off) | Yaw rate, so radius and where gyro laps are cut. Its graph is the error found, in °/s |
| 4 Wheel or GNSS speed | wheel | Radius, apex speed, lap length, dead reckoning. Not lap time |
| 5 Correct body roll | corrected (or static levelling only) | Lateral and longitudinal g |
| 6 Smooth | 0.3 s (0 = off) | Lateral and longitudinal g, and the yaw rate used for corners and radius |
| 7 Limit corner radius | 8 °/s, 2 m/s, 60 m | Where a radius is kept: lowest yaw rate, lowest speed, largest radius |

**Reset steps** puts these defaults back.

## Settings
**Settings…** opens them; changing one and pressing **Analyse** re-analyses the log.
The defaults match the August 2025 report.

| Setting | Default | Used for |
|---|---|---|
| Yaw rate that defines a corner / Min corner duration / Min corner peak lateral g | 12 °/s / 0.5 s / 0.3 g | Corner detection |
| Hairpin radius from / to | 3 / 5 m | Hairpins highlighted on Apex speed |
| Lap must close within (at least / % of lap length) | 5 m / 4 % | Mis-cut gyro laps |
| Lap line laps: length within (% of median) / Lap line: shortest lap | 10 % / 4 s | Mis-cut lap-line laps; crossings closer together are ignored |
| Skidpad: yaw rate that counts as circling / circles in a row, each way | 15 °/s / 1.5 | Skidpad detection |
| Corner match tolerance (fraction of lap) | 0.08 | Naming corners on each lap |
| GNSS speed to m/s | NaN (auto) | GNSS speed units |
| Clock offset from UTC | 0 h (1 in BST) | Times of day. Kept with each log |

## Vehicle
**Vehicle…** holds measurements of the car that the log can't tell. It opens by itself the first time you
analyse a log that has none saved, and **Save** keeps them with that log.

| Value | Starts as | Used for |
|---|---|---|
| Wheel radius, with tyre | blank | Wheel speed. Axle centre to the ground, car on its wheels. Blank (or Cancel) = GNSS speed is used, inverter speed stays empty |
| Gearbox ratio (motor:wheel) | the last one typed, or 14 | Wheel speed from motor RPM |
| IMU position ahead of / left of / above CoG | the last ones typed, or 0 | Moving accelerations to the CoG (all 0 = off) |

One set of values per log, for all its runs. To add one, see `vehicleItems.m`.

## Validation
| Check | Result |
|---|---|
| Lateral g vs speed × yaw (independent sensors) | r = 0.98–0.99 (August report: 0.97) |
| 2025 lap times vs the report's hand timings | Sprint 15.1/15.4/14.6/12.8/12.4 s vs 15.01/15.54/14.77/12.70/12.87 s; skidpad and endurance also match |
| Laps closing on themselves | 171 of 185 within 5 m (typically 1–2 m) |
| IMU mounting found from data (2025) | ≈19°, vs 18.6° measured in the August report |
| 2025 combined MF4 | Identical to the source data; all 12.2 M undecoded frames kept |
| Regression test | `runtests('IMUAnalyserTest')` from this folder (1-3 minutes): opens the Bicester, dry and wet logs and checks runs, laps, corner passes, best lap, grip ceiling and roll gradient are unchanged. Also checks start speeds and probes on made-up data with known answers. Run it after changing any calculation |
| Smoke test | `tests/smokeTest` (about 2.5 minutes; 4 with the cropped MF4): clicks through every Overview & runs tool, Save, Save as session and Export (the slow Save as cropped MF4 too with `smokeTest([], [], true)`) on a copy of the Bicester log and keeps everything written. Run it on two versions and `compareSmoke` says what changed; `help smokeTest` shows how |
| Code | Code Analyzer clean; `IMUAnalyser.m` (window and callbacks, in numbered parts listed in its header) + `private/` (analysis, tables, plots, file reading and writing, helpers: one function per file) |

## Assumptions and limitations
- Needs a **decoded** MF4, one file per session. Gyro in **°/s** (not checked).
- IMU rigidly mounted; car **parked on level ground** defines "up".
- Speed = rear wheel speed: wrong during wheelspin or lock-up.
- Radius = speed ÷ yaw rate assumes no rapid change in sideslip (transients and oversteer are less accurate).
- Grip envelope = grip the car *demonstrated*, not its maximum.
- Laps need a closed loop driven one way (a figure-of-eight skidpad nets 0°).
- Corner names are per run. Times are UTC unless you set the offset.
- **Roll is indicative** (~1° zero uncertainty; inconsistent on 2025 data); pitch isn't reported.
- **Not provided:** body slip (IMU-only estimate unreliable) or IMU + GNSS fusion
  (GNSS too inaccurate on these tests).

## How the code fits together (for developers)
Start with the header comment of `IMUAnalyser.m`: it lists the sections and the
data flow. This section follows two things a user does through the code, then
lists the rules that keep the app's state consistent. Line numbers change, so
search for the function names.

**The pieces.** `IMUAnalyser.m` builds the window (section 2) and holds every
callback as a nested function (section 3, in numbered parts 3.1-3.20), so they all
share its variables. Everything else is in `private/`, one function per file, with
no UI code in the analysis. The analysis runs in two halves:
- `imuPrepare` (slow, seconds to a minute): reads nothing itself; it takes the raw
  signals and levels the IMU, works out speed, lateral g, radius and position.
  Its output `S.prep` is the same for the same log, channel mapping and settings,
  so it is cached (`prepCacheLoad` / `prepCacheSave`).
- `imuSegment` (fast, well under a second): cuts `S.prep` into runs, laps and
  corners for the runs in `S.seg`. It is re-run after every edit. The fields of
  its output `S.res` are listed at the end of `imuSegment.m`.

**Opening a log** (part 3.1, then 3.4):
1. `loadFile(f)` opens an `mdfDatastore`, reads `<log>.splits.json` into `S.seg`
   (`loadSplits`) and clears the screen (`resetForNewFile`).
2. `detectGroups` finds which channel group holds each role in `ROLES` (by CAN ID)
   and fills the Channel mapping table (cached too: reading every group is slow).
3. If every required channel was found, `onAnalyse` runs: it reads the settings
   and the vehicle values into `P` (`getSettings`, checked by `settingsProblems`; `askVehicle` opens the
   Vehicle window first if the log has none), then either loads
   `S.prep` from the cache or reads each role with `readRole` into `sig` and calls
   `imuPrepare(sig, P)`.
4. `runSegment(selT)` calls `imuSegment(S.prep, S.seg, S.P)` to get `S.res`, copies
   the runs as they came out back into `S.seg` (trimmed, in time order), picks the
   selection, and calls `refreshAll`.
5. `refreshAll` makes `S.view` (`makeView`: `S.res` cut down to the selected runs),
   rebuilds the session tree, draws the Overview & runs tab (`drawEditor`) and marks
   every other tab stale. A stale tab is drawn by `drawTab` only when it is opened
   (`onTabChanged`), with the `plot*` and `*Table` functions in `private/`.

**Crop -> Apply** (parts 3.9 and 3.13):
1. The Crop button calls `startTool('crop')`: it fills the struct `tool` (which run,
   the range `tool.rng`, the limits it can move in), zooms the timeline and shows
   the crop row. Nothing in `S.seg` changes yet.
2. Mouse events come in through the window's `onMouseDown/Move/Up` (part 3.19),
   which pass timeline and map events to `editorDown`, `editorMove` and `editorUp`.
   They move an end of `tool.rng` and redraw only the preview (`drawToolOverlay`,
   `updateToolInfo`). Esc or Cancel calls `endTool`, which throws the preview away.
3. Apply calls `applyTool`: it checks the range, then calls **`remember('Crop')`**
   (keeps the old `S.seg` for Undo), changes `S.seg.runs` (and `S.seg.lapStarts`, so
   laps stay cut where they were), closes the tool with `endTool('', false)` and
   calls `commitEdit(true, rng)`.
4. `commitEdit` sorts and renames the runs (`tidyRuns`), calls `runSegment` (step 4
   above, which redraws everything) and marks the log unsaved (`setDirty(true)`).
   Save (`onSave`) writes `S.seg` to `<log>.splits.json` with `writeSplitsFile`.

Split, Add run, Merge, Delete, rename and the lap line all follow steps 3-4.

**Shared state.** Each struct is created with every field commented: `S` at the end
of section 1, the others at the end of section 2.
- `S`: the log (`file`, `ds`), the analysis (`prep`, `res`, `P`), the user's edits
  (`seg`: run times, names, groups, each run's lap line, lap starts; `handKey` / `handVal`: hand
  lap times), the selection (`sel`, `selGroup`), the cut-down `view` and which tabs
  are `stale`.
- `tool`: the open run tool and its preview. `tlState` / `mapState`: what is drawn
  on the Overview timeline and GNSS map. `lineDraw`: drawing the lap line.
  `editHist`: the Undo and Redo lists.

**Rules that keep it consistent.**
- Only `S.seg` (and the hand times) are the user's edits. `S.res` and `S.view` are
  always worked out from it: change `S.seg`, then call `commitEdit` (or
  `runSegment`), never edit `S.res` directly. The one exception is `renameRun`,
  which changes a name in both to avoid re-running the analysis.
- Call `remember('<what>')` just before changing `S.seg` or the hand times, so Undo
  works. Call it after the checks that can still cancel the edit.
- After an edit, mark the log unsaved with `setDirty(true)` (`commitEdit` does).
- A tool that is open when something else happens is closed first
  (`if ~isempty(tool.kind), endTool(''); end`).
- A setting of a processing step goes in `PROCESSING` and `STEPS` (section 1), its graph in `stepSignals.m`.
- Other new thresholds go in `SETTINGS` (section 1) so they appear in the Settings
  window and reach the analysis as `P.<key>`.
