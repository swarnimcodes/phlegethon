# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

@AGENTS.md

phlegethon is a window manager for the river Wayland compositor (0.4+), written in Blood 0.0.25. It speaks the Wayland wire protocol itself: no libwayland and no C shim. Beyond Blood's standard library it calls only the libc functions in `wayland/system.blood`, Cairo, Pango, librsvg and libjpeg-turbo in `draw/`, and libxkbcommon in `launcher/client.blood`; every symbol and library must also be listed under `ffi` in `package.blood`. `README.md` covers features, default keys and known gaps.

## Commands

```sh
blood check                                   # type check
blood test                                    # all tests
blood test -k "bsp splits" --show-output      # tests matching a name
blood lint                                    # once, when done
blood build phlegethon.main -o phlegethon     # binary (gitignored)
river -c ./phlegethon                         # full session from a TTY, or a nested window
./phlegethon --print-config                   # dump the built-in config
```

## Layout

All files are in the one `phlegethon` namespace; folders only group them, so moving a file needs no code change. Tests sit beside what they test.

| Folder | Holds |
| --- | --- |
| `main.blood` | argument handling, one branch per process mode |
| `app/` | the window manager's loop, config and runtime files, sensor readings |
| `wm/` | the model, river's events, actions, layout, monitors, restarts, touchpad |
| `wayland/` | wire encoding and the libc calls |
| `bar/` | bar contents, status modules, pointer, popup timing |
| `launcher/` | the launcher and dropdowns, both their pure parts and their I/O |
| `notify/` | the notification daemon: its rules and cards (pure), and its process |
| `tray/` | D-Bus and the system tray |
| `config/` | config parsing, theme, built-in defaults |
| `draw/` | Cairo and Pango drawing, icons |

## Architecture

The core is a state machine from river's events to request bytes, with I/O kept in `main.blood`, `app/`, `wayland/system.blood`, `draw/`, `tray/service.blood`, `notify/service.blood` and `launcher/{client,storage,menu_io}.blood`:

1. `app/session.blood` binds the globals, then loops: flush `out`, run queued `spawns` and `reload`, receive, `next_msg`, `Wm.handle(m, mut out)`.
2. `Wm.handle` (`wm/events.blood`) dispatches on the object id (display, manager, window, output, seat, layer object, then key or pointer binding) and then on the opcode. Side effects are never performed here: they are left in `wm.spawns`, `wm.reload`, `wm.quit` and `wm.error`.
3. Key bindings run `Wm.run` (`wm/actions.blood`), which only changes the model.
4. River's manage and render events drive `wm/emit.blood`, which calls `Wm.place` (model to rectangles, using the pure `wm/layout.blood`) and writes requests.

Keep new code on this split so that tests can keep driving `Wm` with synthetic events (see `wm/events_tests.blood`).

### Protocol

There are no generated bindings. Every request and event is a bare opcode number: its 0-based position among the `<request>` or `<event>` elements of that interface in `/usr/share/river-protocols/stable/*.xml`. Check the XML before adding or changing one.

- Window management state may only be sent during a manage sequence (`Wm.manage`, which also renders before `manage_finish`). A render sequence may only send rendering state (position, visibility, borders, stacking, clip). Event handlers and actions therefore change the model and let the next sequence report it; the exceptions in `wm/events.blood` are object creation, destruction and `manage_dirty` (in `set_config`).
- Requests are sent only on change, tracked by `Window.sent_*`, `Seat.focus_sent` and the `enabled` flags. Set `focus_sent = RESEND` to force focus to be sent again.
- Client object ids must have no gaps. Allocate with `Wm.new_id`, which reuses ids freed by `wl_display.delete_id`. The startup binding order in `app/session.blood` depends on this, and the manager is bound last because its events need the other globals.
- Requests newer than protocol version 1 are gated on `wm.version` (the negotiated version, at most 4).

### Bar

`bar/bar.blood` describes each bar as `DrawOp`s and queues `ShmJob`s in `wm.shm_jobs`; `present` in `app/session.blood` carries them out (drawing with `draw/paint_bar.blood`) before flushing, attaching new memory descriptors to the bytes. It is off until `wm.compositor` and `wm.shm` are set, which the older tests leave at zero. Use `Wm.work_area`, not an output's area, to position windows.

To check it visually, run `river -c <script that execs ./phlegethon>` inside a session, then `grim` with `WAYLAND_DISPLAY` set to the nested display. `WLR_WL_OUTPUTS=2` gives it two monitors, and `wlr-randr --output WL-2 --off` unplugs one.

### Dropdowns and tray

`phlegethon --menu wifi|bluetooth|sound|power|tray` is the launcher with a fixed list (`launcher/menus.blood`, `launcher/sound.blood`, `tray/traymenu.blood`). Work that should keep the panel open is a `Job`; secrets go in its `input`, never its arguments.

`phlegethon --tray` is a separate process that owns `org.kde.StatusNotifierWatcher`, speaking D-Bus itself (`tray/dbus.blood`, pure; `tray/tray.blood`, the state machine). It writes the icons to `phlegethon-<display>.tray`, which the window manager reads. Test it in a nested river under `dbus-run-session`, and stop the processes it leaves behind.

The window manager binds `wl_seat` only for hovering, scrolling and tray clicks on the bar (`bar/pointer.blood`); other bar clicks come from river's `shell_surface_interaction`.

### Notifications

`phlegethon --notify` is a separate process serving `org.freedesktop.Notifications`: `notify/notice.blood` holds the rules, `notify/card.blood` cleans text and images and hit-tests, `draw/paint_notice.blood` draws one fixed-size layer surface whose input region is the cards. The window manager queues it in `wm.startup`, because a layer surface made before river's first reply is closed. What expires unanswered goes to `notify/history.blood`, written to `phlegethon-<display>.notices`; the bar counts the unread ones, and the center (`--menu notifications`, a launcher panel) reads the file and changes it only by calling the daemon (`org.phlegethon.Notifications`). River gives applications no way to raise a window, so opening one sends its names to the window manager's `phlegethon-<display>.focus` socket (`app/focus.blood`, `wm/activate.blood`).

Test it in a nested river under `dbus-run-session` (with `WLR_BACKENDS=headless`, since a hidden nested window never draws), never on the session bus, and stop only processes by id: a name pattern such as `phlegethon --restarted` also matches the running session.

### Model

- `wm.windows` order is the tiling order, so moving a window means reordering it (`Wm.swap`).
- `wm.history` is focus order, most recent last. The focused window is derived from it and the active output's workspace.
- Each output shows one of nine workspaces. A workspace with a `Wm.home` (assigned to a connected monitor) may only be shown there, and `Wm.settle` enforces that at each manage sequence.
- Output names arrive from `wl_output`, after the output itself.
- `wm.layouts` and `wm.ratios` are indexed by workspace number, with slot 0 unused.

### Restarts

`wm/session.blood` turns the model into text and back; `app/session.blood` writes it to `$XDG_RUNTIME_DIR/phlegethon-<display>.state` on change and reads it at startup. State that should survive a restart must be added to both `Wm.snapshot` and `parse_session`. Windows are matched by river's `identifier`, and monitors by name, which arrives after the first manage sequence.

### Launcher

Commands are data (`launcher/commands.blood`, the user's `commands` file). Typed words reach a shell only as `$1`, never as script text. The window manager checks the theme file once a second and applies changes; the launcher asks for a config reload by writing `phlegethon-<display>.reload`.

`phlegethon --launcher` is a separate process and Wayland client, not part of the window manager. `launcher/launcher.blood` and `launcher/apps.blood` are pure; `launcher/client.blood` does the I/O and uses `recvmsg` because the keymap arrives as a descriptor. Its object ids are the `L_*` constants and must be created in ascending order. To test typing, send keys to a nested river with a virtual-keyboard client.

### Theme

Colours and fonts come only from `wm.config.theme` (`config/theme.blood`), loaded from its own file beside the config. Do not hard-code a colour; add a semantic field to `Theme` if none fits.

### Adding a key action or config directive

An action needs the `Action` variant and `parse_action` (`config/config.blood`), parsing (`config/parse.blood`), handling in `Wm.run` or `run_on_window` (`wm/actions.blood`), and usually a line in `config/default_config.blood` and the README key table. A directive goes in `Config` and `apply_line` (`config/parse.blood`). A key with a multi-character name must be listed in `parse_keysym`.
