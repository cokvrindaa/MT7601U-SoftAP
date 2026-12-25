#!/usr/bin/env bash
# Installer for mt7601u-softap (Patched DKMS driver + hostapd + SoftAP CLI)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PKG_NAME="mt7601u-softap"
PKG_VER="0.3.0"
SRC_DEST="/usr/src/${PKG_NAME}-${PKG_VER}"
NM_CONF="/etc/NetworkManager/conf.d/99-mt7601u-softap.conf"
BIN_DEST="/usr/local/bin/mt7601u-softap"
TUI_DEST="/usr/local/bin/mt7601u-softap-tui"
CONF_FILE="/etc/mt7601u-softap.conf"

if [[ $EUID -ne 0 ]]; then
    echo "Jalankan installer dengan sudo: sudo $0"
    exit 1
fi

echo "=== [1/6] Memastikan paket dependensi terpasang (hostapd, dnsmasq, dkms, iw, qrencode) ==="
if command -v pacman >/dev/null 2>&1; then
    pacman -S --needed --noconfirm hostapd dnsmasq dkms iw qrencode
elif command -v apt-get >/dev/null 2>&1; then
    apt-get update
    apt-get install -y hostapd dnsmasq dkms iw qrencode build-essential "linux-headers-$(uname -r)"
    # Prevent system-wide hostapd/dnsmasq daemons from claiming ports on boot
    systemctl disable --now hostapd 2>/dev/null || true
    systemctl disable --now dnsmasq 2>/dev/null || true
elif command -v dnf >/dev/null 2>&1; then
    dnf install -y hostapd dnsmasq dkms iw qrencode "kernel-devel-$(uname -r)"
else
    echo "[WARN] Package manager tidak dikenal. Pastikan hostapd, dnsmasq, dkms, iw, qrencode, dan kernel headers sudah terpasang."
fi

echo "=== [2/6] Menginstall source DKMS ke $SRC_DEST ==="
# Stop hotspot if currently running
if command -v mt7601u-softap >/dev/null 2>&1; then
    mt7601u-softap stop 2>/dev/null || true
fi

# Clean previous versions of our module or conflicting mt7601u-ap DKMS
for old in $(dkms status 2>/dev/null | awk -F'[,:/ ]+' '/^mt7601u-(softap|ap)/ {print $1"/"$2}' | sort -u); do
    echo "  Menghapus DKMS lama: $old"
    dkms remove "$old" --all 2>/dev/null || true
done

rm -rf "$SRC_DEST"
mkdir -p "$SRC_DEST"
cp -a "$SCRIPT_DIR/driver/." "$SRC_DEST/"
rm -f "$SRC_DEST"/*.o "$SRC_DEST"/*.ko "$SRC_DEST"/*.mod* "$SRC_DEST"/.*.cmd "$SRC_DEST"/Module.symvers "$SRC_DEST"/modules.order

echo "=== [3/6] Build & Install modul kernel via DKMS (kernel $(uname -r)) ==="
dkms add -m "$PKG_NAME" -v "$PKG_VER"
dkms build -m "$PKG_NAME" -v "$PKG_VER"
dkms install -m "$PKG_NAME" -v "$PKG_VER" --force
depmod -a

echo "=== [4/6] Memasang CLI '$BIN_DEST', TUI '$TUI_DEST' & aturan unmanaged NetworkManager ==="
install -m 755 "$SCRIPT_DIR/mt7601u-softap" "$BIN_DEST"
install -m 755 "$SCRIPT_DIR/mt7601u-softap-tui" "$TUI_DEST"

mkdir -p "$(dirname "$NM_CONF")"
cat > "$NM_CONF" <<'EOF'
[keyfile]
unmanaged-devices=interface-name:ap0
EOF
if systemctl is-active --quiet NetworkManager; then
    nmcli general reload conf 2>/dev/null || systemctl reload NetworkManager 2>/dev/null || true
fi

# Create default config if not present
if [[ ! -f "$CONF_FILE" ]]; then
    umask 077
    cat > "$CONF_FILE" <<'EOF'
# Konfigurasi mt7601u-softap (permissions 600)
SSID=CachyOS-Hotspot
PASSPHRASE=Hotspot12345
MODE=concurrent
STA_IFACE=auto
AP_IFACE=ap0
UPSTREAM_IFACE=auto
CHANNEL=auto
COUNTRY=
AP_IP=10.42.76.1
DHCP_START=10.42.76.10
DHCP_END=10.42.76.100
SUBNET_CIDR=10.42.76.0/24
DNS_SERVERS=1.1.1.1,8.8.8.8
EOF
    chmod 600 "$CONF_FILE"
fi

echo "=== [5/6] Reload modul kernel mt7601u (Wi-Fi akan putus sebentar ~3-5 detik) ==="
if [[ -d /sys/module/mt7601u ]]; then
    modprobe -r mt7601u || {
        echo "[WARN] Gagal unload mt7601u langsung; coba matikan interface dulu..."
        for dev in /sys/class/net/*; do
            dev="$(basename "$dev")"
            [[ -L "/sys/class/net/$dev/device/driver" ]] || continue
            if [[ "$(basename "$(readlink -f "/sys/class/net/$dev/device/driver")")" == "mt7601u" ]]; then
                ip link set "$dev" down 2>/dev/null || true
            fi
        done
        rmmod mt7601u || modprobe -r mt7601u
    }
fi
modprobe mt7601u

echo "  Menunggu adapter & Wi-Fi tersambung kembali..."
sleep 4

echo "=== [6/6] Verifikasi driver baru ==="
echo "Module path:"
modinfo mt7601u | grep -E "^(filename|vermagic|srcversion):"
LOADED_SRC="$(cat /sys/module/mt7601u/srcversion 2>/dev/null || true)"
DISK_SRC="$(modinfo -F srcversion mt7601u 2>/dev/null || true)"
echo "Loaded srcversion: $LOADED_SRC"
if [[ -n "$DISK_SRC" && "$LOADED_SRC" != "$DISK_SRC" ]]; then
    echo "[WARN] Modul aktif di RAM ($LOADED_SRC) berbeda dari DKMS ($DISK_SRC). Coba reboot atau jalankan: sudo rmmod mt7601u && sudo modprobe mt7601u"
fi
echo
echo "Supported interface modes & combinations:"
iw list | grep -A 8 -E "Supported interface modes:|valid interface combinations:" || true

echo
echo "=================================================================="
echo " INSTALASI SELESAI!"
echo "=================================================================="
echo "Langkah berikutnya:"
echo "  • Buka TUI interaktif (paling gampang!):"
echo "       mt7601u-softap"
echo "  • Atau pakai perintah CLI langsung:"
echo "       sudo mt7601u-softap config --ssid \"HotspotPC\" --password \"rahasia123\""
echo "       sudo mt7601u-softap start"
echo "       sudo mt7601u-softap status"
echo "       sudo mt7601u-softap stop"
echo "=================================================================="
