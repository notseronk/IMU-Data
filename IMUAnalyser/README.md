# Jubilee IMU Cornering Analyzer

MATLAB app that analyses cornering from the car's CANedge logs: lateral g,
corner radius, apex speed, laps, runs, g-g and body roll.

## Requirements and start-up
- MATLAB **Vehicle Network Toolbox** (reads the MF4). Nothing else: roll/pitch
  correction is built in (the Navigation Toolbox is no longer needed).
- Keep `IMUAnalyser.m` and the `private` folder next to it together; run `IMUAnalyser`.
- For summer tests set **Clock offset from UTC = 1**, then **Analyse**.

**Opening speed.** The first time a log is opened (or re-analysed with new settings)
its channels are read and prepared, then kept in a cache on this computer
(`%LOCALAPPDATA%\IMUAnalyser\cache`, not in OneDrive; ~60 MB per log, kept under
2 GB, oldest dropped first). Opening it again with the same settings skips that work.
A changed log, channel mapping or setting is prepared afresh automatically.
**Settings → Clear cache** empties it.

## Using it
**Left panel** (laid out like MATLAB's Tire Manager): the file, then the
**session tree**: the log and its runs. Select one run, several (Ctrl/Shift-click),
a split group, or the log itself (whole session); **every tab shows only what is
selected**. Below it: **Analyse**, **Settings…** (channel mapping found by CAN ID,
speed source, lateral-g method, thresholds), **Pop out plot**, **Export…** (all plots
as PNG + one Excel file, for the current selection). Grey bars can be dragged to
resize panels.

**Open… / Save / Save as…** (next to the file name):
- **Open…** takes an MF4 log or a saved `.imusession`.
- Edits aren't saved until you press **Save** (Ctrl+S); the title bar shows `*` until
  then, and closing or opening another file asks first. For an MF4, Save writes
  `<log>.splits.json` next to it, which is loaded with the log next time.
- **Save as…** lets you pick the format:
  - **Session** (`.imusession`, ~50 MB for an 80-min log): runs, splits, names,
    lap line, hand times, settings *and* the analysed data. Reopens in a few seconds
    exactly as you left it, even without the MF4 (only needed to re-analyse).
  - **Cropped MF4, analyser channels only**: just the runs (plus a minute of
    parked time either side) of the 7 channel groups the app reads, with their own
    `.splits.json`. About 10 s to write, ~20 MB.
  - **Cropped MF4, all channel groups**: the same with every channel group, for
    other tools; takes a few minutes.
  Opening a cropped MF4 re-analyses it, so a few numbers can differ very slightly
  from the full log (levelling and calibration see less parked data). If only some
  runs are selected, it asks whether to include all runs or just those.

| Tab | Shows |
|---|---|
| Track map | Any run, whole (GNSS position, default) or one of its laps (wheel speed + gyro heading). **Colour by** picks what the colour shows: lateral g (absolute or signed), long g, combined g, vertical g, speed (analysis, GNSS, inverter), wheel slip (inverter − GNSS), corner radius, yaw rate, roll, pitch, throttle, brake, steering, lap number or time into run. Every apex dotted, named corners labelled (median radius · speed); untick **Turn markers** to hide both |
| Lat g vs radius | Cornering samples + 95th-percentile grip envelope |
| Apex speed | Speed at each corner's tightest point vs radius; hairpins highlighted |
| g-g & roll | Braking vs cornering g; body roll vs lateral g (roll gradient). **Compare selected runs** (default) gives each selected run its own colour and 95th-percentile outline, with its brake / accel / lateral limits in the legend; **All selected runs combined** draws them as one cloud. Selecting groups in the tree compares each group as one item (e.g. Skidpad 12psi vs 10psi, each with its LH + RH runs together); selecting a single group compares its runs. The roll plot follows the same choice: each run gets its own colour and fitted roll gradient in the legend; a run that corners only one way (e.g. a skidpad) is fitted through the roll zero from the whole log and drawn dashed. **Outlines only** hides the dots on both plots |
| Lap times | Per run; × = mis-cut lap; type hand times to compare |
| Overview & runs | Lap times or speed (GNSS, inverter or both) over the session (dropdown at the right of the tool bar; selected runs highlighted) + GNSS map, and the run tools. **Crop** / **Split** (one run) and **Add run** open a preview: drag the orange lines, click split points (right-click removes one) or split at stops longer than N s, or type times; nothing changes until **Apply** (Esc cancels). **Merge** / **Delete** act on the selection. **Undo** / **Redo** (Ctrl+Z / Ctrl+Y) step back and forward through edits to the runs, names, lap line and hand lap times (the last 50; not settings or plot tabs; opening another file clears them). **Keep original** makes a split run a group in the tree (merge the group to undo). Type a name to rename the selected run or group. **Draw lap line** on the map to cut laps at a start/finish line. Scroll on the timeline to zoom, or use the upright sliders beside the timeline and the map (up = closer); when zoomed, drag the bar under it to move along the log (**Whole log** zooms out). On the map the selected runs are coloured by speed (purple slow, yellow fast) with a green dot at the start and arrows for the direction; untick **Other runs** to hide the rest. Drag the grey bar between the timeline and the map to resize them. With **Lap times** chosen in that dropdown (the default), selected runs that have laps show as one bar per lap instead of the speed (height = lap time, orange = mis-cut, the x axis is still time) and the map shows one lap at a time, with the run's other laps faint behind it: point at a bar to see that lap. **Crop** then goes from lap to lap. On the speed view the map shows the 20 s inside the end moved last. **Trim to driving** and **Whole laps** place both ends for you. A cropped run keeps its lap cuts where they were (`lapStarts_s` in the splits file). On the speed view, **One lap at a time** (above the map, ticked by default) does the same for the selected runs' laps: point at a lap and the map shows just that lap, with a white band over it on the timeline; untick it to see the runs whole. Hover the timeline to see the car on the map; drag the map to move it, scroll to zoom, double-click to fit. A new log starts as one run per stretch the logger was recording (nothing is split at stops: use Split → "At stops longer than"); deleting `<log>.splits.json` goes back to that |
| Corners | Every corner pass in the selected runs; filter by run, corner, radius, speed, g, or tick "Valid laps only" |
| Log | Calibration and data-quality checks: **read this first** |
| Plot tabs | Your own plots, as many as you like. Start one from the **+** tab, then choose the run and x axis (time, distance or any channel) and tick one or more channels for y. Two units share one plot with left and right y axes, or pick *A panel per unit* for stacked plots that zoom together (always used for three or more units). Lines against time/distance, dots otherwise, unless you set the style. Each plot keeps the run it was made with, whatever is selected in the tree, and it is saved with the log. *Runs selected in the tree now* overlays those runs and keeps them; *Follow the session tree* makes the plot change with the selection. **Lap** shows the whole run, all its laps overlaid, its best lap or any one lap; with several runs, all laps or the best lap of each. Time and distance count from the start of the run, or of the lap when laps are shown. Dashed lines = lap cuts (grey = mis-cut). Closing a plot tab discards it |

**Choosing tabs.** *Overview & runs* and *Log* are always open. Open the rest from the
**+** tab; close one with its ✕ (closed views keep their settings). The
open tabs are remembered for the next start, and stored with the log by **Save** /
**Save as…**; a log with none stored uses the tabs already open. **Export** saves the
plots on the open tabs; the Excel file always has every table.

Click any plot point for a data tip with its details (run, lap, time, g, speed…).

## How the data is processed
1. **Read** only GNSS speed + UTC (0xD2/0xD3), accel (0xD4), gyro (0xD5), motor RPM
   (0x1B0/0x1B1), plus, if logged, throttle, brake and steering (0x1B9; plots only, no
   result uses them: 0-100 % pedals, steering in % of full lock, + = right). Remove drop-outs and duplicate timestamps; interpolate everything
   onto the 100 Hz accelerometer timebase. Auto-detect units (accel m/s² or g,
   GNSS speed mm/s or m/s; gyro must be °/s).
2. **Clean GNSS speed:** samples > 4 m/s from a 4 s median are replaced; 0.5 s median filter.
3. **Level the IMU:** while parked, the accelerometer reads gravity, which defines
   "up"; the mean gyro reading is the bias. Vertical g is the reading along "up" as it is:
   gravity included (1 g parked), no smoothing or roll/pitch correction, plots only. Yaw rate = gyro about "up". The lateral axis
   is fitted to speed × yaw rate, so any mounting orientation works.
4. **Speed** = rear wheel speed (motor RPM ÷ 14 × wheel radius, radius calibrated
   against GNSS on straights). GNSS speed under-reads in tight hairpins.
5. **Roll/pitch correction** (a complementary filter on the gravity direction, aided by
   the known cornering/braking acceleration) removes gravity leaking into g from body
   roll and parking slopes. Optional. Same method and thresholds as MATLAB's
   `complementaryFilter` (agrees with it to 0.04° roll and 0.0007 g RMS on the
   Jubilee dry log) but written in plain MATLAB: ~1 s instead of ~60 s per log.
6. **Lateral/longitudinal g:** 0.3 s moving average. *This is the only smoothing on g.*
7. **Radius** = speed ÷ yaw rate, kept only where yaw > 8 °/s, speed > 2 m/s, R < 60 m.
8. **Runs:** a new log starts as one run per stretch the logger was recording
   (a gap of more than 5 s = logger off), trimmed to where GNSS speed > 1 m/s;
   stretches where the car never moves are left out. Nothing is split at stops
   automatically: crop and split by hand in the Overview & runs tab.
9. **Laps:** every 360° of integrated gyro heading, cut mid-hairpin. A cropped run keeps the cut position it had before the crop. A **skidpad** run (at least 1.5 circles without a break, both left and right) is cut differently: every full circle is a lap and the driving in between is in none; "Cut by" in the Lap times table says left or right. This comes before the lap line, if there is one. The first and last circle of a set include some of the driving in and out, so they often don't close and are flagged as mis-cut: compare the valid ones. Each lap is
   redrawn from speed + heading; if it doesn't close within the larger of 5 m and 4 %
   of the lap length it's flagged *mis-cut*.
   With a **lap line** (needs GNSS position, 0xD1): a lap starts each time the car
   crosses the line in the run's main direction (crossing time interpolated between
   fixes; crossings < 8 s apart ignored). Draw it right across the track; the leg
   driven the other way is ignored. A lap is flagged *mis-cut* if it's more than 10 %
   off the run's median lap length (missed crossing, pit lane, off).
10. **Corners:** yaw > 12 °/s one way for ≥ 0.5 s reaching ≥ 0.3 g. Apex = smallest
    radius. Named T1… from the run's best valid lap, matched by distance round the lap.
    A run with no valid lap is named by place instead: passes turning the same way
    with apexes within 6 m (GNSS) are one corner, numbered in the order first reached.
11. **Plots:** overview and g-g/roll at 10 Hz; g-vs-radius shows up to 3,000 samples
    but the envelope (95th percentile per log-spaced radius band) uses all; track map
    drawn from GNSS position (dead reckoning only for a log without GNSS position).

All thresholds are editable in **Settings**; the defaults match the August report.

## Validation
| Check | Result |
|---|---|
| Lateral g vs speed × yaw (independent sensors) | r = 0.98–0.99 (August report: 0.97) |
| 2025 lap times vs the report's hand timings | Sprint 15.1/15.4/14.6/12.8/12.4 s vs 15.01/15.54/14.77/12.70/12.87 s; skidpad and endurance also match |
| Laps closing on themselves | 171 of 185 within 5 m (typically 1–2 m) |
| IMU mounting found from data (2025) | ≈19°, vs 18.6° measured in the August report |
| 2025 combined MF4 | Identical to the source data; all 12.2 M undecoded frames kept |
| Regression test | `runtests('IMUAnalyserTest')` from this folder (about a minute): opens the Bicester, dry and wet logs and checks runs, laps, corner passes, best lap, grip ceiling and roll gradient are unchanged. Run it after changing any calculation |
| Smoke test | `tests/smokeTest` (2-4 minutes): clicks through every Overview & runs tool, Save, Save as and Export on a copy of the Bicester log and keeps everything written. Run it on two versions and `compareSmoke` says what changed; `help smokeTest` shows how |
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
