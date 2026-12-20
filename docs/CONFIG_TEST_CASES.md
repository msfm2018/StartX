# StartX v9.0 Configuration Regression Tests

These cases cover the v9.0 configuration loader, migration, persistence, and startup preference. They are a Windows/Delphi manual test checklist until an automated Delphi test target is available.

## Test environment

- Build the project with the documented Delphi/RAD Studio version.
- Run each case from a disposable copy of the application directory.
- Keep a copy of the original `cfg.json` before each test.
- Verify both the UI result and the resulting JSON/registry state.

## Configuration loading

| ID | Input / action | Expected result |
|---|---|---|
| CFG-001 | Start with the existing v8.1 `cfg.json` sample. | All valid launcher items load; existing paths, tooltips, layout, position, shortcut, and node size are retained. |
| CFG-002 | Remove `cfg.json` and start the application. | Application starts with an empty launcher list and defaults; no startup exception occurs. On orderly exit, a valid schema-versioned file is written. |
| CFG-003 | Remove one optional config key, such as `translator`. | The documented default is supplied; remaining settings still load. |
| CFG-004 | Set `nodesize` to a non-integer, zero, a negative number, and a value above 256 in separate runs. | Node size falls back to 68; the Dock remains usable. |
| CFG-005 | Put one malformed launcher entry beside several valid entries. | Only the malformed entry is skipped; all valid entries remain available. |
| CFG-006 | Replace the JSON file with invalid JSON or a non-object JSON root. | Original file is preserved as a timestamped `.corrupt-*.bak`; application starts with defaults. |
| CFG-007 | Make the configuration directory/file unwritable during corrupt-file recovery. | Recovery reports the backup failure and does not overwrite the original file. |
| CFG-008 | Set `schema_version` to a value greater than the supported version. | Application reports that the configuration is from a newer version; it must not silently downgrade or overwrite it. |

## Configuration persistence

| ID | Input / action | Expected result |
|---|---|---|
| CFG-009 | Change node size and Dock position, then exit normally. | Updated values are saved; previous valid file is retained as `cfg.json.bak`. |
| CFG-010 | Force the temporary-file write or replacement to fail. | User sees a save error; the previous configuration remains intact. |
| CFG-011 | Repeatedly save configuration. | JSON remains valid; temporary files are cleaned up; backup is refreshed from the previous file. |
| CFG-012 | Open settings and navigate with Tab / Shift+Tab. | Focus moves through the list, text fields, checkboxes, and buttons in a predictable order. |
| CFG-013 | Select a launcher in the list and press Delete. | A confirmation appears; confirming removes only the selected launcher and immediately saves the updated JSON. |
| CFG-014 | Select a launcher and press Delete, then cancel the confirmation. | The launcher remains in the list, ordered model, and JSON file. |
| CFG-015 | Make `cfg.json` unwritable, select a launcher, and confirm Delete. | The error is reported; the launcher is restored in the list/model/JSON object and is not treated as deleted. |
| CFG-016 | Focus any settings control and press Escape. | The settings window closes through its normal close path without bypassing cleanup. |
| CFG-017 | Select a launcher and click Edit selected. | Its target path and tooltip populate the edit fields; icon and launcher identity remain unchanged. |
| CFG-018 | Change the target path and tooltip, then save. | The same launcher key and order are retained; the list tooltip and `cfg.json` are updated immediately. |
| CFG-019 | Enter an empty target path while editing. | Save is rejected; the original launcher remains unchanged and the path field receives focus. |
| CFG-020 | Enter a valid edit but force the `cfg.json` save to fail. | An error is shown; the original settings record, JSON entry, file-map value, and list display are restored. |
| CFG-021 | Start editing and click Cancel edit. | No model, JSON, or list changes are made; the form returns to Add mode. |
| CFG-022 | Add a launcher with a custom PNG icon. | The launcher appears in the list and its settings entry is saved to `cfg.json` immediately. |
| CFG-023 | Add a text-generated icon launcher. | The generated image loads successfully, the launcher is saved immediately, and the UTF-8 text remains valid during icon generation. |
| CFG-024 | Force the configuration save to fail while adding a launcher. | The new list item, ordered setting, JSON entry, file-map entry, and newly cached image are rolled back; the previous `cfg.json` remains intact. |
| CFG-025 | Add a launcher whose icon filename is already registered. | The duplicate is rejected without replacing the existing launcher or icon. |
| CFG-026 | Force `cfg.json` persistence to fail while deleting a launcher that owns a memory-backed image stream. | The original settings record and order are restored, the stream remains allocated and valid, and the list/file-map entries remain. |
| CFG-027 | Successfully delete a launcher that owns a memory-backed image stream. | The JSON entry is persisted as removed before the stream is released; the list and file-map entries are then removed. |
| CFG-028 | Open, close, and reopen the settings window repeatedly. | `file_map` is rebuilt once per show and the previous dictionary is released; no stale entries or leaked dictionaries remain. |
| CFG-029 | Start editing a launcher, then close the settings window without saving; reopen it. | The edit session is cancelled, the launcher remains unchanged, and the list and input controls are enabled. |
| CFG-030 | Reopen settings with the custom-icon checkbox checked. | The icon-file input is enabled and the text-icon input is disabled, matching the add handler's branch. |
| CFG-031 | Reopen settings with the custom-icon checkbox unchecked. | The text-icon input is enabled and the icon-file input is disabled; neither input remains disabled from a previous edit session. |
| CFG-032 | Trigger an exception while adding a launcher from the side-panel double-click flow. | The user sees the add error and `log/startx.log` records an `ERROR` entry under `settings.launcher.add`. |
| CFG-033 | Trigger an exception while adding a launcher from the manual add button. | The user sees the add error and `log/startx.log` records an `ERROR` entry under `settings.launcher.add`. |

## Startup registration

Use a disposable Windows user profile or VM. Inspect only the current-user Run value named `winbaros`.

| ID | Input / action | Expected result |
|---|---|---|
| AUT-001 | Start with a legacy config that has no `autorun` field and a Run value pointing to this executable. | Migration defaults to disabled and removes this executable's old automatic registration. |
| AUT-002 | Enable the settings checkbox. | The current executable is registered under HKCU Run and the `autorun` preference is immediately saved. |
| AUT-003 | Disable the settings checkbox. | Only the `winbaros` value pointing to the current executable is removed; unrelated values are untouched. |
| AUT-004 | Deny registry write access. | UI reports the error and restores the checkbox to the actual registry state. |
| AUT-005 | Make `cfg.json` unwritable while toggling startup. | Registry state is rolled back; the checkbox returns to the previous state and an error is shown. |
| AUT-006 | Start with `autorun=true` and the matching Run value. | Startup preference remains enabled and is shown as checked in settings. |

## Verification status

The source changes have been reviewed and committed to `v9.0-dev`. These cases have not yet been executed because this environment does not provide the Delphi compiler or a Windows GUI/runtime. Mark each case as passed only after running it on Windows.
