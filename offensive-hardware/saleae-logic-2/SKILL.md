---
name: saleae-logic-2
description: "Saleae Logic 2 capture and export workflow: `.sal` traces, raw CSV export, analyzer-table export, and automation API control."
compatibility: "Windows, macOS, Linux; Saleae Logic 2 application; optional Python automation API."
metadata:
  author: AeonDave
  version: "1.0"
---

# Saleae Logic 2

Use this when hardware traces need to become something analyzable instead of just pretty waveforms.

## When to use Saleae Logic 2

Use Saleae Logic 2 when you need to:

- open `.sal` captures and inspect digital or analog traces
- export raw signal data to CSV or binary
- export analyzer tables such as UART, I2C, SPI, CAN, or protocol decodes
- automate record, load, analyze, save, or export workflows from Python

## Manual Export Workflow

### Data table export

In Logic 2, use the three-dot menu next to **Data** and choose **Export Table**.

### Raw data export

Use **Options** in the lower-right corner, then **Export Raw Data**.
Choose channels, time range, format, and destination.

### Analyzer export

Use the three-dot menu next to a specific analyzer and choose **Export to TXT/CSV**.

## Automation API Workflow

```python
from pathlib import Path

from saleae import automation

trace = Path("trace.sal").resolve(strict=True)
output = Path("export_dir").resolve()
output.mkdir(exist_ok=True)
with automation.Manager.connect() as manager:
    capture = manager.load_capture(str(trace))
    try:
        capture.export_raw_data_csv(str(output))
    finally:
        capture.close()
```

Key automation capabilities include:

- `Manager.connect()` or `Manager.launch()`
- `load_capture()` for existing `.sal` files
- `export_raw_data_csv()` and `export_data_table()`
- `save_capture()` for `.sal` output

## Practical Notes

- Digital CSV records state changes, so row counts cannot recover the sampling rate. A trailing row can mark the capture boundary. In exports using the updated format, `X` marks unavailable data. Count an edge only between known states within a continuous capture interval. [CSV formats](https://www.saleae.com/support/logic-software/saving-and-exporting-data/binary-and-csv-export-formats-2025-update)
- Some analyzers cannot use native per-analyzer export in Logic 2; exporting through the data table is the supported fallback.
- The automation API is ideal when the end goal is CSV, scripting, or batch protocol parsing.

## Caveats

- For `Manager.connect()`, enable the automation server in Logic 2. `Manager.launch()` enables it for the instance it starts. [Automation setup](https://docs.saleae.com/automation/guides/logic2-gui)
- Exported CSV is not identical to every original waveform detail unless you choose the right channels and ranges.
- Some workflows still require manual analyzer setup before export choices become meaningful.

## Resources

[Logic 2 export controls](https://www.saleae.com/support/logic-software/saving-and-exporting-data/exporting-data) · [Capture API](https://docs.saleae.com/automation/api/automation/Capture)
