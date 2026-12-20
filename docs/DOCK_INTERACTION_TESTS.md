# StartX v9.0 Dock Interaction Regression Tests

These cases cover launcher ordering, click/launch semantics, and pointer interaction. They require a Windows GUI session and should be run after a Delphi build.

| ID | Input / action | Expected result |
|---|---|---|
| DCK-001 | Load the legacy `cfg.json` containing multiple launcher entries. | Dock nodes appear in the same order as the JSON `settings` entries. |
| DCK-002 | Add a new launcher through the configuration form. | The new item appears at the end of the current order. |
| DCK-003 | Remove a launcher from the configuration form. | Only that item is removed; the relative order of remaining items is unchanged. |
| DCK-004 | Close and restart StartX after adding/removing items. | The saved JSON order and visible Dock order match. |
| DCK-005 | Click an item whose target window title is already open. | StartX brings the existing window to the foreground without launching another process. |
| DCK-006 | Click an item whose target window is not open. | StartX launches the configured path. |
| DCK-007 | Click the same launcher repeatedly. | Every click is handled; no stale last-click suppression blocks later launches. |
| DCK-008 | Click an icon with normal hand jitter below the system drag threshold. | It is treated as a click, not as a Dock move. |
| DCK-009 | Press and drag an icon beyond the system drag threshold. | The launcher is reordered on drop; the drag does not launch the app. |
| DCK-010 | Rebuild nodes after opening/closing the configuration form several times. | Existing node controls are released; no invalid memory-image pointer is freed during rebuild. |

| DCK-011 | Remove or rename a launcher icon asset. | StartX logs the missing asset, keeps the remaining Dock usable, and renders an empty icon slot rather than aborting startup. |
| DCK-012 | Configure a non-existent application path and click it. | ShellExecute failure is written to `log/startx.log`; the application remains responsive. |

| DCK-013 | Drag a launcher onto another launcher and release. | The item order changes according to the drop position; the icons remain responsive and no application is launched by the drag. |
| DCK-014 | Drag an item to the far left and far right of the Dock. | The item moves to the first or last position without losing any launcher entries. |
| DCK-015 | Restart StartX after reordering. | The same order is restored from `cfg.json`; malformed/unknown settings entries are retained. |
| DCK-016 | Drag on an empty Dock background. | The Dock window moves; launcher-item dragging is reserved for reordering. |
| DCK-017 | Place StartX on a secondary monitor whose desktop coordinates are negative. | Horizontal centering and top/bottom snapping use that monitor's work area, not the primary monitor. |
| DCK-018 | Move StartX between monitors with different scaling factors. | Node sizes are rebuilt using the new DPI and remain inside the selected monitor's work area. |
| DCK-019 | Start StartX with a legacy configuration that does not contain the built-in `startx` entry. | The built-in Start item is registered before node construction; the model count, node-array length, and visible entries match. |
| DCK-020 | Move the main Dock to another monitor while the side action bar is open. | The side bar follows the Dock's monitor and snaps to that monitor's left/right work-area edge. |
| DCK-021 | Move the Dock between monitors with different DPI settings. | Side-bar width, panel height, and icon size are recalculated once for the new DPI without multiplying an already-scaled size. |
| DCK-022 | Drop an executable, shortcut, or folder onto the Dock. | A launcher is added with its full target path, generic bundled icon, and filename tooltip; the new item appears at the end and is saved immediately. |
| DCK-023 | Drop the same target more than once. | Duplicate paths are ignored and do not create duplicate launcher entries. |
| DCK-024 | Drop several files together, including one invalid path. | Valid targets are added; an invalid target is logged without preventing the remaining files from being processed. |
| DCK-025 | Make the configuration file unwritable and drop a new target. | The failed save is logged, and the just-added in-memory item is rolled back rather than shown as a saved launcher. |
| DCK-026 | Press `Ctrl+Shift+B` while StartX is running. | Keyboard navigation mode activates, the Dock accepts focus, and the first launcher receives a visible focus outline. |
| DCK-027 | In keyboard mode, press Left/Right repeatedly. | The visible focus outline moves one launcher at a time and stops at the first/last item without wrapping. |
| DCK-028 | In keyboard mode, press Home and End. | Focus moves to the first and last launcher respectively. |
| DCK-029 | In keyboard mode, press Enter and Space on a launcher. | The focused launcher follows the same launch/window-activation behavior as a mouse click. |
| DCK-030 | In keyboard mode, press Escape. | Keyboard mode ends, the focus outline disappears, and the Dock restores its previous click-through behavior for its current dock position. |
| DCK-031 | Rebuild the Dock layout while keyboard mode is active (for example, change DPI or node size). | The focus outline remains aligned with the same focused launcher where possible and does not point to a freed image control. |
| DCK-032 | Start another application that already registers `Ctrl+Shift+B`, then launch StartX. | If the global hotkey cannot be registered, StartX logs a warning and continues to work with mouse input and the existing `Ctrl+B` shortcut.

## Rebuild transient-state and focus-frame lifecycle

| ID | Input / action | Expected result |
|---|---|---|
| DCK-041 | Rebuild nodes through startup, file-drop refresh, or another direct `CalculateAndPositionNodes` caller while a launcher tooltip is visible. | Hover state, tooltip text, and label visibility are cleared before old controls are freed; no stale tooltip remains. |
| DCK-042 | Keep keyboard navigation active and force the focused array slot to be nil during a partial layout. | The focus frame is hidden rather than left at the bounds of a previous launcher; no nil node is dereferenced. |
| DCK-043 | Exit StartX while keyboard navigation is active and a focus frame exists. | The focus frame is explicitly hidden and freed, keyboard/drag/hover transient state is reset, and Dock node controls are released once. |
| DCK-044 | Rebuild an empty Dock after removing all launchers. | The Dock width is reset to the defined empty-state minimum instead of retaining the previous populated width. |

## Hover animation and stale-event safety

| ID | Input / action | Expected result |
|---|---|---|
| DCK-045 | Exercise style-1 magnification while the node count and visual array length temporarily differ. | The animation iterates only over the available array range and skips nil slots without dereferencing them. |
| DCK-046 | Trigger a mouse-move callback from a launcher control that is no longer present in the active Dock node array. | The stale event is ignored; it does not update hover state, resize nodes, or initiate layout animation. |
| DCK-047 | Move the pointer from a launcher to another control and then across the Dock. | The leaving node clears `node_at_cursor` when it owns that reference; later layout animation does not treat the departed node as hovered. |
| DCK-048 | Run smooth layout with nil entries inside the node array and a valid node before or after them. | Width calculation uses the last live node, and repositioning skips nil entries while spacing live nodes safely. |
| DCK-049 | Run smooth layout when every node slot is nil or the effective count is zero. | The animation exits without reading an invalid index or changing the Dock bounds. |

## Multi-monitor DPI and layout consistency

| ID | Input / action | Expected result |
|---|---|---|
| DCK-050 | Start StartX on a 150% or 200% monitor, hide and show the main form again. | `ScaleFactor` is read from the current HWND DPI; reopening does not reset node sizing to 100%. |
| DCK-051 | Move the Dock between monitors with different scale factors. | `WM_DPICHANGED` updates the scale before rebuilding nodes; a zero DPI value falls back to the effective window DPI. |
| DCK-052 | Trigger pure layout and full node reconstruction at the same DPI with identical settings. | Both paths calculate the same form-height policy; pure layout no longer uses a fixed unscaled height formula. |
| DCK-053 | Run release and debug builds for Win32 and Win64. | The project configuration declares PerMonitorV2 awareness for all four build combinations; runtime code does not attempt to change process awareness after HWND creation. |
| DCK-054 | Change the Dock monitor and allow the side bar to be recreated. | The side bar derives its scale and work area from the owner window's current monitor and remains aligned to that monitor. |

## DPI-scaled spacing and snap geometry

| ID | Input / action | Expected result |
|---|---|---|
| DCK-055 | Compare Dock launcher spacing on 100%, 125%, 150% and 200% monitors. | Base node gap and horizontal margins scale by the current window DPI without accumulating scale on repeated rebuilds. |
| DCK-056 | Rebuild nodes and run pure layout at each supported DPI. | Both layout paths use the same scaled node gap and outer margins; Dock width remains consistent. |
| DCK-057 | Snap the Dock to the top and bottom edges on monitors with different DPI values. | Snap thresholds, visible strip height, and top/bottom offsets scale consistently with the active monitor. |
| DCK-058 | Move the pointer across launcher nodes on a high-DPI monitor while magnification is enabled. | Magnification cap and horizontal correction offset scale with DPI; nodes return to their original scaled size after hover ends. |
| DCK-059 | Trigger mouse-driven top/bottom snap and keyboard navigation after moving between monitors. | All positioning and focus geometry remain aligned to the active monitor's device-pixel scale. |
| DCK-060 | Force `cfg.json` persistence to fail while adding a launcher by dropping a file onto the Dock. | The launcher model and JSON entry are rolled back; `log/startx.log` records `ERROR / dock.drop.persist`. |
| DCK-061 | Force the dropped-launcher rollback itself to fail. | The original persistence error and rollback error are both recorded under `dock.drop.persist` and `dock.drop.rollback`; the user receives an actionable error. |

## Verification status

The source changes have been reviewed and committed to `v9.0-dev`. These cases have not yet been executed because this environment does not provide the Delphi compiler or a Windows GUI/runtime. Mark each case as passed only after running it on Windows.


## Dock node-array consistency and empty-state regression tests

| ID | Input / action | Expected result |
|---|---|---|
| DCK-033 | Remove all launchers or trigger a layout timer tick while the node array is empty. | Smooth layout exits safely; no access to index -1 and no exception. |
| DCK-034 | Trigger pure layout while the ordered settings list and visual node array temporarily have different lengths. | Layout processes only the available node range and does not index beyond the array. Missing settings keys are skipped safely. |
| DCK-035 | Rebuild Dock nodes while a launcher is hovered or being dragged. | Hover, pressed-key, drag, and keyboard-focus references are cleared before old node controls are freed; no stale node pointer is reused. |


## Dock reorder transaction and partial-array safety

| ID | Input / action | Expected result |
|---|---|---|
| DCK-036 | Attempt launcher drag reorder while the visual node array length differs from the persisted launcher order. | Reorder is rejected before changing either order; a warning is logged and no invalid index is accessed. |
| DCK-037 | Attempt launcher drag reorder when a node is nil or its key does not match the corresponding order entry. | Reorder is rejected without dereferencing the missing node or applying an index-based move to an inconsistent array. |
| DCK-038 | Run pure layout with a nil node in the visual array. | Layout skips the missing node, positions subsequent valid nodes from the last valid position, and computes a valid width. |
| DCK-039 | Run pure layout with no valid nodes. | Dock uses the minimum empty-state width and does not dereference a previous node. |
| DCK-040 | Force an exception after a reorder has begun and exercise rollback. | In-memory order and node keys/IDs are restored where possible; any rollback-save failure is logged and requires checking the on-disk configuration. |
