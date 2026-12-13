import glob
import os
import numpy as np
from asammdf import MDF, Signal

work_dir = os.path.dirname(os.path.abspath(__file__))

# Auto-detect the .dbc file in the same folder
dbc_files = glob.glob(os.path.join(work_dir, "*.dbc"))
if not dbc_files:
    raise FileNotFoundError("No .dbc file found in this folder.")
dbc_file = dbc_files[0]

# Find all .mf4 files recursively (excluding any already-decoded output file)
output_name = "All_Logs_Decoded.mf4"
output_path = os.path.join(work_dir, output_name)
mf4_files = sorted(
    f for f in glob.glob(os.path.join(work_dir, "**", "*.mf4"), recursive=True)
    if os.path.abspath(f) != os.path.abspath(output_path)
    and not f.lower().endswith(".bus_logging.mf4")
    and "combined" not in os.path.basename(f).lower()
)

if not mf4_files:
    raise FileNotFoundError("No .mf4 files found to decode.")

print(f"Using DBC: {os.path.basename(dbc_file)}")
print(f"Found {len(mf4_files)} MF4 files. Decoding individually...")

# Collect every unique signal across all files, preserving chronological timestamps
all_signals = {}
time_offset = 0.0

for f in mf4_files:
    try:
        with MDF(f) as raw:
            dec = raw.extract_bus_logging(database_files={"CAN": [(dbc_file, 0)]})
            if not dec.groups:
                print(f"Skipping {os.path.basename(f)} (no matching CAN signals)")
                continue

            # Find max duration in this log so the next log appends sequentially in time
            file_max_t = 0.0
            for gp_idx, group in enumerate(dec.groups):
                for ch_idx, ch in enumerate(group.channels):
                    if ch_idx == 0:  # skip master time channel
                        continue
                    sig = dec.get(group=gp_idx, index=ch_idx)
                    if len(sig.timestamps) == 0:
                        continue
                    file_max_t = max(file_max_t, float(sig.timestamps[-1]))

                    # Shift timestamps so logs concatenate sequentially without overlapping at t=0
                    shifted_t = sig.timestamps + time_offset
                    if sig.name not in all_signals:
                        all_signals[sig.name] = {
                            "timestamps": [shifted_t],
                            "samples": [sig.samples],
                            "unit": sig.unit,
                            "comment": sig.comment,
                        }
                    else:
                        all_signals[sig.name]["timestamps"].append(shifted_t)
                        all_signals[sig.name]["samples"].append(sig.samples)

            time_offset += file_max_t + 0.01  # 10 ms gap between log files

    except Exception as e:
        print(f"Skipping {os.path.basename(f)} due to error: {e}")

if not all_signals:
    raise RuntimeError("No valid decoded data found across any MF4 files.")

print(f"Building merged MF4 with {len(all_signals)} unique signals...")

out_mdf = MDF(version="4.10")
for name, data in all_signals.items():
    merged_t = np.concatenate(data["timestamps"])
    merged_s = np.concatenate(data["samples"])

    # MDF4 string signals require UTF-8 byte strings (dtype='S...'), not Unicode ('<U...')
    if merged_s.dtype.kind in ("U", "S", "O"):
        merged_s = np.char.encode(merged_s.astype(str), "utf-8")
        encoding = "utf-8"
    else:
        encoding = None

    sig = Signal(
        samples=merged_s,
        timestamps=merged_t,
        name=name,
        unit=data["unit"],
        comment=data["comment"],
        encoding=encoding,
    )
    out_mdf.append(sig, common_timebase=False)

out_mdf.save(output_path, overwrite=True)
print(f"Done! Saved to: {output_path}")