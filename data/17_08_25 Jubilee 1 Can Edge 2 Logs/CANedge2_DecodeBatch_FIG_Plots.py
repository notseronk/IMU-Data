#!/usr/bin/python

from datetime import datetime
import argparse
import pandas as pd
import os
from asammdf import MDF
import shutil
import platform
import numpy as np
import matlab.engine  # MATLAB Engine for Python
from tqdm import tqdm  # Progress Bar
import time

# Parse command line args
parser = argparse.ArgumentParser(description="Convert MF4 files from datalogger to Excel spreadsheets and MATLAB .fig plots")
parser.add_argument("input_path", help="MF4 file or folder containing MF4 files", nargs="?", type=str, default="")
parser.add_argument("dbc_filename", help="CAN database file. Default: 2025.dbc", nargs="?", type=str, default="2025.dbc")
parser.add_argument("output_folder", help="Folder where converted files will be stored", nargs="?", type=str, default="Converted")
args = parser.parse_args()

def get_creation_time(path: str) -> float:
    """Return the true file creation time across macOS, Windows, and Linux safely."""
    try:
        stat = os.stat(path)

        # macOS & Python 3.12+ Windows prefer st_birthtime
        if hasattr(stat, "st_birthtime"):
            # return stat.st_birthtime
            return stat.st_mtime

        # Linux fallback (no real creation time available)
        return stat.st_mtime

    except Exception:
        # Safe fallback if access or stat fails
        return time.time()

def plot_signals(df: pd.DataFrame, signal_groups: list, output_folder: str, eng):
    """
    Create MATLAB .fig plots for groups of signals using MATLAB Engine.

    Parameters
    ----------
    df : pd.DataFrame
        The dataframe containing 'time' and signal columns.
    signal_groups : list of lists
        Each inner list contains signals to plot together on one graph.
    output_folder : str
        Folder where .fig files will be saved.
    base_name : str
        Base name used for saving files.
    eng : matlab.engine.MatlabEngine
        Active MATLAB engine session.
    """
    os.makedirs(output_folder, exist_ok=True)

    for signals in signal_groups:
        valid_signals = [s for s in signals if s in df.columns]
        if not valid_signals:
            print(f"No valid signals found in {signals}, skipping.")
            continue

        time_data = matlab.double(df["time"].to_numpy().tolist())
        eng.figure(nargout=0)

        for sig in valid_signals:
            sig_data = matlab.double(df[sig].to_numpy().tolist())
            eng.plot(time_data, sig_data, nargout=0)
            eng.hold("on", nargout=0)

        eng.hold("off", nargout=0)
        eng.xlabel("Time [s]", nargout=0)
        eng.ylabel("Value", nargout=0)
        eng.title(" vs. ".join(valid_signals) + " over time", nargout=0)
        eng.legend(valid_signals, nargout=0)
        eng.grid("on", nargout=0)

        group_name = "_".join(valid_signals)
        fig_filename = f"{group_name}.fig"
        fig_path = os.path.join(output_folder, fig_filename)

        eng.savefig(fig_path, nargout=0)

def process_file(mdf_file, dbc_file, output_folder, input_base_folder, eng):
    try:
        can_data_raw = MDF(mdf_file)
        database = {"CAN": [(dbc_file, 1)]}
        can_data_physical = can_data_raw.extract_bus_logging(database_files=database)
        can_data_physical = can_data_physical.resample(raster=0.01, time_from_zero=True)
        pandas_df = can_data_physical.to_dataframe()

        # Add time column
        n_rows = len(pandas_df)
        time_values = np.round(np.arange(0, n_rows * 0.01, 0.01), 2)
        pandas_df.insert(0, "time", time_values[:n_rows])

        # Fault detection
        if pandas_df["ECUlastFaultCode"].dtype in ['int64', 'float64']:
            vcu_fault = (pandas_df["ECUlastFaultCode"] > 0).any() and (pandas_df["ECUlastFaultCode"] != 36).any()
        else:
            vcu_fault = (pandas_df["ECUlastFaultCode"].astype(str) != "FAULT_NO_FAULT").any()
        if pandas_df["AMSlastFaultCode"].dtype in ['int64', 'float64']:
            ams_fault = (pandas_df["AMSlastFaultCode"] > 0).any()
        else:
            ams_fault = (pandas_df["AMSlastFaultCode"].astype(str) != "FAULT_NO_FAULT").any()
        inverters_faulted = (pandas_df["left_statusword"] == 13).any() or (pandas_df["right_statusword"] == 13).any()
        inverters_started = (pandas_df["left_statusword"] == 8).any() or (pandas_df["right_statusword"] == 8).any()

        # Determine sub_folder
        if inverters_started:
            if (pandas_df["left_speedRPM"].abs() > 4000).any() or (pandas_df["right_speedRPM"].abs() > 4000).any():
                sub_folder = "High Speed Logs"
            elif (pandas_df["left_speedRPM"].abs() > 1000).any() or (pandas_df["right_speedRPM"].abs() > 1000).any():
                sub_folder = "Low Speed Logs"
            else:
                sub_folder = "Non-running Logs"
        else:
            sub_folder = "Non-running Logs"

        if inverters_faulted:
            error_tag = " - Inverter ERROR"
        elif vcu_fault and ams_fault:
            error_tag = " - VCU & AMS ERROR"
        elif vcu_fault:
            error_tag = " - VCU ERROR"
        elif ams_fault:
            error_tag = " - AMS ERROR"
        else:
            error_tag = " - No Errors"

        relative_path = os.path.relpath(mdf_file, input_base_folder)
        folder_part, filename = os.path.split(relative_path)
        original_folder = os.path.basename(folder_part) if folder_part else ""
        ctime = get_creation_time(mdf_file)
        time_str = datetime.fromtimestamp(ctime).strftime("%H_%M")
        folder_name = f"{time_str} ({original_folder}){error_tag}"

        csv_filename = os.path.splitext(filename)[0] + ".csv"
        folder_path = os.path.join(output_folder, sub_folder, folder_name)
        output_path = os.path.join(folder_path, csv_filename)

        os.makedirs(folder_path, exist_ok=True)
        pandas_df.to_csv(output_path, index=False)

        # Only generate MATLAB plots for High Speed Logs
        if sub_folder == "High Speed Logs":
            # --- VCU plots ---
            plot_signals(pandas_df, [["APP"]], folder_path, eng)
            plot_signals(pandas_df, [["left_DCLinkVoltage"]], folder_path, eng)

            # --- Compute modulation index (m) for left and right inverters ---
            if all(sig in pandas_df.columns for sig in ["left_Ud", "left_Uq", "left_DCLinkVoltage"]):
                pandas_df["left_Uq_PeakToPeak"] = pandas_df["left_Uq"] * np.sqrt(2)
                pandas_df["left_Ud_PeakToPeak"] = pandas_df["left_Ud"] * np.sqrt(2)
                Vref_left = np.sqrt(pandas_df["left_Ud_PeakToPeak"]**2 + pandas_df["left_Uq_PeakToPeak"]**2)
                Vmax_lin_left = 0.637 * pandas_df["left_DCLinkVoltage"]
                pandas_df["left_Vref"] = Vref_left
                pandas_df["left_Vmax_lin"] = Vmax_lin_left
                pandas_df["left_modulation_index"] = Vref_left / Vmax_lin_left
            else:
                print("Left inverter signals missing, skipping modulation index calculation.")

            if all(sig in pandas_df.columns for sig in ["right_Ud", "right_Uq", "right_DCLinkVoltage"]):
                pandas_df["right_Uq_PeakToPeak"] = pandas_df["right_Uq"] * np.sqrt(2)
                pandas_df["right_Ud_PeakToPeak"] = pandas_df["right_Ud"] * np.sqrt(2)
                Vref_right = np.sqrt(pandas_df["right_Ud_PeakToPeak"]**2 + pandas_df["right_Uq_PeakToPeak"]**2)
                Vmax_lin_right = 0.637 * pandas_df["right_DCLinkVoltage"]
                pandas_df["right_Vref"] = Vref_right
                pandas_df["right_Vmax_lin"] = Vmax_lin_right
                pandas_df["right_modulation_index"] = Vref_right / Vmax_lin_right
            else:
                print("Right inverter signals missing, skipping modulation index calculation.")

            # --- Plot modulation index & Vmax line ---
            # plot_signals(pandas_df, [["left_modulation_index", "right_modulation_index"]], folder_path, eng)
            # plot_signals(pandas_df, [["left_Vmax_lin", "left_Vref"]], folder_path, eng)
            # plot_signals(pandas_df, [["right_Vmax_lin", "right_Vref"]], folder_path, eng)

            # plot_signals(pandas_df, [["left_Uq", "right_Uq"]], folder_path, eng)
            # plot_signals(pandas_df, [["left_Ud", "right_Ud"]], folder_path, eng)

            # --- Left inverter plots ---
            left_plot_dir = os.path.join(folder_path, "Left_Inverter")
            plot_signals(pandas_df, [["left_Iq", "left_targetIq"]], left_plot_dir, eng)
            plot_signals(pandas_df, [["left_Id", "left_targetId"]], left_plot_dir, eng)
            plot_signals(pandas_df, [["left_Id", "left_speedRPM"]], left_plot_dir, eng)
            plot_signals(pandas_df, [["left_absPhaseCurrent", "left_torque"]], left_plot_dir, eng)
            plot_signals(pandas_df, [["left_Uq", "left_Ud"]], left_plot_dir, eng)
            plot_signals(pandas_df, [["left_motorTemp", "left_heatsinkTemp"]], left_plot_dir, eng)

            # --- Right inverter plots ---
            right_plot_dir = os.path.join(folder_path, "Right_Inverter")
            plot_signals(pandas_df, [["right_Iq", "right_targetIq"]], right_plot_dir, eng)
            plot_signals(pandas_df, [["right_Id", "right_targetId"]], right_plot_dir, eng)
            plot_signals(pandas_df, [["right_Id", "right_speedRPM"]], right_plot_dir, eng)
            plot_signals(pandas_df, [["right_absPhaseCurrent", "right_torque"]], right_plot_dir, eng)
            plot_signals(pandas_df, [["right_Uq", "right_Ud"]], right_plot_dir, eng)
            plot_signals(pandas_df, [["right_motorTemp", "right_heatsinkTemp"]], right_plot_dir, eng)

    except Exception as e:
        print(f"Error processing {mdf_file}: {e}")

def process_path(input_path, dbc_file, output_base_folder):
    """
    Decide between two folder layouts using this rule:
      - If ANY immediate child directory of input_path contains .mf4 files
        directly inside that child (non-recursive), then this is Case 2:
        treat input_path itself as the single main folder.
      - Otherwise, this is Case 1: treat each immediate child that (recursively)
        contains .mf4 files as a separate main folder.

    Outputs:
      - For each main folder (name -> path) create output_base_folder/<name>/...
      - Corrupted logs go inside each output_base_folder/<name>/Corrupted Logs
    """
    if not os.path.exists(input_path):
        print(f"\033[91mInput path not found: {input_path}\033[0m")
        return

    os.makedirs(output_base_folder, exist_ok=True)

    # Start MATLAB engine
    eng = matlab.engine.start_matlab()

    # Find immediate child directories
    try:
        immediate_children = [
            d for d in os.listdir(input_path)
            if os.path.isdir(os.path.join(input_path, d))
        ]
    except Exception as e:
        print(f"\033[91mError listing directories in {input_path}: {e}\033[0m")
        eng.quit()
        return

    # Check rule: does ANY immediate child contain .mf4 files directly inside it?
    any_child_has_mf4_direct = False
    for child in immediate_children:
        child_path = os.path.join(input_path, child)
        try:
            # Non-recursive list of files directly inside this child folder
            for entry in os.listdir(child_path):
                entry_path = os.path.join(child_path, entry)
                if os.path.isfile(entry_path) and entry.lower().endswith(".mf4"):
                    any_child_has_mf4_direct = True
                    break
        except Exception:
            # ignore permission/listing errors for this child and continue
            continue
        if any_child_has_mf4_direct:
            break

    # Build main_folders mapping: name -> absolute path
    main_folders = {}
    if any_child_has_mf4_direct:
        # Case 2: treat input_path itself as the single main folder
        main_name = os.path.basename(os.path.normpath(input_path)) or os.path.abspath(input_path)
        main_folders[main_name] = os.path.normpath(input_path)
    else:
        # Case 1: immediate children are potential main folders; include only those
        # that contain .mf4 files somewhere under them.
        for child in immediate_children:
            child_path = os.path.join(input_path, child)
            has_mf4 = False
            for _, _, files in os.walk(child_path):
                if any(f.lower().endswith(".mf4") for f in files):
                    has_mf4 = True
                    break
            if has_mf4:
                main_folders[child] = child_path

    # If no main folders found yet, fall back: check input_path recursively for any .mf4
    if not main_folders:
        found_any = False
        for _, _, files in os.walk(input_path):
            if any(f.lower().endswith(".mf4") for f in files):
                found_any = True
                break
        if found_any:
            main_name = os.path.basename(os.path.normpath(input_path)) or os.path.abspath(input_path)
            main_folders[main_name] = os.path.normpath(input_path)
        else:
            print(f"\033[91mNo .mf4 files found under: {input_path}\033[0m")
            eng.quit()
            return

    # Build list of all .mf4 files and map them to their main folder
    all_files = []
    folder_mapping = {}
    for main_name, main_path in main_folders.items():
        for root, _, files in os.walk(main_path):
            for file in files:
                if file.lower().endswith(".mf4"):
                    full_path = os.path.join(root, file)
                    all_files.append(full_path)
                    folder_mapping[full_path] = main_name

    if not all_files:
        print(f"\033[91mNo .mf4 files discovered to process under: {input_path}\033[0m")
        eng.quit()
        return

    # Progress bar (percentage)
    for mdf_file in tqdm(
        all_files,
        desc="Processing log files",
        unit="file",
        bar_format='{l_bar}{bar} | {percentage:3.0f}%'
    ):
        main_folder = folder_mapping.get(mdf_file)
        if not main_folder:
            print(f"\033[91mSkipping unmapped file: {mdf_file}\033[0m")
            continue

        main_folder_path = main_folders[main_folder]
        output_folder = os.path.join(output_base_folder, main_folder)
        os.makedirs(output_folder, exist_ok=True)

        # Corrupted Logs folder inside this main folder's output
        error_folder = os.path.join(output_folder, "Corrupted Logs")
        os.makedirs(error_folder, exist_ok=True)

        try:
            process_file(mdf_file, dbc_file, output_folder, main_folder_path, eng)
        except Exception as e:
            print(f"\033[91mError processing {mdf_file}: {e}\033[0m")
            try:
                shutil.copy2(mdf_file, error_folder)
            except Exception as copy_err:
                print(f"\033[91mFailed to copy corrupted file {mdf_file} to {error_folder}: {copy_err}\033[0m")

    eng.quit()
    
process_path(args.input_path, args.dbc_filename, args.output_folder)