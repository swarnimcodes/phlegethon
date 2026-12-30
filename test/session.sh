#!/bin/sh
# The whole session on a hidden display: acheron with the bar, launcher, popup, tray and
# notifications. It has its own runtime directory, config and session bus, and stand-ins for
# systemctl, wpctl and brightnessctl, so nothing of yours is touched.
# WLR_HEADLESS_OUTPUTS=2 runs it with two monitors.
# Needs foot, grim, notify-send and a built acheron beside this repository.
# Usage: test/session.sh OUTPUT_DIR
set -u
out=$(cd "${1:?output folder}" && pwd)
here=$(cd "$(dirname "$0")" && pwd)
acheron=$(cd "${ACHERON_DIR:-$here/../../acheron}" && pwd)

run=$(mktemp -d)
mkdir -p "$out/bin" "$out/config/phlegethon" "$out/config/acheron"
cat > "$out/bin/wpctl" <<'S'
#!/bin/sh
[ "$1" = get-volume ] && echo "Volume: 0.40"
exit 0
S
printf '#!/bin/sh\necho "fake,backlight,50,50%%,100"\n' > "$out/bin/brightnessctl"
printf '#!/bin/sh\nexit 0\n' > "$out/bin/systemctl"
cp "$out/bin/systemctl" "$out/bin/dbus-update-activation-environment"
chmod +x "$out"/bin/*
printf 'theme catppuccin-mocha\n' > "$out/config/phlegethon/theme"
printf 'gap 8\n' > "$out/config/acheron/config"

# drive.py counts in a 1280x720 screen.
cat > "$out/script" <<SCRIPT
sleep 4
shot $out/1-start.png
run notify-send -a foot 'Build finished' 'All tests passed' >/dev/null 2>&1
sleep 1
shot $out/2-notice.png
# The volume key, then the popup.
key 115
sleep 0.6
shot $out/3-volume.png
sleep 2.5
# The launcher.
mods 64
key 32
mods 0
sleep 1.2
shot $out/4-launcher.png
key 1
sleep 0.6
# A window here, then workspace 2 with another, then workspace 1's number on the bar.
run foot --app-id=mailer >/dev/null 2>&1 &
sleep 1.2
mods 64
key 3
key 28
mods 0
sleep 1.2
shot $out/5-workspace2.png
click 22 20
sleep 0.8
shot $out/6-clicked.png
# Back to 2; clicking a notification from the first window's application goes to it.
mods 64
key 3
mods 0
run notify-send -a mailer 'New mail' 'Click me' >/dev/null 2>&1
sleep 1.2
click 1090 87
sleep 1
shot $out/6b-activated.png
# The sound dropdown, from its icon.
click 1095 19
sleep 1.2
shot $out/6c-sound.png
key 1
sleep 0.5
# The notification center.
mods 64
key 49
mods 0
sleep 1.2
shot $out/7-center.png
key 1
sleep 0.5
# A light theme, applied while running.
run sh -c "printf 'theme catppuccin-latte\n' > $out/config/phlegethon/theme"
sleep 2
shot $out/8-theme.png
mods 65
key 18
mods 0
SCRIPT
env -u WAYLAND_DISPLAY -u DISPLAY -u ACHERON_SOCKET XDG_RUNTIME_DIR="$run" XDG_CONFIG_HOME="$out/config" \
	PATH="$out/bin:$acheron:$PATH" WLR_BACKENDS=headless WLR_LIBINPUT_NO_DEVICES=1 TERMINAL=foot \
	timeout 90 dbus-run-session -- sh -c '
		"$1/../phlegethon" --session > "$2/session.log" 2>&1 &
		session=$!
		for _ in $(seq 50); do
			display=$(ls "$XDG_RUNTIME_DIR" | grep -m1 "^wayland-[0-9]*$") && break
			sleep 0.1
		done
		sleep 1
		WAYLAND_DISPLAY=$display python3 -I "$3/test/drive.py" "$2/script" > "$2/drive.log" 2>&1
		wait $session
		echo "session exit: $?"
	' sh "$here" "$out" "$acheron"
cat "$out/drive.log" "$out/session.log"
rm -rf "$run"
