# IMU Data: Formula Student cornering analysis

Analysis of the car's CANedge logs (Cosworth CSG10 IMU/GNSS on CAN2, inverters on
CAN1) for cornering: lateral g, corner radius, apex speed, laps, runs, g-g and body
roll. Written in MATLAB.

## IMU Analyser
The main thing in this repository is **IMUAnalyser**, a MATLAB app that opens a
decoded MF4 log and analyses it: cut the session into runs, laps and corners, compare
runs, draw your own plots, and export the results to Excel.

- Needs MATLAB with the **Vehicle Network Toolbox**.
- Run `IMUAnalyser` from the `IMUAnalyser` folder (or `IMUAnalyser('<log>.mf4')`).
- **[IMUAnalyser/README.md](IMUAnalyser/README.md)** is the full guide: how to use
  it, how the data is processed, validation, limitations, and how the code fits
  together.

## What's here
| Folder / file | Contents |
|---|---|
| `IMUAnalyser/` | The app (`IMUAnalyser.m`, one function per file in `private/`), its regression test and smoke test |
| `data/DBC/` | DBC files, including `CosworthCSG10.dbc` for the IMU/GNSS |
| `data/*/` | Saved runs and lap lines (`<log>.splits.json`) and analysis scripts for the test days. The MF4 logs themselves are not in the repository (too large) |
| `Reports/` | Write-up of the Jubilee car park cornering analysis |
| `CAN decoding script (individual).m` | Standalone script that decodes a folder of raw MF4 files to `.mat` with a DBC (not part of the app) |

## Tests
From the `IMUAnalyser` folder: `runtests('IMUAnalyserTest')` checks the analysis
results on the test logs (needs the logs in `data/`), and `tests/smokeTest` clicks
through the app; see the guide for details.
