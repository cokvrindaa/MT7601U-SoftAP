# Technical Architecture — MT7601U Concurrent STA+AP (SoftAP)

This document explains how `mt7601u-softap` enables **Single-Channel Concurrency (1× STATION + 1× AP)** on MediaTek/Ralink **MT7601U** (`148f:7601`) USB hardware, mirroring both Windows Mobile Hotspot (Virtual Wi-Fi Miniport) behavior and the sibling Linux `mt76x02u` multi-VIF architecture.

---

## 1. Why Concurrent STA+AP Works on MT7601U Silicon

Although mainline Linux `mt7601u` exposes only `STATION` + `monitor` (and `veltoscore/mt7601u-ap-dkms` exposes single-VIF `AP`), the MT7601U shares the **MediaTek RLT MAC** register block with the `mt76x0` / `mt76x2` family (`mt76x02u`). Its hardware already contains:

| Hardware Block | Register(s) | Role in Concurrent STA + AP |
| :--- | :--- | :--- |
| Primary Station MAC | `MT_MAC_ADDR_DW0` (`0x1008`), `MT_MAC_ADDR_DW1` (`0x100c`) | Holds base EEPROM MAC (`wlan0` STA) with `U2ME_MASK = 0xff` for hardware ACK generation. |
| Multi-BSSID (MBSS) | `MT_MAC_BSSID_DW0` (`0x1010`), `MT_MAC_BSSID_DW1` (`0x1014`) | Programmed with `MBSS_MODE = 3` (8 AP + 8 STA) + `MT_MAC_BSSID_DW1_MBSS_LOCAL_BIT` (`BIT(21)`), allowing HW to match and auto-ACK locally-administered virtual AP MACs derived from byte 0 (`addr[0] \|= 0x02`). |
| AP-Client BSSID Table | `MT_MAC_APC_BSSID_L/H` (`0x1090+`), `MT_MAC_APC_BSSID0_H_EN` (`BIT(16)`) | Tracks the upstream router's BSSID for the STA interface (`bssidx 8..15`) while `MT_MAC_BSSID_DW0/DW1` serves the AP MBSS space (`bssidx 0..7`). |
| Hardware Beacon SRAM | `MT_BEACON_BASE` (`0xc000`), `MT_BCN_OFFSET(0..3)` (`0x041c`) | Because `mt7601u_if_comb` caps active AP interfaces at 1, `MBEACON_N` stays `0` and AP beacons are always written to SRAM slot 0 (`0xc000`), regardless of `mvif->idx`. |
| Hardware TSF & Beacon Engine | `MT_BEACON_TIME_CFG` (`0x1114`) | Runs in free-running AP mode (`SYNC_MODE = 3`, `TIMER_EN \| TBTT_EN \| BEACON_TX`) while AP beaconing is active; cleanly restores STA TSF sync (`SYNC_MODE = 1`, `BEACON_TX = 0`) when AP stops. |
| Per-Station WCID Table | `MT_WCID_ADDR` (`0x1800`), `MT_WCID_ATTR` (`0xa800`), `MT_WCID_KEY` (`0x8000`) | 128 hardware WCIDs: `0` reserved for mcast, `1..110` for dynamic peer STAs (both upstream router on `wlan0` and connected phones on `ap0`), `111..126` reserved for `GROUP_WCID(0..15)`. |

---

## 2. Driver Changes Summary (`patches/0001-...patch`)

All multi-VIF changes live cleanly in 4 files on top of `veltoscore/mt7601u-ap-dkms`:

1. **`init.c` & `mt7601u.h`**
   - Registers `mt7601u_if_comb`: `max_interfaces = 2` (`1× STATION + 1× AP`), `num_different_channels = 1`, `beacon_int_infra_match = true`.
   - Populates `wiphy->addresses` with 8 hardware-compatible MBSS MACs (`dev->macaddr_list[]`, matching `mt76x02_config_mac_addr_list()`).
   - Sets `IEEE80211_HW_NEEDS_UNIQUE_STA_ADDR` so the same peer MAC cannot collide across VIFs in the hardware WCID table.
   - Initializes `MT_BCN_BYPASS_MASK` and `MT_MAC_APC_BSSID_L/H(0)` to zero during hardware init.
   - Tracks `vif_mask`, `sta_vif`, `ap_vif`, `sta_bssid`, `sta_beacon_int`, and `sta_assoc`.

2. **`main.c`**
   - **`mt7601u_add_interface()` / `mt7601u_remove_interface()`:** Assigns `bssidx 0..7` for AP and `bssidx 8..15` for STA, preserves `dev->macaddr` once any VIF is active, preserves STA `dev->ap_bssid` (for `freq_cal`) when adding AP, and cleanly restores single-STA registers when AP is removed.
   - **`mt76_wcid_alloc()`:** Caps peer WCIDs at `110` so they never overlap with `GROUP_WCID(0..15)` (`126..111`).
   - **`mt7601u_set_key()`:** Returns `-EOPNOTSUPP` for non-pairwise (GTK) keys, matching upstream `mt76x02` (`/* MT76x0 GTK offloading does not work with more than one VIF */`). Unicast PTK remains hardware-accelerated; broadcast/multicast GTK is encrypted/decrypted in `mac80211` software crypto (routed on TX via `dev->mon_wcid` with `WIV = 1` to avoid hardware double encryption).
   - **`mt7601u_sw_scan()` / `mt7601u_sw_scan_complete()`:** Pauses `MT_BEACON_TIME_CFG_BEACON_TX` during off-channel STA scans and re-enables it on scan completion so AP beacons never leak onto neighbor channels.

3. **`mac.c`**
   - **`mt7601u_mac_config_bssid_regs()`:** Centralizes register programming across idle, STA-only (stock behavior), AP-only (`veltoscore` behavior), and concurrent STA+AP (`MBSS_MODE = 3 | MBSS_LOCAL_BIT` + `MT_MAC_APC_BSSID`).
   - **`mt7601u_mac_write_beacon()` / `mt7601u_mac_clear_beacon()`:** Always target beacon slot 0 (`dev->beacon_offsets[0]`).
   - **`mt7601u_mac_config_tsf()` / `mt7601u_mac_set_beacon_enable()`:** Ensures `BEACON_TX` is cleared in STA sync mode and restores STA TSF sync when AP beaconing stops while STA remains associated.

---

## 3. Userspace Stack (`mt7601u-softap` & `mt7601u-softap-tui`)

1. **Virtual Interface Creation:** Computes `ap0`'s MAC as `base_mac[0] |= 0x02` (matching `wiphy->addresses[1]`, `mvif->idx = 1`) and creates it via `iw dev <sta_iface> interface add ap0 type __ap addr <ap_mac>`.
2. **NetworkManager Coexistence:** Installs `/etc/NetworkManager/conf.d/99-mt7601u-softap.conf` (`unmanaged-devices=interface-name:ap0`) so NetworkManager manages `wlan0` undisturbed without interfering with `ap0`.
3. **Channel & Beacon Interval Sync:** Reads active `channel` and `beacon int` from `iw dev <sta_iface>` and generates `/run/mt7601u-softap/hostapd.conf` (`WPA2-PSK AES-CCMP`, HT20) on the exact matching channel and beacon interval.
4. **Isolated DHCP & DNS:** Launches a dedicated `dnsmasq` bound strictly with `interface=ap0`, `listen-address=<AP_IP>`, `bind-interfaces`, `except-interface=lo`, and `no-resolv` (avoiding both `127.0.0.53` `systemd-resolved` port conflicts and `ignoring nameserver 127.0.0.53` forwarding loops).
5. **UFW-Safe NAT & Forwarding:** Enables `net.ipv4.ip_forward=1` and inserts tagged rules (`--comment mt7601u-softap`) at index 1 of `INPUT` (DHCP/DNS/ICMP on `ap0`) and `FORWARD` (`ap0 <-> upstream`), plus `POSTROUTING MASQUERADE` and `TCPMSS --clamp-mss-to-pmtu`. On `stop`, every tagged rule is removed cleanly without altering UFW or Docker chains.

---

## 4. Upstream Status Note

Upstream Linux `mt7601u` intentionally omits AP mode (as noted by maintainer Jakub Kicinski in `linux-wireless` reviews of `veltoscore`'s AP series) because MT7601U USB hardware lacks a hardware TBTT/beacondone interrupt required for strict IEEE 802.11 DTIM broadcast/multicast power-save buffering. Accordingly, this project is maintained strictly as an **out-of-tree DKMS** driver for desktop/home/lab hotspot use — please do not re-submit it to `linux-wireless`.
