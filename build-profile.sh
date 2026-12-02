#!/usr/bin/env bash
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
sed -i '/^file_permissions=(/a\  ["/etc/sudoers.d/10-phantom"]="0:0:440"' $P/profiledef.sh

echo phantom > $A/etc/hostname
cat > $A/etc/os-release <<'EOF'
NAME="Phantom OS"
PRETTY_NAME="Phantom OS"
ID=phantom
ID_LIKE=arch
BUILD_ID=rolling
ANSI_COLOR="38;2;124;108;240"
EOF

# ---------- 2. Boot menu: names, quiet splash, hidden menu, short timeout ----------
for f in $P/syslinux/*.cfg $P/grub/*.cfg $P/efiboot/loader/entries/*.conf; do
  [ -f "$f" ] || continue
  sed -i 's/archisobasedir=%INSTALL_DIR%/archisobasedir=%INSTALL_DIR% quiet splash loglevel=3/g; s/Arch Linux/Phantom OS/g' "$f"
  sed -i 's/^TIMEOUT .*/TIMEOUT 20/; s/^set timeout=.*/set timeout=3/' "$f"
done
[ -f $P/efiboot/loader/loader.conf ] && sed -i 's/^timeout .*/timeout 3/' $P/efiboot/loader/loader.conf || true
# BIOS: show only the Phantom splash image, the menu appears if a key is pressed
[ -f $P/syslinux/archiso-head.cfg ] && sed -i '/^MENU TITLE/a MENU HIDDEN' $P/syslinux/archiso-head.cfg || true

# ---------- 3. Packages (KDE Plasma) ----------
cat >> $P/packages.x86_64 <<'EOF'
xorg-server
xf86-input-libinput
mesa
plasma-desktop
plasma-workspace
kwin
systemsettings
kscreen
plasma-nm
plasma-pa
powerdevil
kde-gtk-config
breeze
breeze-gtk
xdg-desktop-portal-kde
dolphin
konsole
kwrite
sddm
plymouth
papirus-icon-theme
noto-fonts
ttf-dejavu
firefox
networkmanager
pipewire
pipewire-pulse
wireplumber
sudo
zram-generator
earlyoom
power-profiles-daemon
discover
flatpak
packagekit-qt6
haruna
elisa
gwenview
ark
EOF

# Heavy apps (office suite). Set FULL_APPS=false for a lighter ISO.
if [ "${FULL_APPS:-true}" = "true" ]; then
cat >> $P/packages.x86_64 <<'EOF'
libreoffice-fresh
libreoffice-fresh-ar
EOF
fi

# ---------- 4. Plymouth: hook + theme ----------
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

# ---------- 5. Generated art: logo, spinner, boot splash, wallpaper, start icon ----------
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

# Bootloader splash (replaces the Arch Linux image)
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

# ---------- 6. Login (SDDM autologin), live user, services ----------
mkdir -p $A/etc/sddm.conf.d $A/etc/sudoers.d $A/etc/systemd/system/multi-user.target.wants

cat > $A/etc/sddm.conf.d/10-phantom.conf <<'EOF'
[Autologin]
User=phantom
Session=plasma
Relogin=false
EOF

echo '%wheel ALL=(ALL:ALL) NOPASSWD: ALL' > $A/etc/sudoers.d/10-phantom

cat > $A/etc/systemd/system/phantom-setup.service <<'EOF'
[Unit]
Description=Create the Phantom live user
Before=display-manager.service
After=local-fs.target

[Service]
Type=oneshot
ExecStart=/bin/sh -c 'id phantom >/dev/null 2>&1 || { groupadd -f autologin; useradd -m -G wheel,autologin,audio,video,storage -s /bin/bash phantom; passwd -d phantom; }'

[Install]
WantedBy=multi-user.target
EOF

cat > $A/etc/systemd/zram-generator.conf <<'EOF'
[zram0]
zram-size = min(ram / 2, 4096)
compression-algorithm = zstd
swap-priority = 100
EOF

ln -sf /etc/systemd/system/phantom-setup.service $A/etc/systemd/system/multi-user.target.wants/phantom-setup.service
ln -sf /usr/lib/systemd/system/NetworkManager.service $A/etc/systemd/system/multi-user.target.wants/NetworkManager.service
ln -sf /usr/lib/systemd/system/earlyoom.service $A/etc/systemd/system/multi-user.target.wants/earlyoom.service
ln -sf /usr/lib/systemd/system/sddm.service $A/etc/systemd/system/display-manager.service
ln -sf /usr/lib/systemd/system/graphical.target $A/etc/systemd/system/default.target

# ---------- 6b. Performance tuning (all enabled automatically) ----------
mkdir -p $A/etc/sysctl.d $A/etc/udev/rules.d $A/etc/modules-load.d \
         $A/etc/systemd/system.conf.d $A/etc/systemd/journald.conf.d $A/etc/systemd/system/timers.target.wants

echo zram > $A/etc/modules-load.d/zram.conf

cat > $A/etc/sysctl.d/99-phantom.conf <<'EOF'
# zram is fast, so prefer it over dropping the file cache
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

ln -sf /usr/lib/systemd/system/power-profiles-daemon.service $A/etc/systemd/system/multi-user.target.wants/power-profiles-daemon.service
ln -sf /usr/lib/systemd/system/fstrim.timer $A/etc/systemd/system/timers.target.wants/fstrim.timer

# Flathub for the app store (Discover), added once the network is up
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
ln -sf /etc/systemd/system/phantom-flathub.service $A/etc/systemd/system/multi-user.target.wants/phantom-flathub.service

# ---------- 7. Plasma look: dark, Windows 11 style layout ----------
mkdir -p $CFG $SKEL/Desktop

cat > $CFG/kdeglobals <<'EOF'
[General]
ColorScheme=BreezeDark
font=Noto Sans,10,-1,5,50,0,0,0,0,0

[Icons]
Theme=Papirus-Dark

[KDE]
LookAndFeelPackage=org.phantom.desktop
widgetStyle=Breeze
EOF

cat > $CFG/kwinrc <<'EOF'
[org.kde.kdecoration2]
ButtonsOnLeft=
ButtonsOnRight=IAX
library=org.kde.breeze
theme=Breeze

[Plugins]
blurEnabled=true
EOF

cat > $CFG/baloofilerc <<'EOF'
[Basic Settings]
Indexing-Enabled=false
EOF

cat > $CFG/ksplashrc <<'EOF'
[KSplash]
Engine=none
Theme=None
EOF

cat > $CFG/kscreenlockerrc <<'EOF'
[Daemon]
Autolock=false
LockOnResume=false
EOF

# Keyboard layouts for the language indicator in the tray: English + Arabic, Alt+Shift switches.
cat > $CFG/kxkbrc <<'EOF'
[Layout]
DisplayNames=,
LayoutList=us,ara
Use=true
VariantList=,
SwitchMode=Global
ResetOldOptions=true
Options=grp:alt_shift_toggle
EOF

# Default desktop layout: floating bottom panel, icons centered.
# Right side (Windows 11 style): language indicator, then Wi-Fi / volume / brightness side by side, then the clock.
LAYOUT=$(cat <<'EOF'
var panel = new Panel;
panel.location = "bottom";
panel.height = 50;
panel.floating = true;

panel.addWidget("org.kde.plasma.panelspacer");

var start = panel.addWidget("org.kde.plasma.kickoff");
start.currentConfigGroup = ["General"];
start.writeConfig("icon", "/usr/share/pixmaps/phantom-start.png");

var tasks = panel.addWidget("org.kde.plasma.icontasks");
tasks.currentConfigGroup = ["General"];
tasks.writeConfig("launchers", ["applications:org.kde.dolphin.desktop", "applications:org.kde.konsole.desktop", "applications:firefox.desktop"]);

panel.addWidget("org.kde.plasma.panelspacer");

// System tray: only keyboard layout, Wi-Fi, volume and brightness, in one row.
var tray = panel.addWidget("org.kde.plasma.systemtray");
var trayId = tray.readConfig("SystrayContainmentId");
if (trayId) {
    var sys = desktopById(trayId);
    sys.currentConfigGroup = ["General"];
    var items = "org.kde.plasma.keyboardlayout,org.kde.plasma.networkmanagement,org.kde.plasma.volume,org.kde.plasma.brightness";
    sys.writeConfig("extraItems", items);
    sys.writeConfig("shownItems", items);
    sys.writeConfig("hiddenItems", "");
    sys.writeConfig("scaleIconsToFit", true);
}

var clock = panel.addWidget("org.kde.plasma.digitalclock");
clock.currentConfigGroup = ["Appearance"];
clock.writeConfig("showDate", true);
clock.writeConfig("dateDisplayFormat", "BelowTime");

var desktops = desktopsForActivity(currentActivity());
for (var i = 0; i < desktops.length; i++) {
    var d = desktops[i];
    d.wallpaperPlugin = "org.kde.image";
    d.currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    d.writeConfig("Image", "file:///usr/share/backgrounds/phantom.png");
}
EOF
)
# IMPORTANT: files in airootfs are copied BEFORE packages are installed, so we must never
# ship a file that a package also owns. We create our own Look-and-Feel package instead.
LNF=$A/usr/share/plasma/look-and-feel/org.phantom.desktop
mkdir -p $LNF/contents/layouts
printf '%s\n' "$LAYOUT" > $LNF/contents/layouts/org.kde.plasma.desktop-layout.js
cat > $LNF/metadata.json <<'EOF'
{
  "KPlugin": {
    "Authors": [{ "Name": "Phantom OS" }],
    "Id": "org.phantom.desktop",
    "Name": "Phantom",
    "Description": "Phantom OS desktop",
    "License": "GPL-3.0",
    "Version": "1.0"
  },
  "KPackageStructure": "Plasma/LookAndFeel"
}
EOF
cat > $LNF/contents/defaults <<'EOF'
[kdeglobals][General]
ColorScheme=BreezeDark

[kdeglobals][KDE]
widgetStyle=Breeze

[kdeglobals][Icons]
Theme=Papirus-Dark
EOF
mkdir -p $A/usr/share/plasma/shells/org.kde.plasma.desktop/contents
printf '%s\n' "$LAYOUT" > $A/usr/share/plasma/shells/org.kde.plasma.desktop/contents/layout.js

cat > $SKEL/Desktop/install-phantom.desktop <<'EOF'
[Desktop Entry]
Type=Application
Name=Install Phantom OS
Exec=konsole -e sudo archinstall
Icon=system-software-install
Terminal=false
EOF
chmod +x $SKEL/Desktop/install-phantom.desktop

echo "Phantom profile ready."
