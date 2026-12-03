#!/usr/bin/env bash
# Phantom OS v2: no KDE Plasma. Arch + labwc (compositor) + waybar (taskbar) + fuzzel (start menu).
# Ready-made parts everywhere; the Phantom look comes from the config files below.
set -euo pipefail

P=profile
A=$P/airootfs
SKEL=$A/etc/skel
CFG=$SKEL/.config

# ---------- 1. Identity ----------
sed -i 's|^iso_name=.*|iso_name="phantom"|' $P/profiledef.sh
sed -i 's|^iso_label=.*|iso_label="PHANTOM_$(date +%Y%m)"|' $P/profiledef.sh
sed -i 's|^iso_publisher=.*|iso_publisher="Phantom OS"|' $P/profiledef.sh
sed -i 's|^iso_application=.*|iso_application="Phantom OS Live"|' $P/profiledef.sh
sed -i '/^file_permissions=(/a\  ["/etc/sudoers.d/10-phantom"]="0:0:440"\n  ["/usr/local/bin/phantom-install"]="0:0:755"' $P/profiledef.sh

echo phantom > $A/etc/hostname
cat > $A/etc/os-release <<'EOF'
NAME="Phantom OS"
PRETTY_NAME="Phantom OS"
ID=phantom
ID_LIKE=arch
BUILD_ID=rolling
ANSI_COLOR="38;2;124;108;240"
EOF

# ---------- 2. Boot menu ----------
for f in $P/syslinux/*.cfg $P/grub/*.cfg $P/efiboot/loader/entries/*.conf; do
  [ -f "$f" ] || continue
  sed -i 's/archisobasedir=%INSTALL_DIR%/archisobasedir=%INSTALL_DIR% quiet splash loglevel=3/g; s/Arch Linux/Phantom OS/g' "$f"
  sed -i 's/^TIMEOUT .*/TIMEOUT 20/; s/^set timeout=.*/set timeout=3/' "$f"
done
[ -f $P/efiboot/loader/loader.conf ] && sed -i 's/^timeout .*/timeout 3/' $P/efiboot/loader/loader.conf || true
[ -f $P/syslinux/archiso-head.cfg ] && sed -i '/^MENU TITLE/a MENU HIDDEN' $P/syslinux/archiso-head.cfg || true

# ---------- 3. Packages ----------
cat >> $P/packages.x86_64 <<'EOF'
# --- graphics / session ---
mesa
vulkan-radeon
vulkan-intel
xorg-xwayland
labwc
greetd
greetd-tuigreet
seatd
# --- ready-made desktop parts ---
waybar
fuzzel
swaybg
swaylock
swayidle
mako
libnotify
foot
wl-clipboard
grim
slurp
brightnessctl
wdisplays
polkit-gnome
xdg-desktop-portal
xdg-desktop-portal-gtk
xdg-desktop-portal-wlr
# --- apps ---
thunar
thunar-volman
thunar-archive-plugin
file-roller
tumbler
gvfs
gvfs-mtp
gvfs-smb
mousepad
loupe
mpv
firefox
gnome-system-monitor
pavucontrol
# --- look ---
papirus-icon-theme
gnome-themes-extra
noto-fonts
noto-fonts-emoji
ttf-dejavu
ttf-nerd-fonts-symbols
plymouth
# --- keyboard layouts / language indicator ---
fcitx5
fcitx5-gtk
fcitx5-qt
fcitx5-configtool
# --- hardware: network, wifi, bluetooth, audio, power, printing, storage ---
linux-firmware
sof-firmware
intel-ucode
amd-ucode
networkmanager
network-manager-applet
wpa_supplicant
modemmanager
usb_modeswitch
bluez
bluez-utils
blueman
pipewire
pipewire-pulse
pipewire-alsa
wireplumber
upower
power-profiles-daemon
acpid
fwupd
cups
cups-pk-helper
system-config-printer
avahi
nss-mdns
udisks2
ntfs-3g
exfatprogs
dosfstools
xf86-input-libinput
# --- system ---
sudo
zram-generator
earlyoom
flatpak
EOF

# Heavy apps (office suite). Set FULL_APPS=false for a lighter ISO.
if [ "${FULL_APPS:-true}" = "true" ]; then
cat >> $P/packages.x86_64 <<'EOF'
libreoffice-fresh
libreoffice-fresh-ar
EOF
fi

# ---------- 4. Plymouth ----------
HOOKCONF=$A/etc/mkinitcpio.conf.d/archiso.conf
if [ -f "$HOOKCONF" ]; then
  sed -i 's/ udev / udev plymouth /' "$HOOKCONF"
else
  echo "WARNING: $HOOKCONF not found, Plymouth hook not added" >&2
fi

T=$A/usr/share/plymouth/themes/phantom
mkdir -p $T $A/etc/plymouth $A/usr/share/backgrounds $A/usr/share/pixmaps

cat > $A/etc/plymouth/plymouthd.conf <<'EOF'
[Daemon]
Theme=phantom
ShowDelay=0
EOF

cat > $T/phantom.plymouth <<'EOF'
[Plymouth Theme]
Name=Phantom
Description=Phantom OS boot splash
ModuleName=script

[script]
ImageDir=/usr/share/plymouth/themes/phantom
ScriptFile=/usr/share/plymouth/themes/phantom/phantom.script
EOF

cat > $T/phantom.script <<'EOF'
Window.SetBackgroundTopColor(0.043, 0.043, 0.078);
Window.SetBackgroundBottomColor(0.043, 0.043, 0.078);

w = Window.GetWidth();
h = Window.GetHeight();

logo.image = Image("logo.png");
logo.sprite = Sprite(logo.image);
logo.sprite.SetPosition(w / 2 - logo.image.GetWidth() / 2, h / 2 - logo.image.GetHeight() / 2 - h * 0.06, 10);

dot.image = Image("dot.png");
N = 6;
for (i = 0; i < N; i++) {
  dot.sprite[i] = Sprite(dot.image);
}

cx = w / 2;
cy = h * 0.74;
R = 22;
step = 0;

fun refresh_callback() {
  step++;
  for (k = 0; k < N; k++) {
    a = step * 0.12 - k * 0.28;
    dot.sprite[k].SetPosition(cx + R * Math.Cos(a) - 7, cy + R * Math.Sin(a) - 7, 20);
    dot.sprite[k].SetOpacity(1 - k / N);
  }
}
Plymouth.SetRefreshFunction(refresh_callback);
EOF

# ---------- 5. Generated art ----------
python3 - "$T" "$A" "$P/syslinux" <<'PY'
import sys, os
from PIL import Image, ImageDraw, ImageFont
T, A, SYS = sys.argv[1], sys.argv[2], sys.argv[3]

def ghost(size, fg, eye):
    S = 4
    w = size * S
    im = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    u = w / 100
    d.pieslice([18*u, 13*u, 82*u, 77*u], 180, 360, fill=fg)
    pts = [(18,45),(82,45),(82,90),(70,80),(60,90),(50,80),(40,90),(30,80),(18,90)]
    d.polygon([(x*u, y*u) for x, y in pts], fill=fg)
    for ex in (39, 61):
        d.ellipse([(ex-5.5)*u, (45-5.5)*u, (ex+5.5)*u, (45+5.5)*u], fill=eye)
    return im.resize((size, size), Image.LANCZOS)

def font(sz):
    for p in ("/usr/share/fonts/TTF/DejaVuSans.ttf", "/usr/share/fonts/noto/NotoSans-Regular.ttf"):
        try:
            return ImageFont.truetype(p, sz)
        except Exception:
            pass
    return ImageFont.load_default()

def spaced(d, cx, y, text, f, gap, fill):
    widths = [d.textlength(c, font=f) for c in text]
    x = cx - (sum(widths) + gap * (len(text) - 1)) / 2
    for c, cw in zip(text, widths):
        d.text((x, y), c, font=f, fill=fill)
        x += cw + gap

BG = (11, 11, 20, 255)

logo = Image.new("RGBA", (420, 340), (0, 0, 0, 0))
logo.alpha_composite(ghost(220, (245, 245, 250, 255), BG), (100, 0))
spaced(ImageDraw.Draw(logo), 210, 260, "PHANTOM", font(34), 12, (210, 210, 225, 255))
logo.save(T + "/logo.png")

S = 4
dot = Image.new("RGBA", (14 * S, 14 * S), (0, 0, 0, 0))
ImageDraw.Draw(dot).ellipse([0, 0, 14 * S - 1, 14 * S - 1], fill=(255, 255, 255, 255))
dot.resize((14, 14), Image.LANCZOS).save(T + "/dot.png")

splash = Image.new("RGBA", (800, 600), BG)
splash.alpha_composite(ghost(240, (245, 245, 250, 255), BG), (280, 130))
spaced(ImageDraw.Draw(splash), 400, 400, "PHANTOM OS", font(40), 14, (210, 210, 225, 255))
if os.path.isdir(SYS):
    splash.convert("RGB").save(SYS + "/splash.png")

W, H = 192, 108
base = Image.new("RGB", (W, H))
px = base.load()
for yy in range(H):
    for xx in range(W):
        fx, fy = xx / W, yy / H
        g1 = max(0.0, 1 - ((fx - 0.2) ** 2 + (fy - 0.15) ** 2) ** 0.5 / 0.75)
        g2 = max(0.0, 1 - ((fx - 0.85) ** 2 + (fy - 0.8) ** 2) ** 0.5 / 0.65)
        r = 16 + 59 * g1 + 11 * g2
        g = 16 + 47 * g1 + 90 * g2
        b = 28 + 156 * g1 + 110 * g2
        px[xx, yy] = (int(min(r, 255)), int(min(g, 255)), int(min(b, 255)))
wall = base.resize((1920, 1080), Image.BICUBIC).convert("RGBA")
gh = ghost(460, (255, 255, 255, 255), (0, 0, 0, 0))
gh.putalpha(gh.getchannel("A").point(lambda v: int(v * 0.07)))
wall.alpha_composite(gh, (1920 // 2 - 230, 1080 // 2 - 260))
wall.convert("RGB").save(A + "/usr/share/backgrounds/phantom.png")

ic = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
ImageDraw.Draw(ic).rounded_rectangle([8, 8, 248, 248], radius=56, fill=(124, 108, 240, 255))
ic.alpha_composite(ghost(176, (255, 255, 255, 255), (124, 108, 240, 255)), (40, 40))
ic.resize((64, 64), Image.LANCZOS).save(A + "/usr/share/pixmaps/phantom-start.png")
PY

# ---------- 6. Login (greetd autologin into labwc), live user, services ----------
mkdir -p $A/etc/greetd $A/etc/sudoers.d $A/etc/systemd/system/multi-user.target.wants

# Live session logs straight into the desktop. A normal login screen (tuigreet) is the fallback.
cat > $A/etc/greetd/config.toml <<'EOF'
[terminal]
vt = 1

[default_session]
command = "tuigreet --time --remember --cmd labwc"
user = "greeter"

[initial_session]
command = "labwc"
user = "phantom"
EOF

echo '%wheel ALL=(ALL:ALL) NOPASSWD: ALL' > $A/etc/sudoers.d/10-phantom

cat > $A/etc/systemd/system/phantom-setup.service <<'EOF'
[Unit]
Description=Create the Phantom live user
Before=display-manager.service greetd.service
After=local-fs.target

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'id phantom >/dev/null 2>&1 || { useradd -m -G wheel,audio,video,storage,input,lp,seat -s /bin/bash phantom; passwd -d phantom; }'

[Install]
WantedBy=multi-user.target
EOF

cat > $A/etc/systemd/zram-generator.conf <<'EOF'
[zram0]
zram-size = min(ram / 2, 4096)
compression-algorithm = zstd
swap-priority = 100
EOF

S=/usr/lib/systemd/system
W=$A/etc/systemd/system/multi-user.target.wants
ln -sf /etc/systemd/system/phantom-setup.service $W/phantom-setup.service
ln -sf $S/NetworkManager.service $W/NetworkManager.service
ln -sf $S/ModemManager.service $W/ModemManager.service
ln -sf $S/bluetooth.service $W/bluetooth.service
ln -sf $S/cups.service $W/cups.service
ln -sf $S/avahi-daemon.service $W/avahi-daemon.service
ln -sf $S/seatd.service $W/seatd.service
ln -sf $S/earlyoom.service $W/earlyoom.service
ln -sf $S/power-profiles-daemon.service $W/power-profiles-daemon.service
ln -sf $S/greetd.service $A/etc/systemd/system/display-manager.service
ln -sf $S/graphical.target $A/etc/systemd/system/default.target

# ---------- 6b. Performance tuning ----------
mkdir -p $A/etc/sysctl.d $A/etc/udev/rules.d $A/etc/modules-load.d \
         $A/etc/systemd/system.conf.d $A/etc/systemd/journald.conf.d $A/etc/systemd/system/timers.target.wants

echo zram > $A/etc/modules-load.d/zram.conf

cat > $A/etc/sysctl.d/99-phantom.conf <<'EOF'
vm.swappiness = 150
vm.page-cluster = 0
vm.vfs_cache_pressure = 50
vm.dirty_ratio = 10
vm.dirty_background_ratio = 5
kernel.nmi_watchdog = 0
EOF

cat > $A/etc/udev/rules.d/60-ioschedulers.rules <<'EOF'
ACTION=="add|change", KERNEL=="sd[a-z]*|mmcblk[0-9]*", ATTR{queue/rotational}=="1", ATTR{queue/scheduler}="bfq"
ACTION=="add|change", KERNEL=="sd[a-z]*|mmcblk[0-9]*", ATTR{queue/rotational}=="0", ATTR{queue/scheduler}="mq-deadline"
ACTION=="add|change", KERNEL=="nvme[0-9]*", ATTR{queue/scheduler}="none"
EOF

cat > $A/etc/systemd/system.conf.d/10-phantom.conf <<'EOF'
[Manager]
DefaultTimeoutStopSec=10s
EOF

cat > $A/etc/systemd/journald.conf.d/10-phantom.conf <<'EOF'
[Journal]
SystemMaxUse=50M
EOF

ln -sf $S/fstrim.timer $A/etc/systemd/system/timers.target.wants/fstrim.timer

cat > $A/etc/systemd/system/phantom-flathub.service <<'EOF'
[Unit]
Description=Add the Flathub repository
After=network-online.target
Wants=network-online.target

[Service]
Type=oneshot
RemainAfterExit=yes
ExecStart=-/usr/bin/flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo

[Install]
WantedBy=multi-user.target
EOF
ln -sf /etc/systemd/system/phantom-flathub.service $W/phantom-flathub.service

# ---------- 7. Phantom desktop look ----------
mkdir -p $CFG/labwc $CFG/waybar $CFG/fuzzel $CFG/mako $CFG/gtk-3.0 $CFG/gtk-4.0 \
         $CFG/fcitx5 $CFG/xdg-desktop-portal $CFG/swaylock $A/usr/share/applications $A/usr/local/bin

# --- labwc: environment, autostart, keys, window theme ---
cat > $CFG/labwc/environment <<'EOF'
XDG_CURRENT_DESKTOP=labwc:wlroots
XDG_SESSION_TYPE=wayland
XKB_DEFAULT_LAYOUT=us
GTK_IM_MODULE=fcitx
QT_IM_MODULE=fcitx
XMODIFIERS=@im=fcitx
EOF

cat > $CFG/labwc/autostart <<'EOF'
swaybg -i /usr/share/backgrounds/phantom.png -m fill >/dev/null 2>&1 &
/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1 >/dev/null 2>&1 &
mako >/dev/null 2>&1 &
fcitx5 -d >/dev/null 2>&1 &
waybar >/dev/null 2>&1 &
swayidle -w timeout 600 'swaylock -f' before-sleep 'swaylock -f' >/dev/null 2>&1 &
(sleep 4; notify-send "Welcome to Phantom OS" "Open the start menu and choose Install Phantom OS when you are ready.") &
EOF

cat > $CFG/labwc/rc.xml <<'EOF'
<?xml version="1.0"?>
<labwc_config>
  <theme>
    <name></name>
    <cornerRadius>10</cornerRadius>
    <font place="" name="Noto Sans" size="10"/>
  </theme>
  <titlebar>
    <layout>icon:iconify,max,close</layout>
  </titlebar>
  <keyboard>
    <default />
    <keybind key="W-space"><action name="Execute" command="fuzzel"/></keybind>
    <keybind key="W-e"><action name="Execute" command="thunar"/></keybind>
    <keybind key="W-t"><action name="Execute" command="foot"/></keybind>
    <keybind key="W-l"><action name="Execute" command="swaylock -f"/></keybind>
    <keybind key="C-S-Escape"><action name="Execute" command="gnome-system-monitor"/></keybind>
    <keybind key="Print"><action name="Execute" command="sh -c 'grim -g &quot;$(slurp)&quot; - | wl-copy'"/></keybind>
    <keybind key="XF86AudioRaiseVolume"><action name="Execute" command="wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+"/></keybind>
    <keybind key="XF86AudioLowerVolume"><action name="Execute" command="wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-"/></keybind>
    <keybind key="XF86AudioMute"><action name="Execute" command="wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle"/></keybind>
    <keybind key="XF86MonBrightnessUp"><action name="Execute" command="brightnessctl set +5%"/></keybind>
    <keybind key="XF86MonBrightnessDown"><action name="Execute" command="brightnessctl set 5%-"/></keybind>
  </keyboard>
</labwc_config>
EOF

cat > $CFG/labwc/themerc-override <<'EOF'
border.width: 1
padding.height: 8
window.active.border.color: #3a3a52
window.inactive.border.color: #2a2a3c
window.active.title.bg.color: #252536
window.inactive.title.bg.color: #1e1e2c
window.active.label.text.color: #f2f2f8
window.inactive.label.text.color: #a9a9bd
window.active.button.unpressed.image.color: #f2f2f8
window.inactive.button.unpressed.image.color: #a9a9bd
menu.items.bg.color: #1e1e2c
menu.items.text.color: #f2f2f8
menu.items.active.bg.color: #7c6cf0
menu.items.active.text.color: #ffffff
EOF

# --- waybar: floating Windows 11 style taskbar ---
cat > $CFG/waybar/config <<'EOF'
{
  "layer": "top",
  "position": "bottom",
  "height": 58,
  "margin-bottom": 2,
  "spacing": 8,
  "reload_style_on_change": true,
  "modules-left": [],
  "modules-center": ["group/dock"],
  "modules-right": ["group/status"],

  "group/dock": {
    "orientation": "horizontal",
    "modules": ["image#start", "wlr/taskbar"]
  },
  "image#start": {
    "path": "/usr/share/pixmaps/phantom-start.png",
    "size": 30,
    "on-click": "fuzzel",
    "tooltip": false
  },
  "wlr/taskbar": {
    "format": "{icon}",
    "icon-size": 26,
    "tooltip-format": "{title}",
    "on-click": "activate",
    "on-click-middle": "close"
  },

  "group/status": {
    "orientation": "horizontal",
    "modules": ["tray", "group/sys", "clock"]
  },
  "tray": {
    "icon-size": 18,
    "spacing": 10
  },
  "group/sys": {
    "orientation": "horizontal",
    "modules": ["network", "pulseaudio", "backlight", "bluetooth", "battery"]
  },
  "network": {
    "format-wifi": "\uf1eb",
    "format-ethernet": "\uf0e8",
    "format-disconnected": "\uf071",
    "tooltip-format-wifi": "{essid} ({signalStrength}%)",
    "tooltip-format-ethernet": "{ifname}",
    "on-click": "nm-connection-editor"
  },
  "pulseaudio": {
    "format": "{icon}",
    "format-muted": "\uf026",
    "format-icons": { "default": ["\uf027", "\uf028"] },
    "tooltip-format": "{volume}%",
    "on-click": "pavucontrol"
  },
  "backlight": {
    "format": "\uf185",
    "tooltip-format": "{percent}%"
  },
  "bluetooth": {
    "format": "\uf293",
    "format-off": "\uf293",
    "format-disabled": "",
    "tooltip-format": "{status}",
    "on-click": "blueman-manager"
  },
  "battery": {
    "format": "{icon}",
    "format-charging": "\uf0e7",
    "format-icons": ["\uf244", "\uf243", "\uf242", "\uf241", "\uf240"],
    "tooltip-format": "{capacity}%"
  },
  "clock": {
    "format": "{:%I:%M %p}\n{:%d/%m/%Y}",
    "tooltip-format": "<tt>{calendar}</tt>"
  }
}
EOF

cat > $CFG/waybar/style.css <<'EOF'
* {
  font-family: "Noto Sans", "Symbols Nerd Font";
  font-size: 14px;
  border: none;
  border-radius: 0;
  min-height: 0;
}
window#waybar { background: transparent; color: #f2f2f8; }
#dock, #status {
  background: rgba(30, 30, 44, 0.92);
  border: 1px solid rgba(255, 255, 255, 0.09);
  border-radius: 12px;
  padding: 0 8px;
  margin: 4px 8px;
}
#image.start { margin: 0 6px; }
#taskbar button {
  padding: 4px 8px;
  margin: 4px 2px;
  border-radius: 6px;
  background: transparent;
  color: #f2f2f8;
}
#taskbar button:hover { background: rgba(255, 255, 255, 0.09); }
#taskbar button.active { background: rgba(124, 108, 240, 0.28); border-bottom: 3px solid #7c6cf0; }
#sys { padding: 0 6px; margin: 4px 2px; border-radius: 6px; }
#sys:hover { background: rgba(255, 255, 255, 0.09); }
#network, #pulseaudio, #backlight, #bluetooth, #battery { padding: 0 8px; font-size: 16px; }
#tray { padding: 0 6px; }
#clock { padding: 0 10px; font-size: 12px; }
tooltip { background: #1e1e2c; border: 1px solid rgba(255, 255, 255, 0.09); border-radius: 8px; }
EOF

# --- fuzzel: the start menu ---
cat > $CFG/fuzzel/fuzzel.ini <<'EOF'
[main]
terminal=foot
icon-theme=Papirus-Dark
font=Noto Sans:size=13
prompt="   "
placeholder=Search apps, settings and documents
anchor=bottom
y-margin=70
width=38
lines=10
horizontal-pad=24
vertical-pad=18
inner-pad=10

[colors]
background=1e1e2cf2
text=f2f2f8ff
prompt=7c6cf0ff
placeholder=a9a9bdff
input=f2f2f8ff
match=a99cffff
selection=7c6cf0ff
selection-text=ffffffff
selection-match=ffffffff
border=ffffff22

[border]
width=1
radius=14
EOF

# --- mako: notifications ---
cat > $CFG/mako/config <<'EOF'
font=Noto Sans 11
background-color=#1e1e2cf2
text-color=#f2f2f8
border-color=#7c6cf0
border-size=1
border-radius=10
padding=14
margin=12
default-timeout=6000
anchor=bottom-right
EOF

# --- lock screen ---
cat > $CFG/swaylock/config <<'EOF'
color=0b0b14
image=/usr/share/backgrounds/phantom.png
indicator-radius=90
inside-color=1e1e2c
ring-color=7c6cf0
key-hl-color=a99cff
text-color=f2f2f8
EOF

# --- dark GTK, icons, fonts ---
cat > $CFG/gtk-3.0/settings.ini <<'EOF'
[Settings]
gtk-application-prefer-dark-theme=1
gtk-theme-name=Adwaita-dark
gtk-icon-theme-name=Papirus-Dark
gtk-font-name=Noto Sans 10
EOF
cp $CFG/gtk-3.0/settings.ini $CFG/gtk-4.0/settings.ini

# --- portals (file dialogs, screen sharing) ---
cat > $CFG/xdg-desktop-portal/labwc-portals.conf <<'EOF'
[preferred]
default=gtk
org.freedesktop.impl.portal.Screenshot=wlr
org.freedesktop.impl.portal.ScreenCast=wlr
EOF

# --- keyboard languages: fcitx5 shows the layout in the tray and lists layouts on click ---
cat > $CFG/fcitx5/profile <<'EOF'
[Groups/0]
Name=Default
Default Layout=us
DefaultIM=keyboard-us

[Groups/0/Items/0]
Name=keyboard-us
Layout=

[Groups/0/Items/1]
Name=keyboard-ara
Layout=

[GroupOrder]
0=Default
EOF

cat > $CFG/fcitx5/config <<'EOF'
[Hotkey/TriggerKeys]

[Hotkey/EnumerateForwardKeys]
0=Alt+Shift_L
EOF

# --- installer entry ---
cat > $A/usr/local/bin/phantom-install <<'EOF'
#!/bin/sh
# Opens the official Arch installer in a terminal.
exec foot -T "Install Phantom OS" sh -c 'echo "Phantom OS installer"; echo; sudo archinstall; echo; printf "Press Enter to close"; read _'
EOF
chmod +x $A/usr/local/bin/phantom-install

cat > $A/usr/share/applications/phantom-install.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Install Phantom OS
Comment=Install Phantom OS on this computer
Exec=/usr/local/bin/phantom-install
Icon=system-software-install
Terminal=false
Categories=System;
EOF

echo "Phantom v2 profile ready."
