# phlegethon

The shell of a desktop built on the [acheron](https://github.com/swarnimcodes/acheron)
compositor, written in [Blood](https://github.com/anomalyco/blood): the bar, launcher,
notifications, system tray and popups, all in one theme.

acheron places the windows, reads the keys and drives the monitors. phlegethon is made of
ordinary layer-shell clients that hear from acheron over its command socket, so a part that
crashes takes no window with it.

It speaks the Wayland wire protocol itself: no libwayland and no C shim. The only libraries
beyond Blood's standard library are Cairo and Pango for drawing, librsvg and libjpeg-turbo for
pictures, and xkbcommon for the launcher's keyboard.

## Features

- A bar on every monitor: clickable workspaces, window title, clock, Wi-Fi, Bluetooth, volume,
  battery, notifications and the system tray (`bar false` turns it off)
- A launcher with fuzzy search, icons, most-used apps first, a calculator and commands
- Dropdowns from the bar for Wi-Fi, Bluetooth, sound devices and power profiles
- Volume and brightness keys with an on-screen level popup (through `wpctl` and `brightnessctl`)
- A popup when the charger is plugged in or out
- Notification popups with images, buttons, progress bars and replacement; `notifications false`
  leaves them to another daemon
- Clicking a notification brings its application's window forward, switching workspace if needed
- A notification center: what you missed, grouped by application and searchable
- Window borders follow the theme

## Build

Needs Linux, acheron, Clang 16+, Blood 0.0.25, Cairo, Pango, librsvg, libjpeg-turbo and
xkbcommon. The default fonts are Inter and JetBrains Mono.

```sh
blood test
blood build phlegethon.main -o phlegethon
```

## Run

```sh
sudo install -Dm755 phlegethon /usr/local/bin/phlegethon
phlegethon --session
```

`acheron` must be on your `PATH`. From a TTY this is a full session; inside another Wayland
desktop it opens in a window. For a display manager, copy `phlegethon.desktop` to
`/usr/share/wayland-sessions/`.

To try it without installing:

```sh
PATH=/path/to/acheron:$PATH ./phlegethon --session
```

## Configure

Three files, each optional:

| File | Holds | Print the defaults with |
|---|---|---|
| `~/.config/acheron/config` | keys, layouts, gaps, monitors, input, wallpaper | `acheron --print-config` |
| `~/.config/phlegethon/shell` | the bar, what a click runs, notifications | `phlegethon --print-config` |
| `~/.config/phlegethon/theme` | colours and fonts | `phlegethon --print-theme` |

Changes apply while running. A bad line in `shell` or `theme` is reported with its number.

Programs to start with the session, such as a password agent, go in either of the first two:

```
exec /usr/lib/mate-polkit/polkit-mate-authentication-agent-1      # acheron
startup /usr/lib/mate-polkit/polkit-mate-authentication-agent-1   # shell
```

`theme <name>` picks a whole palette: `phlegethon`, `tokyonight`, `kanagawa`, `gruvbox-dark`,
`gruvbox-light`, `catppuccin-mocha`, `-macchiato`, `-frappe`, `-latte`, `solarized-dark` or
`solarized-light`.

## Keys

acheron's defaults hold the window keys (see its README). The session adds these, which your
own acheron config can change:

| Keys | Action |
|---|---|
| Super+D | launcher |
| Super+N | notification center (Return opens, Right/Left expand and collapse, Delete or right click removes) |
| Volume, mic mute and brightness keys | change the level and show it |

### Calculator

Type a sum in the launcher (`12*(40+2)`, `2400 + 18%`, `15% of 90`, `sqrt(2)`) and press Return to
copy the answer, using `wl-copy`. Start with `=` to force it and see what is wrong.

### Launcher commands

Type `!` for searches (`!yt lofi beats`) and `/` for actions (`/theme`, `/lock`, `/reload`).
Return on an unmatched name searches the web. Add your own in `~/.config/phlegethon/commands`;
`phlegethon --print-commands` shows the built-in list.

## Layout of the source

| Path | Contents |
|---|---|
| `main.blood` | arguments: one part to each process |
| `shell/` | the bar and popup process, the session, what acheron reports |
| `app/` | running commands, config files, sensor readings, talking to acheron |
| `wayland/` | Wayland message encoding and the libc calls |
| `bar/` | what the bar shows, where clicks land, the level popup |
| `launcher/` | the launcher, calculator, commands and dropdowns |
| `notify/` | the notification daemon |
| `tray/` | D-Bus, the system tray and application menus |
| `config/` | config parser, built-in config and theme |
| `draw/` | drawing with Cairo and Pango, icons |

Tests sit beside the code they cover. `test/session.sh DIR` runs the whole session on a hidden
display and leaves screenshots in `DIR`.

## Not done

- No do-not-disturb; history does not keep images sent as raw pixels, and ends with the session
- The bar is drawn at scale 1
- The bar's level popup appears on the monitor the compositor picks

## License

MIT. See [LICENSE](LICENSE).
