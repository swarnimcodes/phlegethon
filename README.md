# phlegethon

A window manager for the [river](https://codeberg.org/river/river) Wayland compositor, written in
[Blood](https://github.com/anomalyco/blood) and inspired by [rhine](https://codeberg.org/Sivecano/rhine).

It speaks the Wayland wire protocol itself: no libwayland, no C shim, no dependencies beyond
Blood's standard library.

## Features

- Layouts per workspace: `bsp`, `tall` (master and stack), `monocle`, `scrolling`
- Nine workspaces, one shown per output
- Floating and fullscreen windows; move and resize with Super + left/right drag
- Focus follows the pointer, but only when the pointer actually moves
- A built-in bar: clickable workspaces, window title, battery and clock (`bar false` turns it off)
- Layer shell (bars, launchers) with exclusive zones
- Plain-text config, reloadable in place

## Build

Needs Linux, river 0.4 or newer, Clang 16+ and Blood 0.0.25.

```sh
blood test
blood build phlegethon.main -o phlegethon
install -Dm755 phlegethon ~/.local/bin/phlegethon
```

## Run

```sh
river -c phlegethon
```

From a TTY this is a full session. Inside another Wayland desktop river opens in a window, though
the host desktop keeps any Super shortcuts it has claimed.

For a display manager, copy `phlegethon.desktop` to `/usr/share/wayland-sessions/`.

## Configure

```sh
mkdir -p ~/.config/phlegethon
phlegethon --print-config > ~/.config/phlegethon/config
```

Super+Shift+R reloads it. A bad line is reported with its number and the built-in config is used.

Default keys (the config file is the full list):

| Keys | Action |
|---|---|
| Super+Return / Super+D | `foot` / `fuzzel` |
| Super+Q | close window |
| Super+H J K L | focus left, down, up, right (add Shift to move) |
| Super+Tab / Super+Shift+Return | next window / promote to master |
| Super+F / Super+V | fullscreen / float |
| Super+Space, or Super+T B M S | cycle layout, or pick one |
| Super+, / Super+. | shrink / grow the split |
| Super+1..9 | workspace (add Shift to send the window) |
| Super+O | next output |
| Super+Shift+E | exit |

## Layout of the source

| File | Contents |
|---|---|
| `wire.blood` | Wayland message encoding and decoding |
| `config.blood`, `default_config.blood` | config parser and built-in config |
| `layout.blood` | tiling, as pure functions |
| `state.blood`, `actions.blood` | the model: river's events and key actions |
| `emit.blood` | manage and render sequences |
| `bar.blood`, `font.blood` | the built-in bar and its glyphs |
| `main.blood` | the socket, globals, clock and spawning |
| `system.blood` | libc calls for shared memory and passing it to river |

Only `main.blood` and `system.blood` do I/O, so the tests drive the window manager with synthetic events.

## Not done

- No IPC, window rules, animations or pinned windows
- The bar is drawn at scale 1, shows only ASCII, and has no tray, volume or network
- Interactive resize always drags the bottom-right corner
- Multiple monitors are handled but have not been tested
- Input devices and monitor modes are left to other tools
