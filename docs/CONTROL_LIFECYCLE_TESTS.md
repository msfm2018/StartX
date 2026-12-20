# StartX v9.0 Control Lifecycle Regression Tests

These cases cover the custom controls and side action bar changes. They require a Windows GUI session and should be run after a Delphi build.

## ImgButton image ownership

| ID | Input / action | Expected result |
|---|---|---|
| IMG-001 | Create and destroy many `TImgButton` instances without setting `FreeImage`. | Both internally allocated PNG images are released by the component. |
| IMG-002 | Load normal and hover images through `Image.LoadFromFile` / `Image1.LoadFromFile`, then destroy the button. | Both images display correctly and are released exactly once. |
| IMG-003 | Assign an external `TPngImage` through the `Image` property, destroy the button, then use/free the external image. | The component copies image data; the caller retains ownership and no dangling pointer or double-free occurs. |
| IMG-004 | Repeat IMG-003 with `FreeImage=True` and `False`. | Legacy property values do not change the component's internal ownership behavior. |

## ImgPanel lifecycle

| ID | Input / action | Expected result |
|---|---|---|
| PNL-001 | Create and destroy many `TImgPanel` instances. | `FPic`, `FHotPic`, `FTmpPic`, and the back buffer are each released once. |
| PNL-002 | Move the pointer repeatedly over and out of a panel with normal and hover images. | Images switch and restore correctly; failures are written to the application log. |

## Side action bar lifecycle

| ID | Input / action | Expected result |
|---|---|---|
| BAR-001 | Show, hide, and show the side action bar repeatedly. | The six action panels are created once per form instance; repeated Show does not duplicate them. |
| BAR-002 | Close and recreate the side action bar repeatedly. | The old timer is stopped, old panel references are cleared, and no stale panel pointers are reused. |
| BAR-003 | Remove or rename one action-bar image asset, then show the side bar. | The missing panel is logged and skipped; other action panels remain available. |
| BAR-004 | Trigger side-bar snap behavior, then close/recreate the form. | No timer callback accesses a destroyed form. |

## Form and global ownership

| ID | Input / action | Expected result |
|---|---|---|
| OWN-001 | Open and close the configuration form repeatedly, then exit while it is open. | Its temporary file map and optional close button are released once on both close and destruction paths. |
| OWN-002 | Exit StartX after creating the configuration form and side action bar. | The object map frees its owned configuration form; settings streams are released before the core object; no stale global references remain. |

## Windows hooks and timers

| ID | Input / action | Expected result |
|---|---|---|
| HK-001 | Start StartX with mouse and WinEvent hook installation succeeding. | Hook handles are stored and callbacks behave as before. |
| HK-002 | Force mouse-hook or WinEvent-hook installation to fail. | Failure is recorded in `log/startx.log`; startup continues without that optional behavior. |
| HK-003 | Close StartX normally. | Mouse and WinEvent hooks are unregistered; failures are logged. |
| HK-004 | Show, hide, and destroy the side action bar repeatedly. | Timer 10 is stopped on close/destruction and restarted only when shown. |
| HK-005 | Exit the process after the external CBT hook has been installed. | Verify the native helper DLL releases its hook on process exit. Its exported interface currently exposes `SetCBTHook` but no confirmed unhook function, so this remains a native-DLL verification item.

## Dock form teardown and hook idempotency

| ID | Input / action | Expected result |
|---|---|---|
| OWN-003 | Remove or corrupt the root `settings` JSON section, then close StartX. | Form teardown still frees Dock nodes/background resources and unregisters hotkeys; configuration serialization failure is logged without skipping cleanup. |
| HK-006 | Trigger the main form's Show event more than once. | Mouse and WinEvent hooks are registered at most once; the native CBT hook installation is attempted once after success, avoiding duplicate process-wide hooks. |
| HK-007 | Close StartX after repeated Show events. | The stored mouse and WinEvent hook handles are each unregistered once and reset; no callback remains targeting the destroyed form. |

## Dock rebuild and focus overlay ownership

| ID | Input / action | Expected result |
|---|---|---|
| OWN-004 | Rebuild the Dock repeatedly while hover and drag interactions are active, then exit with keyboard navigation enabled. | Transient references and tooltip state are reset before node destruction; the form-owned keyboard focus overlay is hidden and explicitly freed during teardown; no stale control reference remains. |

## Verification status

The source changes have been reviewed and committed to `v9.0-dev`. These cases have not yet been executed because this environment does not provide the Delphi compiler or a Windows GUI/runtime. Mark each case as passed only after running it on Windows.


## Side-bar timer and owner teardown regression tests

| ID | Input / action | Expected result |
|---|---|---|
| BAR-005 | Close StartX while the side action bar is visible and its 100 ms timer is active. | The main form explicitly destroys the side bar first; timer 10 is stopped, the global `bottomForm` reference is cleared, and no callback touches a destroyed form. |
| BAR-006 | Repeatedly show and recreate the side bar, then terminate StartX. | Each previous instance stops its timer and clears the global reference during destruction; only the current instance is reachable. |
| BAR-007 | Trigger a timer tick immediately before side-bar destruction. | The callback checks that the instance is assigned, not destroying, and has an allocated handle before snapping. |


## Memory-backed launcher stream ownership tests

| ID | Input / action | Expected result |
|---|---|---|
| MEM-001 | Replace an existing launcher record through `add_json` with a different memory-backed stream. | The new record owns the new stream and the previous stream is released exactly once. |
| MEM-002 | Replace an existing memory-backed launcher with a file-backed record. | The previous memory stream is released; the new record stores no memory stream. |
| MEM-003 | Update a launcher record while reusing the exact same memory stream pointer. | The stream remains valid and is not freed during replacement. |
| MEM-004 | Add a launcher whose key does not yet exist. | The new memory stream ownership transfers to the settings record without freeing it. |

## Dock image-cache and launcher image-stream tests

| ID | Input / action | Expected result |
|---|---|---|
| MEM-005 | Construct a Dock node for a memory-backed launcher with a valid `memory_image` stream. | The stream is rewound and copied into the node picture; the settings record retains ownership of the stream. |
| MEM-006 | Construct a Dock node for a memory-backed launcher whose `memory_image` is nil. | The launcher renders as an empty image slot, a `dock.image` warning is logged, and construction of other nodes continues. |
| MEM-007 | Load two launcher nodes using the same cached image filename, then destroy/rebuild one node. | Each node owns an independent `Picture` copy; rebuilding or destroying a node does not free or mutate the shared cache image. |

## Launcher image-cache refresh and invalidation tests

| ID | Input / action | Expected result |
|---|---|---|
| IMG-005 | Delete the only launcher that references an image filename. | After the configuration save succeeds, the unused image is removed from `ImageCache` and freed once; existing node pictures remain valid because they own copies. |
| IMG-006 | Keep a second launcher referencing the same image filename, then delete the first launcher. | The shared cache entry remains available while at least one settings record still references that filename. |
| IMG-007 | Delete a launcher, then add a different PNG using the same filename. | The add flow loads the newly copied PNG and replaces the stale cache entry only after `cfg.json` is saved; the rebuilt Dock displays the new image. |
| IMG-008 | Force cache insertion to fail after the configuration save. | The new image object is released, a `dock.image.cache` warning is logged, and a later node build can load the image directly from disk. |
| IMG-009 | Replace a referenced PNG on disk while StartX is running, then open and close the settings window. | `nodeimgload` reloads each distinct referenced filename once before Dock rebuild; the new image is displayed. If the file is temporarily invalid, the last known-good cached image is retained. |
| IMG-010 | Start with a referenced PNG missing or invalid and no prior cache entry, then rebuild the Dock. | An empty placeholder image is cached after a warning; node construction does not retry the failing file load or abort the remaining nodes. |
