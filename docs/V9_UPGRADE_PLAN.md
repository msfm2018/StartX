# StartX v9.0 Upgrade Plan

## Product direction

Modern Windows Dock. Preserve the existing StartX launcher, configurable nodes, side action bar, edge docking/auto-hide behavior, application launch actions, and existing configuration data while modernizing the implementation and visual experience.

## Baseline

- Repository: `msfm2018/StartX`
- Baseline ref: `v8.1`
- Baseline commit: `10ccfc0f8e4d81755e1510dca399bc3d5573d3af`
- Development branch: `v9.0-dev` (merged into `v8.1` by PR #2)
- UI framework: Delphi VCL
- Project targets: Win32 and Win64
- License: GPL-2.0
- The repository currently contains compiled binaries, generated Delphi artifacts, and machine-specific project paths.
- No automated test suite or CI workflow was found in the v8.1 source tree during the initial audit.

## Integration status

- v9.0 implementation was merged into `v8.1` through [PR #2](https://github.com/msfm2018/StartX/pull/2).
- Merge commit: `bbb82e30e433efe99b442e5f0f776a58d88b3d3c`.
- Windows file and product version metadata was updated to `9.0.0.0` in `StartX.dproj`.
- Static source review and regression-case documentation are present; Delphi compilation, Windows GUI testing, and multi-monitor/DPI runtime testing have not been performed in this environment.
- GitHub returned no CI status checks or workflow runs for the merge commit. Do not treat the merge as a verified binary release.
- Remaining platform/build, packaging, accessibility, and P1 audit items below remain release follow-up work.

## Audit findings

### Critical / correctness

1. `core/u_json.pas`: `web3d` is populated from the `debug` JSON field instead of `web3d`.
2. JSON parsing assumes required sections and keys exist. A missing or malformed setting can raise an exception; the settings loop catches exceptions broadly and silently, potentially leaving a partially loaded configuration.
3. `core/core.pas`: startup unconditionally writes the current executable into the HKCU Run key. There is no user-facing opt-in in this initialization path.
4. `core/core.pas`: initialization loads `cfg.json` without a recovery path if the file is absent or invalid.
5. `src/ApplicationMain.pas`: node image loading and node rebuilding contain broad empty exception handlers, hiding failures and making startup/rendering failures difficult to diagnose.
6. `src/InfoBarForm.pas`: the side-bar timer callback and panel creation path need lifecycle and repeated-show auditing. The current FormShow creates panels each time it is shown, while the shared panel list is not cleared there.
7. `src/ConfigurationForm.pas` / `src/ApplicationMain.pas`: configuration changes update the in-memory JSON object; `cfg.json` is written from `TForm1.FormDestroy`. This means changes are generally persisted only during orderly shutdown, and the write exception is silently swallowed. Add explicit/atomic save semantics and visible error reporting.

### Resource ownership / lifecycle

1. `third/ImgButton.pas`: image objects are created internally, but the default `FreeImage=False` means the destructor does not release them. The setters also replace owned pointers without a clear ownership contract.
2. `core/core.pas`: `object_map` stores a form created with no owner; freeing the dictionary does not free the stored form instance.
3. `core/core.pas`: global dictionaries, forms, image objects, hooks, and timers need a single explicit shutdown order.
4. `src/ApplicationMain.pas`: low-level mouse hook, WinEvent hook, CBT hook, and timers must be unregistered on every shutdown path.
5. `src/InfoBarForm.pas`: timer cleanup exists on FormClose, but creation/destruction and repeated show/close behavior need to be made deterministic.
6. `third/ImgPanel.pas`: custom painting and graphics ownership need cleanup and exception-safety review.

### Platform / build / packaging

1. `StartX.dproj` contains developer-specific absolute paths in the Win32 search path and output directory.
2. Win64 Release is configured with `requireAdministrator`; this conflicts with a lightweight Dock's normal-user experience and must be reviewed before changing. Features that truly need elevation should request it only when invoked.
3. Project version metadata remains `1.0.0.0`, not aligned with the product version.
4. Deployment metadata contains a stale `WinBarDock.exe` entry.
5. Delphi local/generated files and compiled binaries are committed in the source tree; establish a reproducible source-only build and release packaging policy.
6. Verify all required native DLLs and `Project7.dll` / `global-inject.dll` exports and architectures before changing deployment.

### UI / interaction / compatibility

1. DPI handling is split across forms and mixes scaled and unscaled measurements.
2. Multi-monitor placement uses primary-screen work-area values in several places; use monitor-aware work areas and per-monitor DPI.
3. The side bar uses hard-coded dimensions, icon paths, and action entries; move these into a centralized model/configuration.
4. Mica/Acrylic calls use numeric attribute identifiers and incomplete fallback handling; isolate OS-version checks and use named constants where supported by the selected Delphi SDK.
5. Window style manipulation and shell launching need checked return values and pointer-size-safe APIs.
6. Accessibility is partially addressed by the opt-in Dock keyboard mode and configuration keyboard controls; screen-reader semantics, high-contrast verification, focus restoration, and reduced-animation behavior remain to be addressed.

## P1 implementation progress

### Completed in the current development branch

- Fixed the `web3d` / `debug` field mapping in `core/u_json.pas`.
- Added schema version 1 migration for legacy `cfg.json`, plus defaults for missing configuration sections and keys while retaining existing field names and value formats.
- Parse each launcher entry independently; malformed entries are skipped without aborting the remaining entries.
- Recover a malformed JSON file by preserving it as a timestamped `.corrupt-*.bak` file and starting from a default configuration. If the backup cannot be created, startup reports the failure rather than overwriting the original.
- Save through a same-directory temporary file and atomic Windows file replacement; retain the previous file as `cfg.json.bak`.
- Report configuration save failures to the user instead of silently swallowing the exception.
- Added JSON-lines logging at `log/startx.log` for config migration/recovery, malformed entries, config saves, and startup-preference errors.
- Replaced the silent exception handler in Dock node construction with a logged, propagated error and cleanup of partially created nodes; added warning logs for custom panel mouse-enter/leave failures. The logger itself deliberately suppresses its own I/O errors to avoid recursive failures.
- Apply startup-registration changes immediately to both the registry and configuration file; roll back the registry state if persistence fails.

- The file-drop launcher transaction now logs persistence failures as `dock.drop.persist` and logs a second failure during rollback as `dock.drop.rollback`; a rollback failure is surfaced with both exception messages instead of silently replacing the original context. Added DCK-060 and DCK-061.
- Extended the P1 logging pass to both settings-form launcher-add entry points. Previously the handlers displayed an error dialog but did not write a structured log entry; they now emit `ERROR / settings.launcher.add` with the exception message before showing the dialog. Added CFG-032 and CFG-033. The remaining subsystem logging audit is still in progress.

### Still pending in P1

- ~~Add schema versioning and explicit migrations.~~ Schema version 1 is now added during load; future-version files are rejected rather than silently downgraded. Further migrations remain incremental.
- ~~Add a user-facing, reversible startup-registration setting.~~ Implemented: startup registration is now opt-in from the settings form, and disabling it removes only the registry entry that points to the current executable.
- Extend structured logging to remaining subsystems and remove remaining silent exception handlers.
- Complete Delphi compiler validation and Windows runtime tests.

### Current static validation

- Added a Windows manual regression matrix in `docs/CONFIG_TEST_CASES.md` covering legacy migration, missing/corrupt files, malformed entries, atomic saves, future schema versions, and startup opt-in/rollback.
- Reviewed the repository's tracked `bin/cfg.json` legacy sample: four launcher entries and ten config fields; the current parser retains those legacy keys and reads `web3d` independently from `debug`.
- Checked the changed source files on `v9.0-dev` after committing.
- These checks are source/static checks only. No Delphi build or Windows GUI/runtime test has been run in this environment.

## P2 implementation progress

- `TImgButton` now always frees its internally allocated PNG images. Property setters copy image contents instead of replacing owned pointers; the legacy `FreeImage` property remains for DFM compatibility. Canvas locking is protected by `try/finally`.
- `TImgPanel` releases its back buffer once; mouse-enter/leave exceptions are logged.
- `TbottomForm` creates side action panels once per form instance, clears the non-owning panel list on destruction, and stops its timer during teardown. Individual panel creation failures are logged and skipped.
- The core object map is now a value-owning `TObjectDictionary`; core finalization releases settings streams before freeing the core object. `TCfgForm` releases its temporary file map and optional close button on both close and destruction paths.
- Removed the unused `global_hook` timer (1101) and the incorrect `KillTimer` call for timer 20. Mouse/WinEvent hook installation and removal failures are now logged. The native `Project7.dll` CBT hook has no confirmed unhook export in the Pascal interface; process-exit cleanup still requires Windows/native-DLL verification.
- Added `docs/CONTROL_LIFECYCLE_TESTS.md` with repeat-show, destroy/recreate, image ownership, and timer teardown test cases. Runtime verification remains pending on Windows.

## P3 implementation progress

- Added an explicit launcher-order list alongside the lookup dictionary. JSON load preserves entry order; add/remove, Dock layout, settings list, and shutdown serialization now use that order instead of relying on dictionary enumeration.
- Assigned each Dock node its configuration key and removed an unsafe rebuild path that looked up an unset key and could free an uninitialized/stale memory-stream pointer.
- Corrected launch behavior: an existing target window is brought forward without also launching another process; unavailable targets are launched. Repeated clicks are no longer blocked by a stale last-click name.
- Added a system drag threshold and explicit distinction between launcher dragging and moving the Dock from its empty background.
- Implemented actual launcher drag-and-drop reordering: drop position selects the new index, the ordered settings model and JSON object are reordered together, and `cfg.json` is saved immediately. Existing image controls are moved in the node array without destroying the active mouse-event sender; failed saves/layout updates roll back the in-memory order and log the failure.
- Added `GetWindowWorkArea` using `MonitorFromWindow` / `GetMonitorInfo`; centering, top/bottom snapping, DPI rebuilds, and side-bar layout now use the monitor containing StartX rather than the primary monitor's dimensions. The side bar tracks owner-monitor changes and dynamically reads the owner's DPI, with panel/icon dimensions recalculated from logical sizes. Mixed-DPI runtime behavior still needs Windows verification.
- Missing launcher icon assets are now logged and rendered as empty slots instead of aborting startup; failed `ShellExecute` launches are logged with their return code.
- The built-in Start item is now registered before node construction, keeping the ordered model and visual node array in sync on first launch when the legacy config has no `startx` entry.
- Added native Windows file-drop handling to the Dock. Dropped files, shortcuts, folders, and HTTP(S) targets become launcher entries with a stable path hash and the bundled generic `a.png` icon; duplicates are ignored, invalid paths are logged, and each accepted item is persisted immediately. A failed config save rolls the item back.
- Added keyboard support to the configuration window: Tab navigation is retained, Escape closes through the normal form lifecycle, and Delete removes the selected launcher only after confirmation. Deletion saves immediately; on save failure the in-memory settings/order and JSON object are restored.
- Added an explicit Edit selected / Cancel edit flow to the settings form. Editing updates only the selected launcher's target path and tooltip, keeps its icon-derived key and order stable, writes `cfg.json` immediately, and restores the settings record, JSON entry, and file-map value if saving fails. Empty target paths are rejected. Windows runtime validation remains pending.
- The settings form now releases any previous `file_map` before rebuilding it in `FormShow`, making repeated show/hide cycles safe against dictionary leaks and stale entries.
- Main Dock teardown no longer exits early when the JSON `settings` section is absent or malformed: serialization errors are logged separately, while node controls, the background image, hotkeys, and mouse/WinEvent hooks still receive cleanup. The node array/count are cleared after freeing controls.
- Main-form `FormShow` now guards mouse and WinEvent hook registration by their stored handles and records successful native CBT-hook installation, preventing duplicate hook registration on repeated Show events. The native CBT hook still has no confirmed unhook export; it is installed once and remains a Windows/native-DLL verification item.
- Launcher deletion no longer calls the resource-freeing `remove_json` helper before disk persistence. It removes the dictionary/order/JSON entries first, restores them on save failure while retaining the original image-stream pointer, and frees a memory-backed stream only after the save succeeds.
- Launcher creation from both the settings form and the existing icon-panel flow now uses one persistence helper. It validates the icon before mutation, updates the ordered model / JSON / file map / list / image cache together, saves immediately, and rolls those in-memory changes back if persistence fails. The text-icon path now keeps its UTF-8 buffers alive across the native icon-generation call.
- Added an opt-in Dock keyboard navigation mode on `Ctrl+Shift+B`. It temporarily disables click-through, activates the Dock, shows a system-highlight focus outline, supports Left/Right/Home/End and Enter/Space, and exits with Escape while restoring the position-dependent click-through state. A failed global-hotkey registration is logged without preventing normal mouse operation.
- Keyboard navigation is an initial accessibility step, not a complete accessibility implementation: screen-reader semantics, high-contrast verification, focus restoration to the previously active application, and runtime validation remain open. The Dock uses image controls, so this mode provides a separate visual focus indicator rather than native per-launcher tab stops.
- Added `docs/DOCK_INTERACTION_TESTS.md` cases DCK-026 to DCK-032 for keyboard mode, focus movement, activation, Escape exit, layout rebuild, and hotkey conflict. Added configuration keyboard/delete persistence cases CFG-012 to CFG-016; runtime validation is pending.

## v9.0 implementation roadmap

### P0 — Establish a safe baseline
- Preserve v8.1 and work only on `v9.0-dev`.
- Inventory every source unit, DFM, native DLL, exported function, and runtime asset.
- Record supported Delphi/RAD Studio versions and exact third-party dependencies.
- Establish Debug/Release Win32 and Win64 build checks.
- Add a regression checklist for existing StartX features.

### P1 — Stabilize startup and configuration
- Add typed, defaulted, validated configuration parsing.
- Add schema versioning and backward-compatible migration from existing `cfg.json`.
- Add atomic save, backup, and recovery behavior.
- Fix the `web3d` field mapping.
- Make startup registration opt-in and reversible.
- Extend structured logging across remaining subsystems and eliminate silent exception swallowing.

### P2 — Correct ownership and shutdown
- Define ownership for custom controls and image objects.
- Fix image setter/destructor semantics in `TImgButton`.
- Define ownership of forms and cached images.
- Centralize hook/timer registration and guaranteed teardown; verify the native CBT hook's unregistration contract.
- Make repeated show/hide/close operations idempotent.

### P3 — Modern Dock interaction
- Centralize Dock item/action models and asset lookup.
- Improve drag/drop add, reorder, edit, remove, and launch flows without breaking existing configuration.
- Improve hover, click, animation, tooltip, and keyboard behavior.
- Preserve current left/right/edge docking and auto-hide features.

### P4 — Windows 10/11 visual modernization
- Introduce a consistent light/dark theme and system-theme following.
- Improve rounded surfaces, shadows, icon sizing, spacing, and hover/pressed states.
- Use Mica on supported Windows 11 builds with a robust fallback.
- Respect per-monitor DPI and work areas on mixed-scale multi-monitor systems.
- Provide reduced-motion and high-contrast-safe behavior.

### P5 — Release engineering
- Remove machine-specific paths and stale deployment entries.
- Separate source, runtime dependencies, and release artifacts.
- Add version metadata and changelog discipline for v9.0.
- Add CI/static checks where a compatible Delphi compiler is available.
- Publish a reproducible portable package and upgrade notes.

## Acceptance criteria

- Existing v8.1 configuration loads without losing user-defined launch items.
- Existing core features remain available unless explicitly replaced by an equivalent or better workflow.
- Missing/corrupt configuration is recovered safely and reported clearly.
- No automatic startup registration without explicit user consent.
- No leaked custom-control image resources or orphaned hook/timer registrations in repeated lifecycle tests.
- Win32 and Win64 Debug/Release builds succeed on the documented Delphi toolchain.
- Dock placement and sizing remain correct across multiple monitors and mixed DPI.
- Windows 10 fallback and Windows 11 Mica behavior are both verified.
- Release package runs on a clean Windows machine without developer-specific paths.

## Audit status and limitations

This is an initial source-level audit of the v8.1 repository, not a completed runtime audit. The current environment can inspect and edit repository text through GitHub but does not have the Delphi compiler, Windows desktop, or the project's native DLL build toolchain. Any change requiring compilation, GUI interaction, hook behavior, or OS integration must be marked pending until verified on Windows with the documented Delphi toolchain.

- Dock runtime audit: `smooth_layout_adjustment` now guards empty or inconsistent node arrays before reading the final node. `PureCalculateAndPositionNodes` limits iteration to the available node-array length, tolerates stale order keys, and uses a safe minimum width for an empty Dock.
- Before rebuilding launcher controls, transient hover/drag references and the keyboard focus frame are reset before old node controls are freed, preventing callbacks from retaining pointers to destroyed controls. Regression cases DCK-033 through DCK-035 document these scenarios.

- Dock reorder now verifies that the visual node array and persisted launcher order have identical lengths and matching node keys before performing index-based moves; missing or stale nodes cause a logged, safe rejection.
- `PureCalculateAndPositionNodes` now skips nil visual nodes, advances positions from the last valid node rather than dereferencing a potentially nil predecessor, and computes an explicit minimum width when no valid node is present.
- Added Dock regression cases DCK-036 through DCK-040 for model/view mismatch, nil nodes, empty layout, and reorder rollback behavior. These remain manual Windows runtime tests; a failed rollback save can still leave the disk order requiring user-visible recovery, so it is explicitly covered rather than claimed solved.

- Side-bar teardown is now explicit in the main Dock `FormDestroy`: the owned `TbottomForm` instance is destroyed before the main form releases its remaining controls. The side-bar destructor marks the instance as destroying, stops timer 10, clears the global `bottomForm` reference when it owns it, and clears the non-owning panel list.
- The side-bar timer callback now validates the global instance, destruction state, and handle allocation before calling the snap routine. Added BAR-005 through BAR-007; these are static-reviewed but still require Windows runtime execution.

- `add_json` now treats `TSettingItem.memory_image` as settings-owned: replacing an existing record releases the prior memory-backed stream only after the new record is stored, and skips release when the exact stream pointer is reused. Added MEM-001 through MEM-004 to cover replacement, file-backed conversion, pointer reuse, and first insertion.

- Configuration-window lifecycle audit found that closing during an active launcher edit could leave `ListView1` disabled on the next show, and `FormShow` initialized the custom-icon/text-icon inputs opposite to the add handler's checkbox semantics. `FormClose` now cancels an active edit, while `FormShow` restores the list/combobox and applies the correct checkbox-dependent input state. Added CFG-029 through CFG-031.

- Dock image lifecycle audit confirmed that cached `TImage` objects are copied into each node through `Node.Picture.Assign`, so nodes do not own or free the shared cache object. It also found that memory-backed node construction dereferenced `TSettingItem.memory_image` without checking for nil. `CalculateAndPositionNodes` now logs a `dock.image` warning and leaves that launcher as an empty image slot when the stream is missing, allowing the remaining Dock nodes to be constructed. Added MEM-005 through MEM-007; these are source-reviewed regression cases and still require Windows runtime execution.

- Image-cache audit found that deleting a launcher left its cached `TImage` indefinitely, and re-adding a different icon with the same filename trusted that stale cache entry. The settings add transaction now loads the newly copied icon file and replaces the cache entry only after `cfg.json` is persisted; a cache insertion failure frees the temporary image and logs a warning so node construction can fall back to disk. Successful deletion now removes/frees a cache entry only when no remaining settings record references that filename. This relies on the verified `Node.Picture.Assign` copy semantics. Added IMG-005 through IMG-008; runtime validation remains pending.
- Follow-up DPI geometry audit found that launcher gaps, outer margins, snap thresholds, visible edge height, animation caps, and several fixed top/bottom offsets were still expressed as unscaled device pixels. Added a single `TForm1.ScaleMetric` helper and applied it to full rebuild, pure layout, hover animation, and snap/reposition paths. Added DCK-055 through DCK-059. Verify visually on 100%, 125%, 150%, and 200% displays before release.
- Multi-monitor DPI audit found that `FormShow` reset the main Dock scale to 1.0 even when the HWND remained on a high-DPI monitor, and pure layout used a fixed unscaled form-height formula that differed from full node reconstruction. The main form now queries its effective window DPI when shown, uses the same height policy in pure layout, and falls back to the current HWND DPI if a DPI-change notification reports zero. The late `SetProcessDpiAwarenessContext` call was removed because PerMonitorV2 is already configured in the project for Win32/Win64 Debug/Release and changing process awareness after HWND creation is too late. Added DCK-050 through DCK-054; Windows multi-monitor execution is still required.
- Hover-animation audit found that style-1 magnification trusted the model node count and dereferenced every visual slot, while smooth layout assumed the final slot was non-nil and every preceding slot was valid. Mouse-move now ignores senders that are not in the active node array, style-1 iterates only over the shared count/array range and skips nil entries, smooth layout finds the last live node and repositions only live nodes, and mouse-leave clears its own cursor-node reference. Added DCK-045 through DCK-049; these remain pending Windows runtime verification.
- A follow-up node-rebuild audit found that tooltip/hover state was only cleared by `node_rebuilder`, while startup and file-drop paths call `CalculateAndPositionNodes` directly. The rebuild now clears hover text/visibility and all drag-origin state before freeing old nodes. The keyboard focus updater hides its overlay when the selected node slot is nil, and main-form teardown explicitly frees the form-owned focus shape and resets transient interaction state. Empty rebuilds now reset Dock width to the same minimum used by pure layout. Added DCK-041 through DCK-044 and OWN-004; these remain pending Windows runtime verification.
- The Dock image loader now refreshes each distinct referenced image filename from disk instead of trusting an existing cache entry. The settings form invokes this refresh immediately before rebuilding the Dock on close, so externally replaced PNGs become visible after reopening/closing Settings. If a replacement file is temporarily missing or invalid, the last known-good cached image is retained; if no prior cache exists, an empty placeholder is cached after logging so node construction does not retry a failing file load. Failed refresh allocations are released safely. Added IMG-009 and IMG-010. This remains a manual Windows GUI/runtime test.
