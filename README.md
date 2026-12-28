# phlegethon

A window manager for the [river](https://codeberg.org/river/river) Wayland compositor, written in
[Blood](https://github.com/anomalyco/blood) and inspired by [rhine](https://codeberg.org/Sivecano/rhine).

It speaks the Wayland wire protocol itself: no libwayland and no C shim. The only libraries
beyond Blood's standard library are Cairo and Pango for drawing libjpeg-turbo for JPEG pictures and xkbcommon for the launcher's keyboard.

## Features

- Layouts per workspace: `bsp`, `tall` (master and stack), `monocle`, `scrolling`
- Nine workspaces, one shown per output, optionally assigned to monitors
- Password prompts float centred, as do windows you name with `float`
- Floating and fullscreen windows; move and resize with Super + left/right drag
- Focus follows the pointer, but only when the pointer actually moves
- A built-in application launcher with fuzzy search, icons and most-used apps first
- A built-in bar: clickable workspaces, window title, battery and clock (`bar false` turns it off)
- Layer shell (bars, launchers) with exclusive zones
- Plain-text config, reloadable in place
- Volume and brightness keys with an on-screen level popup (through `wpctl` and `brightnessctl`)
- Click the volume on the bar to choose speakers, headphones or a microphone, and to mute the microphone (through `pactl`)
- A popup when the charger is plugged in or out
- Applications follow the dark preference, GTK theme and fonts, through the settings portal
- Notification popups in your theme, with images, buttons, progress bars and replacement; `notifications false` leaves them to another daemon
- Clicking a notification brings its application's window forward, switching workspace if needed
- A notification center, from the bell on the bar: what you missed, grouped by application and searchable, for the length of the session
- Power profiles from the battery icon (through `power-profiles-daemon`)
- Touchpad scroll direction and tap to click; mouse settings are left alone
- Restarts in place: windows, layouts and workspaces stay as they were

## Build

Needs Linux, river 0.4 or newer, Clang 16+, Blood 0.0.25, Cairo, Pango, librsvg, libjpeg-turbo and xkbcommon. The default fonts
are Inter and JetBrains Mono.

```sh
blood test
blood build phlegethon.main -o phlegethon
sudo install -Dm755 phlegethon /usr/local/bin/phlegethon
```

## Run

```sh
river -c phlegethon
```

From a TTY this is a full session. Inside another Wayland desktop river opens in a window, though
the host desktop keeps any Super shortcuts it has claimed.

For a display manager, copy `phlegethon.desktop` to `/usr/share/wayland-sessions/`. It expects
the binary at `/usr/local/bin/phlegethon`. Remove any older copy in `~/.local/bin`, which would
shadow it on your `PATH`.

## Configure

```sh
mkdir -p ~/.config/phlegethon
phlegethon --print-config > ~/.config/phlegethon/config
```

Super+Shift+R reloads it. A bad line is reported with its number and the built-in config is used.

Monitors, named as `wlr-randr` lists them, can be given a mode, a position and workspaces.
Setting a mode needs `wlr-randr` and `awk`.

```
monitor eDP-1 1920x1200@60 0,0
monitor HDMI-A-1 2560x1440@144 1920,0
workspace_output 1-4 eDP-1
workspace_output 5-9 HDMI-A-1
```

`gaps` spaces the windows. The bar has its own `bar_gap` and `bar_radius`, so changing one leaves
the other alone. River draws window borders square.

While a monitor is unplugged its workspaces are available on the others, and they return to it
when it is plugged in again. Once the config names any monitor, the bar on an unlisted one says
so and gives its name.

Colors and fonts live in one place, `~/.config/phlegethon/theme`, and are used by the borders and the
bar. Super+Shift+R reloads it along with the config.

`theme <name>` picks a whole palette: `phlegethon`, `tokyonight`, `kanagawa`, `gruvbox-dark`,
`gruvbox-light`, `catppuccin-mocha`, `-macchiato`, `-frappe`, `-latte`, `solarized-dark` or
`solarized-light`.

```sh
phlegethon --print-theme > ~/.config/phlegethon/theme
```

`phlegethon --launcher` searches your installed applications. It uses the same theme, needs
layer shell, and so also runs on other compositors that have it, such as Hyprland and Sway.

Default keys (the config file is the full list):

| Keys | Action |
|---|---|
| Super+Return / Super+D | `foot` / launcher |
| Super+N | notification center (Return opens, Right/Left expand and collapse, Delete or right click removes) |
| Super+Shift+D | `fuzzel` |
| Super+Q | close window |
| Super+H J K L | focus left, down, up, right (add Shift to move) |
| Super+Tab | previous workspace |
| Super+Shift+Return | promote to master |
| Super+F / Super+V | fullscreen / float |
| Super+Space, or Super+T B M S | cycle layout, or pick one |
| Print | screenshot, saved and copied |
| Shift+Print, Super+Shift+S | screenshot of a region |
| Super+, / Super+. | shrink / grow the split |
| Super+- / Super+= | narrower / wider window gaps |
| Super+Shift+= | configured window gaps again |
| Super+1..9 | workspace (add Shift to send the window) |
| Super+O | next output |
| Super+Shift+R / Super+Ctrl+R | reload config / restart |
| Super+Shift+E | exit |

### Calculator

Type a sum in the launcher (`12*(40+2)`, `2400 + 18%`, `15% of 90`, `sqrt(2)`) and press Return to
copy the answer, using `wl-copy`. Start with `=` to force it and see what is wrong.

### Launcher commands

Type `!` for searches (`!yt lofi beats`) and `/` for actions (`/theme`, `/lock`, `/reload`).
Return on an unmatched name searches the web. Add your own in `~/.config/phlegethon/commands`;
`phlegethon --print-commands` shows the built-in list. Changes to the theme file apply within a
second.

## Layout of the source

| Path | Contents |
|---|---|
| `main.blood` | arguments: the window manager, launcher, dropdowns or tray |
| `app/` | the connection to river and its loop, config files, sensor readings |
| `wm/` | the model, river's events, key actions, tiling, monitors, restarts |
| `wayland/` | Wayland message encoding and the libc calls |
| `bar/` | what the bar shows, pointer handling, the volume and charger popup |
| `launcher/` | the launcher, calculator, commands and dropdowns |
| `notify/` | the notification daemon |
| `tray/` | D-Bus, the system tray and application menus |
| `config/` | config parser, built-in config and theme |
| `draw/` | drawing with Cairo and Pango, icons |

The window manager's logic is kept apart from its I/O, so the tests drive it with synthetic events. Tests sit beside the code they cover.

## Not done

- No do-not-disturb; history does not keep images sent as raw pixels, and ends with the session
- No IPC, window rules, animations or pinned windows
- The bar is drawn at scale 1
- Interactive resize always drags the bottom-right corner
- Multiple monitors have only been tested in a nested river, not on real hardware
- No setup screen for a new monitor; edit the config
- The only input settings are touchpad scroll direction and tap to click

## License

MIT. See [LICENSE](LICENSE).
