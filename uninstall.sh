#!/usr/bin/env bash
# Uninstaller for mt7601u-softap — reverts cleanly to stock kernel mt7601u driver
set -euo pipefail

PKG_NAME="mt7601u-softap"
PKG_VER="0.3.0"
SRC_DEST="/usr/src/${PKG_NAME}-${PKG_VER}"
NM_CONF="/etc/NetworkManager/conf.d/99-mt7601u-softap.conf"
BIN_DEST="/usr/local/bin/mt7601u-softap"
TUI_DEST="/usr/local/bin/mt7601u-softap-tui"

if [[ $EUID -ne 0 ]]; then
    echo "Jalankan uninstaller dengan sudo: sudo $0"
    exit 1
fi

echo "=== [1/4] Menghentikan SoftAP ==="
if command -v mt7601u-softap >/dev/null 2>&1; then
    mt7601u-softap stop 2>/dev/null || true
fi

echo "=== [2/4] Menghapus modul DKMS $PKG_NAME/$PKG_VER ==="
dkms remove "${PKG_NAME}/${PKG_VER}" --all 2>/dev/null || true
rm -rf "$SRC_DEST"
depmod -a

echo "=== [3/4] Menghapus CLI, TUI & konfigurasi NetworkManager ==="
rm -f "$BIN_DEST" "$TUI_DEST" "$NM_CONF"
if systemctl is-active --quiet NetworkManager; then
    nmcli general reload conf 2>/dev/null || systemctl reload NetworkManager 2>/dev/null || true
fi
echo "  (Catatan: /etc/mt7601u-softap.conf dibiarkan jika ingin dipakai lagi; hapus manual bila perlu.)"

echo "=== [4/4] Mengembalikan driver kernel bawaan mt7601u ==="
if [[ -d /sys/module/mt7601u ]]; then
    modprobe -r mt7601u 2>/dev/null || rmmod mt7601u 2>/dev/null || true
fi
modprobe mt7601u

echo
echo "Selesai! Driver kembali ke bawaan kernel:"
modinfo mt7601u | grep -E "^(filename|vermagic):"
