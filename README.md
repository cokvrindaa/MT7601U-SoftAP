# mt7601u-softap

**[English](README.md) | [Bahasa Indonesia](README.id.md)**

**Concurrent Wi-Fi Client + Hotspot (STA + AP / Single-Channel Concurrency) & SoftAP TUI/CLI Manager for MediaTek / Ralink MT7601U (`148f:7601`) USB Wi-Fi Adapters on Linux.**

Turn a single budget MT7601U USB Wi-Fi dongle into a **Windows Mobile Hotspot / Virtual Wi-Fi Miniport-style SoftAP** on Linux — stay connected to your router over Wi-Fi (`wlan0`) while simultaneously broadcasting a WPA2-AES hotspot (`ap0`) to your phone or other devices on the same channel.

![MT7601U SoftAP Control Center TUI](docs/tui-preview.png)

---

## Why This Project Exists

- **Mainline Linux `mt7601u`** intentionally exposes only `managed` (Station) and `monitor` modes — **no AP mode** at all.
- **Out-of-tree native AP patches** (such as [`veltoscore/mt7601u-ap-dkms`](https://github.com/veltoscore/mt7601u-ap-dkms)) unlocked single-interface AP mode on modern `6.x`/`7.x` kernels, but left multi-interface concurrency (`STA + AP`) disabled (`interface combinations are not supported`).
- **This repository (`mt7601u-softap`)** builds directly on top of `veltoscore/mt7601u-ap-dkms` and brings **`mt76x02u`-style multi-VIF Single-Channel Concurrency** to the MT7601U MAC silicon — paired with a zero-dependency interactive **TUI**, a **CLI manager**, **Wi-Fi QR Code** sharing, **UFW-safe NAT**, and **DKMS** automatic rebuilds across kernel updates.

---

## Key Features

| Feature | Details |
| :--- | :--- |
| **Concurrent STA + AP (SCC)** | Stay connected to Wi-Fi (`wlan0`) and broadcast a hotspot (`ap0`) simultaneously on a single `148f:7601` MT7601U adapter (same channel). |
| **Dedicated AP-Only Fallback** | Switch the dongle into standalone AP mode (`--mode ap-only`) for sharing Ethernet/USB internet or creating an offline local LAN. |
| **Native `mac80211` + DKMS** | Built via DKMS (`AUTOINSTALL="yes"`), automatically rebuilt on kernel upgrades (verified on Clang/ThinLTO CachyOS & standard GCC kernels). |
| **Interactive TUI (`mt7601u-softap-tui`)** | Pure Python 3 `curses` dashboard — zero extra Python packages needed. Live client list (Hostname, IP, MAC, signal bars, TX/RX rate, traffic, uptime), settings editor, and live log viewer. |
| **Instant Phone Join via QR Code** | Built-in terminal Wi-Fi QR Code modal (`qrencode`) — scan from Android/iOS camera to join immediately. |
| **UFW & `systemd-resolved` Friendly** | Automatically inserts/cleans tagged `iptables` rules above UFW's `DROP` policy and binds `dnsmasq` strictly to `ap0` so it never conflicts with `systemd-resolved` (`127.0.0.53`) or Docker. |
| **Clean Revert (`uninstall.sh`)** | One command removes DKMS, CLI, TUI, and NetworkManager rules, restoring the stock kernel `mt7601u` driver cleanly. |

---

## Real-World Hardware Verification

Tested on real **`148f:7601` Ralink/MediaTek MT7601U** USB hardware (`CachyOS`, Linux **`7.4.0-2-cachyos`**, Clang 23 / ThinLTO, `hostapd 2.12`, `dnsmasq 2.93`, UFW enabled):

- **Uplink (`wlan0`, STA):** `72.2 MBit/s` (MCS 7, Short GI, 20 MHz, Ch 10)
- **Hotspot (`ap0`, AP, WPA2-PSK AES-CCMP):** running concurrently on the exact same `phy` & channel with a locally-administered virtual MAC
- **Connected Smartphone:** `72.2 MBit/s` TX / `58.5 MBit/s` RX (`~33.9 Mbps` expected throughput), sustained multi-megabyte transfer with <0.3% TX failures and zero kernel warnings.

---

## Repository Structure

```text
mt7601u-softap/
├── driver/                                                   # Patched mt7601u DKMS kernel module (v0.3.0)
├── patches/
│   └── 0001-wifi-mt7601u-add-concurrent-sta-ap-softap-support.patch  # Clean diff over veltoscore/mt7601u-ap-dkms
├── docs/
│   ├── ARCHITECTURE.md                                       # Hardware registers, multi-VIF & crypto deep dive
│   └── tui-preview.png                                       # TUI dashboard screenshot
├── mt7601u-softap                                            # Bash CLI SoftAP manager (hostapd + dnsmasq + NAT)
├── mt7601u-softap-tui                                        # Interactive Python curses TUI + QR Code modal
├── install.sh                                                # Automated DKMS + CLI + TUI + NetworkManager installer
├── uninstall.sh                                              # Clean uninstaller (reverts to stock kernel module)
├── LICENSE                                                   # GNU General Public License v2.0 (GPL-2.0-only)
├── README.md                                                 # English documentation
└── README.id.md                                              # Indonesian documentation
```

---

## Prerequisites

- A **MediaTek / Ralink MT7601U** USB Wi-Fi adapter (`148f:7601` or compatible USB ID supported by `mt7601u`)
- Kernel headers matching your running kernel (e.g., `linux-headers`, `linux-cachyos-headers`, `linux-headers-$(uname -r)`)
- **Secure Boot disabled** (or MOK signing configured for DKMS modules)
- `dkms`, `hostapd`, `dnsmasq`, `iw`, `iptables`, `python3`, `qrencode` (`install.sh` automatically installs missing packages on Arch/CachyOS, Debian/Ubuntu, and Fedora)

---

## Installation

```bash
git clone https://github.com/cokvrindaa/MT7601U-SoftAP.git
cd MT7601U-SoftAP
sudo ./install.sh
```

> **Note:** During step 5 of `install.sh`, the `mt7601u` kernel module is unloaded and reloaded with the newly built DKMS module. Your Wi-Fi connection will briefly disconnect for ~3–5 seconds and reconnect automatically via NetworkManager.

Verify the patched driver is active:
```bash
iw list | grep -A 8 -E "Supported interface modes:|valid interface combinations:"
```
Expected output includes `* AP` and `total <= 2, #channels <= 1` with `#{ managed } <= 1, #{ AP } <= 1`.

---

## Usage

### 1. Interactive TUI (Recommended)

Simply run:
```bash
mt7601u-softap
# or:
mt7601u-softap-tui
```
*(Automatically invokes `sudo` if not already running as root.)*

**Keyboard Shortcuts inside the TUI:**
- **`↑` / `↓` + `Enter`** — Navigate and select actions
- **`[S]`** — Toggle **Start / Stop** Hotspot
- **`[R]`** — **Restart** Hotspot
- **`[E]`** — **Edit Settings** (SSID, WPA2 password, Mode `concurrent`/`ap-only`, Channel, Upstream interface, Gateway IP/Subnet, DNS) with an instant restart prompt
- **`[Q]`** — Display **Wi-Fi QR Code** in the terminal (scan directly with your phone)
- **`[L]`** — Live **Log Viewer** (`[1] hostapd`, `[2] dnsmasq`, `[3] kernel`)
- **`[P]`** — Show / hide password on the dashboard
- **`[Space]` / `[F5]`** — Refresh status immediately
- **`[X]` / `Esc`** — Exit TUI (hotspot continues running in the background)

### 2. CLI Commands

```bash
# Save default SSID & WPA2 password (8–63 characters)
sudo mt7601u-softap config --ssid "MyHotspot" --password "StrongPassword123"

# Start concurrent Wi-Fi + Hotspot (auto-matches STA channel & beacon interval)
sudo mt7601u-softap start

# Check driver capability, daemon status, connected phones & DHCP leases
sudo mt7601u-softap status

# View hostapd, dnsmasq, and kernel logs
sudo mt7601u-softap logs

# Stop hotspot and clean up virtual interface ap0 & NAT rules
sudo mt7601u-softap stop

# Standalone AP-only mode (e.g., sharing Ethernet or offline local network)
sudo mt7601u-softap start --mode ap-only --channel 6
```

Configuration is stored in `/etc/mt7601u-softap.conf` (`chmod 600`).

---

## Uninstall / Revert to Stock Driver

```bash
cd mt7601u-softap
sudo ./uninstall.sh
```
This stops any active hotspot, removes the `mt7601u-softap` DKMS module, cleans up `/usr/local/bin/mt7601u-softap*` and NetworkManager unmanaged rules, and reloads the stock kernel `mt7601u` driver.

---

## How It Works (Summary)

1. **Multi-VIF Hardware Mapping:** Mirrors the sibling `mt76x02u` architecture — `STATION` uses `bssidx 8..15` with upstream BSSID tracked in `MT_MAC_APC_BSSID_L/H` (`MT_MAC_APC_BSSID0_H_EN`), while `AP` uses `bssidx 0..7` with a locally-administered MAC (`wiphy->addresses[1]`) matched via `MT_MAC_BSSID_DW1` (`MBSS_MODE = 3 | MBSS_LOCAL_BIT`).
2. **Beacon Slot & Scan Safety:** Since at most 1 AP interface is allowed, beacons always use SRAM slot 0 (`0xc000`, `MBEACON_N = 0`). During STA background scans (`sw_scan_start` / `sw_scan_complete`), `MT_BEACON_TIME_CFG_BEACON_TX` is paused so beacons are never leaked onto off-channel frequencies.
3. **Crypto Split (HW PTK + SW GTK):** Pairwise (unicast) keys remain hardware-accelerated per-STA in WCID slots (`1..110`), while group keys (GTK) return `-EOPNOTSUPP` to let `mac80211` handle broadcast/multicast encryption in software (avoiding known MT7601U/MT76x0 multi-VIF HW GTK corruption).

See [`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md) and [`patches/0001-wifi-mt7601u-add-concurrent-sta-ap-softap-support.patch`](patches/0001-wifi-mt7601u-add-concurrent-sta-ap-softap-support.patch) for full technical details.

---

## Known Limitations

- **Single-Channel Concurrency only (2.4 GHz, 1T1R):** MT7601U has a single 2.4 GHz radio. In `concurrent` mode, the hotspot **must** run on the exact same channel as your connected Wi-Fi (`mt7601u-softap` auto-detects and matches it), and airtime is shared between uplink and hotspot clients.
- **No hardware DTIM broadcast/multicast PS buffering:** MT7601U over USB lacks a hardware TBTT/beacondone interrupt (which is why upstream Linux `mt7601u` intentionally excludes AP mode). Unicast power-save buffering works via `.set_tim`; broadcast/multicast frames are sent immediately over EDCA.
- **Kernel updates:** DKMS automatically rebuilds the module on minor/point kernel upgrades. Future major kernel updates that change internal `mac80211`/`cfg80211` APIs may require minor source adjustments.

---

## Troubleshooting

- **`Driver mt7601u yang sedang aktif BELUM mendukung mode AP`**: The stock kernel module is still loaded in RAM. Reload it with `sudo modprobe -r mt7601u && sudo modprobe mt7601u` (or reboot). If Secure Boot is enabled, disable it or sign the DKMS module with a MOK key.
- **Phone connects but has no internet:** Check `sudo mt7601u-softap status` (verify `Upstream` interface has a default route) and `sudo mt7601u-softap logs` (check `dnsmasq` DHCPACK and DNS forwarding).
- **Wi-Fi router changes channel:** Restart the hotspot (`sudo mt7601u-softap restart` or `[R]` in the TUI) so `ap0` re-syncs to the new STA channel.

---

## Credits & Acknowledgments

This project stands on the shoulders of the open-source Linux wireless community:

- **Linux Kernel `mt7601u` Driver Authors & Maintainers** — **Jakub Kicinski** and **Felix Fietkau**, along with original Ralink Technology, Inc. register initialization tables (`drivers/net/wireless/mediatek/mt7601u`).
- **Veltos-Core ([`veltoscore/mt7601u-ap-dkms`](https://github.com/veltoscore/mt7601u-ap-dkms))** — For pioneering modern native `mac80211`/`nl80211` AP mode support on `mt7601u` (TSF fixes, SRAM beacon engine, event-driven `.set_tim`, and Linux 7.x compatibility) that forms the direct base of `driver/`.
- **Linux `mt76` (`mt76x02` / `mt76x0u`) Contributors** — **Felix Fietkau**, **Lorenzo Bianconi**, **Stanislaw Gruszka**, and the OpenWrt / `linux-wireless` community, whose multi-VIF `MT_MAC_APC_BSSID`, `MBSS_LOCAL_BIT`, `wiphy->addresses`, and USB SW-GTK patterns inspired the concurrent STA+AP extension.
- **Userspace Open-Source Tools** — **Jouni Malinen** (`hostapd` / `wpa_supplicant`), **Simon Kelley** (`dnsmasq`), **Kentaro Fukuchi** (`qrencode`), and the **DKMS** maintainers.
- **Project Concept, Hardware Testing & Engineering** — **cokvrindaa** (project author & real-hardware validation on MT7601U / CachyOS Linux 7.4), developed with AI pair-engineering assistance via **Google Antigravity**.

---

## License

This project is licensed under the **GNU General Public License v2.0 (`GPL-2.0-only`)** — see [`LICENSE`](LICENSE) for the full text. The kernel driver in [`driver/`](driver/) is derived from the Linux kernel `mt7601u` driver and [`veltoscore/mt7601u-ap-dkms`](https://github.com/veltoscore/mt7601u-ap-dkms).
