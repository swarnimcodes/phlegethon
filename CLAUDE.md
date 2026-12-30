# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

@AGENTS.md

phlegethon is the desktop shell (bar, launcher, notifications, tray, popups) for the acheron compositor, written in Blood 0.0.25. acheron (the sibling repository `../acheron`) is the compositor and window manager: keys, layouts, monitors and input belong there, never here. It speaks the Wayland wire protocol itself: no libwayland and no C shim. Beyond Blood's standard library it calls only the libc functions in `wayland/system.blood`, Cairo, Pango, librsvg and libjpeg-turbo in `draw/`, and libxkbcommon in `launcher/client.blood`; every symbol and library must also be listed under `ffi` in `package.blood`. `README.md` covers features, default keys and known gaps.

## Commands

```sh
blood check                                   # type check
blood test                                    # all tests
blood test -k "bsp splits" --show-output      # tests matching a name
blood lint                                    # once, when done
blood build phlegethon.main -o phlegethon     # binary (gitignored)
PATH=../acheron:$PATH ./phlegethon --session  # full session from a TTY, or a nested window
test/session.sh DIR                           # the whole session hidden, screenshots in DIR
./phlegethon --print-config                   # dump the built-in config
```

## Layout

All files are in the one `phlegethon` namespace; folders only group them, so moving a file needs no code change. Tests sit beside what they test.

| Folder | Holds |
| --- | --- |
| `main.blood` | argument handling, one branch per process mode |
| `shell/` | `--shell` (bar and popup), `--session`, the level socket, acheron's state (pure) |
| `app/` | running commands, config files, sensor readings, the acheron socket |
| `wayland/` | wire encoding and the libc calls |
| `bar/` | bar contents, status modules, hit testing, popup timing (all pure) |
| `launcher/` | the launcher and dropdowns, both their pure parts and their I/O |
| `notify/` | the notification daemon: its rules and cards (pure), and its process |
| `tray/` | D-Bus and the system tray |
| `config/` | config parsing, theme, built-in defaults |
| `draw/` | Cairo and Pango drawing, icons |

## Architecture

Each part is its own process and layer-shell client; none places windows. I/O is kept in `main.blood`, `app/`, `shell/{client,session,popup}.blood`, `wayland/system.blood`, `draw/`, `tray/service.blood`, `notify/service.blood` and `launcher/{client,storage,menu_io}.blood`; keep new logic in pure files so tests can call it.

`phlegethon --session` writes `acheron_defaults` (the shell's key bindings, launcher and `exec phlegethon --shell`) to `$XDG_RUNTIME_DIR` and execs acheron with `ACHERON_DEFAULTS` naming it, beneath the user's acheron config.

### Talking to acheron

`ACHERON_SOCKET` takes one line per request (`acheron/ipc/protocol.blood`). The shell holds one `subscribe` connection, which sends tab-separated state blocks ending in `end` (`shell/desktop.blood` parses them) and `reloaded` after acheron rereads its config. Everything else (`view`, `activate`, `set border_focused`) is a short connection through `tell_acheron`. A new need of the shell is usually a change to that protocol first.

### Protocol

There are no generated bindings. Every request and event is a bare opcode number: its 0-based position among the `<request>` or `<event>` elements of that interface in the protocol XML. Check the XML before adding or changing one. Client object ids must have no gaps: the shell allocates with `Shell.new_id`, which reuses ids freed by `wl_display.delete_id`; the launcher's are the `L_*` constants, created in ascending order.

### Bar

`bar/bar.blood` turns a `BarView` and `Status` into `DrawOp`s; `shell/client.blood` draws them into shared memory (`draw/paint_bar.blood`) only when the content changed. A bar is made for each `wl_output` and named by it, which is how it finds its screen in acheron's state.

### Dropdowns and tray

`phlegethon --menu wifi|bluetooth|sound|power|tray` is the launcher with a fixed list (`launcher/menus.blood`, `launcher/sound.blood`, `tray/traymenu.blood`). Work that should keep the panel open is a `Job`; secrets go in its `input`, never its arguments.

`phlegethon --tray` is a separate process that owns `org.kde.StatusNotifierWatcher`, speaking D-Bus itself (`tray/dbus.blood`, pure; `tray/tray.blood`, the state machine). It writes the icons to `phlegethon-<display>.tray`, which the shell reads. Test it under `dbus-run-session`, and stop the processes it leaves behind.

### Notifications

`phlegethon --notify` is a separate process serving `org.freedesktop.Notifications`: `notify/notice.blood` holds the rules, `notify/card.blood` cleans text and images and hit-tests, `draw/paint_notice.blood` draws one fixed-size layer surface whose input region is the cards. What expires unanswered goes to `notify/history.blood`, written to `phlegethon-<display>.notices`; the bar counts the unread ones, and the center (`--menu notifications`, a launcher panel) reads the file and changes it only by calling the daemon (`org.phlegethon.Notifications`). Opening one sends its application's names to acheron (`activate`).

Test with `test/session.sh`, which has its own runtime directory, config and session bus and stand-ins for `systemctl`, `wpctl` and `brightnessctl`. Never test on the user's session bus, and stop only processes by id: a name pattern can match the running session.

### Restarting and reloading

The shell keeps no window state. It checks the `shell` and `theme` files once a second and applies changes; the launcher asks for a reload by writing `phlegethon-<display>.reload`.

### Launcher

Commands are data (`launcher/commands.blood`, the user's `commands` file). Typed words reach a shell only as `$1`, never as script text. `phlegethon --launcher` is a separate process: `launcher/launcher.blood` and `launcher/apps.blood` are pure; `launcher/client.blood` does the I/O and uses `recvmsg` because the keymap arrives as a descriptor.

### Theme

Colours and fonts come only from `Config.theme` (`config/theme.blood`), loaded from its own file beside the config. Do not hard-code a colour; add a semantic field to `Theme` if none fits. Window borders are sent to acheron from it.

### Adding a config directive

A directive goes in `Config` (`config/config.blood`), `apply_line` (`config/parse.blood`), `default_config` and the README. Key bindings are acheron's; the shell's own defaults for them are in `acheron_defaults`.
