# Abaqus CAE Multi-Version Save Settings

English | [简体中文](README.md)

A launcher and file-organizing tool for Abaqus/CAE desktop on Windows. Configure the save rules once, launch CAE from the desktop shortcut created by the script, and after CAE exits and local jobs finish, the tool moves or copies the selected model and result files from the work directory into the save directory.

## Features

- One desktop entry for any number of installed Abaqus/CAE versions: it scans `PATH` and common install roots (`SIMULIA`, `Program Files\SIMULIA`, etc.), and you can also browse to `abq<version>.bat`, `abaqus.bat`, or `SMALauncher.exe`.
- Configurable work directory, save directory, file extensions (default `.cae .inp .mst .sta .odb`), and policy (Move / Copy / Off).
- Both Move and Copy write a temporary file first and verify it with SHA-256 before replacing the target or removing the work copy; identical same-name files are archived only once.
- When files share a name but differ in content, the newer version stays in the save directory and the other one is placed under a timestamped folder in `历史版本` (version history).
- Files that are in use, read-only, or accompanied by a `.lck` job lock are skipped and kept in the work directory; the tool retries on the next session exit.
- Configuration is stored in `%LOCALAPPDATA%\AbaqusSave\AbaqusSave.json`; both a settings window and CLI actions (`List` / `Show` / `Apply` / `Defaults` / `Launch`) are available.
- On the first save, a lightweight launcher is compiled locally with the built-in .NET Framework `csc.exe`; no extra runtime is required.

## Requirements

- Windows 10/11 (x64), Windows PowerShell 5.1, .NET Framework 4.x
- A working Abaqus/CAE desktop installation (tested with Abaqus/CAE 2022)

## Quick Start

1. Download `AbaqusSave-v1.0.1.zip` from [Releases](../../releases) and extract it completely, or use the three runtime files from this repository directly.
2. Double-click `修改保存设置.cmd` to open the settings window.
3. Choose the launch version, work directory, and save directory, confirm the file extensions and policy, then click Save. A desktop shortcut `Abaqus CAE <version>.lnk` is created or updated.
4. From then on, launch Abaqus/CAE from that shortcut. Save your model inside CAE as usual; after CAE exits and local jobs finish, matching files are organized into the save directory.
5. To restore the initial rules, click Restore Defaults and then Save.

See [使用说明.txt](使用说明.txt) for the full Chinese user guide.

## Settings

| Setting | Description |
| --- | --- |
| Launch version | The Abaqus command used by the desktop shortcut. Pick from the list or browse to a launcher file. All versions share the save rules below. `abaqus.bat` follows the machine default version; `abq<version>.bat` pins a version. |
| Work directory | The working directory of Abaqus and the folder scanned when organizing files. |
| Save directory | Where archived files are stored. Must differ from the work directory. |
| Extensions | Extensions to organize, separated by spaces or commas; alphanumeric, 1–24 chars, `.lck` not allowed. |
| Policy | Move (remove work copy after verification) / Copy (keep both) / Off (only set the working directory). |

Initial defaults: work directory `D:\abaqus day`, save directory `D:\abaqus component`, extensions `.cae .inp .mst .sta .odb`, policy Move. Without a `D:` drive the defaults live under Documents.

## Command Line

Run from PowerShell in the extracted folder (adjust example paths to your installation):

```powershell
.\修改保存设置.cmd -Action List
.\修改保存设置.cmd -Action Show
.\修改保存设置.cmd -Action Apply -Mode Copy
.\修改保存设置.cmd -Action Apply -Launcher "D:\SIMULIA\Commands\abq2022.bat" -WorkDir "D:\abaqus day" -SaveDir "D:\abaqus component" -Extensions ".cae .inp .mst .sta .odb" -Mode Move
.\修改保存设置.cmd -Action Launch -Launcher "D:\SIMULIA\Commands\abq2024.bat"
.\修改保存设置.cmd -Action Defaults
```

`Launch` starts CAE once with another version using the same save rules without changing the desktop shortcut's default version. Save the settings once in the settings window before using it.

## File Handling Rules

- Organizing starts only after the CAE process exits and no local Abaqus solver/pre-post processes (`ABQcaeG`, `standard`, `explicit`, `pre`, etc.) are running. Each file is written to a temporary file inside the save directory, flushed, and verified with SHA-256 before replacing, moving, or removing anything.
- Only files in the first level of the work directory whose extension matches are processed, including files that already existed before the session; subfolders are ignored.
- Identical same-name files are archived once. Different content: the newer version stays in the save directory and the other goes to `历史版本\<timestamp-rand>\` (version history). Empty files never replace existing ones. History and backups are never cleaned automatically.
- Files that are in use, read-only, under a linked path, or have a same-name `.lck` lock stay in the work directory and are reported in a dialog on exit. Clear the blockage, then launch and exit once more with the same settings to retry.
- Changing directories does not migrate files from old directories. After a Move, open models/results from the save directory; old recent-file paths may no longer work.
- Configuration and launcher live in `%LOCALAPPDATA%\AbaqusSave`: `AbaqusSave.json` (current), `AbaqusSave.json.bak` (previous), `AbaqusSave.exe` (generated launcher).

### Re-editing Saved Files

When an archived model needs further changes and a new run, follow this flow:

| Step | What you do | What the script does |
| --- | --- | --- |
| Open and edit the model | Launch CAE from the desktop shortcut, open the `.cae` in the save directory (e.g. `D:\abaqus component\model.cae`), edit it, and press Ctrl+S | Saves in place. The script scans only the work directory, so files in the save directory are not organized and the previous `.cae` is not backed up |
| Resubmit the job | Submit the job in CAE; job files are generated in the work directory by default (e.g. `D:\abaqus day`) | Organizing starts after CAE exits and local jobs finish |
| Auto-organize on exit | Files matching the configured extensions such as `.inp`, `.mst`, `.sta`, `.odb` | New files go into the save directory; an older same-name file is first moved to `历史版本` (version history) before the new one is placed |
| | Files not in the extension list such as `.msg`, `.dat`, `.log` | Stay in the work directory and are not archived |

Notes:

- A `.cae` edited and saved directly in the save directory is updated in place; the previous model is not backed up automatically. Copy it manually before editing if you need the old version.
- If you edit the model but do not resubmit the job, the old `.odb` in the save directory remains the result of the previous run and does not change with the `.cae`.
- Resubmitting under the same job name moves each older result into version history in turn. Version history is never cleaned automatically — maintain it manually.
- If the new file is byte-identical (same SHA-256) to the existing same-name file, only one copy is kept in the save directory and no history entry is created.

## Limitations and Scope

### Platform and Versions

- Windows x64 desktop Abaqus/CAE only; requires Windows PowerShell 5.1 and .NET Framework 4.x. Linux, macOS, and command-line-only Abaqus are not supported.
- Tested only with Abaqus/CAE 2022. Launching, window detection (process names, WMI parent chain, window title prefix `Abaqus/CAE`), and solver waiting rely on names observed on that version; other versions are not fully verified.
- Switching versions only changes the launch command; it never converts model or result file formats. All versions share one work directory, save directory, extension list, and policy — use distinct job names for different projects, or same-name results will keep landing in version history.
- The settings window and messages are Simplified Chinese only; there is no English UI yet.
- Special case for 2022: when the chosen command is `abq2022.bat`, `AbaqusToolbar2022.py` exists next to it, and the bat points to the local `EstProducts\2022\...\SMALauncher.exe`, the tool starts that native `SMALauncher.exe` directly and sets `CAE_780M_FAST_VIEW=1` (a startup optimization for specific integrated graphics and toolbar setup). Other versions or machines without the helper do not enable it. Passing `--software` to `%LOCALAPPDATA%\AbaqusSave\AbaqusSave.exe` forces software rendering for a session.

### Launch Entry

- Auto-organizing only triggers when CAE is started from the desktop shortcut created/updated by the settings script (target: `%LOCALAPPDATA%\AbaqusSave\AbaqusSave.exe`). Start-menu entries, other shortcuts, double-clicking a `.cae` file, or CLI launches will not trigger it.
- Only one desktop shortcut is managed (identified by target path and reused/renamed). Switching the launch version renames that shortcut instead of keeping one entry per version; use `-Action Launch -Launcher ...` for a one-off launch with another version.
- Requires the chosen command to accept the `cae` argument and block until CAE exits. Remote computing, queue/submission scripts, and custom asynchronous launchers do not block locally, so organizing may start while a remote job is still writing. Use Copy or Off in that case.
- The launcher waits up to 120 seconds to find the `ABQcaeG` process spawned by this launch and its main window, and maximizes the window if it is not already maximized. If the `Abaqus/CAE` window title or process chain differs, detection may fail (organizing still runs after the launcher process exits).
- If an unrelated shortcut with the same name already exists on the desktop, the tool falls back to `Abaqus CAE - 通用.lnk`; if that also exists it reports an error. A pre-existing shortcut is backed up as `original.lnk.bak` before the first change.

### File Scope and Timing

- It does not save for you: only files already on disk are organized; unsaved work is never saved and saves during a running session are not monitored.
- Only files in the **first level** of the work directory with matching extensions are handled; subfolders are not searched, and files opened directly from other folders and saved in place are out of scope. Use a dedicated work directory.
- Every session exit scans all matching files in the work directory, including those present before the session started (the Move policy shows a one-time confirmation when saving a new work directory that already contains matching files).
- After CAE exits, the tool waits until no process named `ABQcaeK`, `ABQcaeG`, `standard`, `explicit`, `explicit_dp`, `pre`, `ABQjob`, `ABQLauncher`, `ABQcaeS`, `ABQstd`, `ABQexp`, or `ABQexp_dp` exists on the machine. This is a global name check: other Abaqus jobs (including other sessions) delay organizing, while remote/queue jobs are not waited for.
- Organizing is retried up to 3 times after exit; files still failing are listed in a dialog and kept in the work directory. The dialog must be closed manually.

### Archive Semantics and Resource Use

- Deduplication and conflicts are keyed by file name only. Identical same-name files merge. For differing content, `LastWriteTimeUtc` decides which is newer; on a tie the work-directory file wins (the old target moves into version history). Empty files never overwrite existing files.
- Existing files in the save directory and version history are never cleaned or compacted automatically; disk usage grows over time and needs manual maintenance.
- Each file is fully written to a temporary file and verified with SHA-256 at least once; large `.odb` files noticeably extend the post-exit organizing time and need enough temporary space on the save-directory volume.

### Paths, Configuration, and Recovery

- Local drive paths only (e.g. `D:\...`). UNC/network paths, drive roots, and directories with junctions/symlinks in their path are rejected; work and save directories must differ.
- Changing directories does not move files from the old directory; after a Move, old paths and recent-file entries become invalid.
- Errors never trigger automatic cleanup or history recovery. There is no uninstaller: remove the desktop shortcut and `%LOCALAPPDATA%\AbaqusSave` manually.
- The first save requires `%WINDIR%\Microsoft.NET\Framework64\v4.0.30319\csc.exe` (or the 32-bit path) to compile `AbaqusSave.exe` locally. The compiled launcher is unsigned, so some security software may flag it. The same C# source is embedded in the PS1; there is no separate prebuilt executable in this repository.
- If files downloaded from a browser carry the "from the Internet" mark, the process-level `RemoteSigned` policy rejects the unsigned `AbaqusSave.ps1`; unblock it via file Properties or `Unblock-File` before running.
- No auto-update and no log file; errors are reported only through message boxes or console output. Remote/queue job status is not tracked.

## Repository Contents

| File | Description |
| --- | --- |
| `AbaqusSave.ps1` | Main script: settings window, config validation, launcher compilation, and launch entry. |
| `修改保存设置.cmd` | Double-click entry that invokes `AbaqusSave.ps1` with Windows PowerShell 5.1. |
| `使用说明.txt` | Chinese user guide. |
| `README.md` / `README_EN.md` | Project documentation (Chinese / English). |
| `LICENSE` | MIT license. |

## License

[MIT](LICENSE)
