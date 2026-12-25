# mt7601u-softap

**[English](README.md) | [Bahasa Indonesia](README.id.md)**

**Concurrent Wi-Fi Client + Hotspot (STA + AP / Single-Channel Concurrency) & Manager SoftAP TUI/CLI untuk USB Wi-Fi Adapter MediaTek / Ralink MT7601U (`148f:7601`) di Linux.**

Ubah satu dongle USB Wi-Fi MT7601U murah menjadi **SoftAP / Mobile Hotspot ala Windows (Virtual Wi-Fi Miniport)** di Linux — tetap tersambung ke Wi-Fi router utama (`wlan0`) **sekaligus** memancarkan hotspot WPA2-AES (`ap0`) ke HP atau perangkat lain di channel yang sama.

![MT7601U SoftAP Control Center TUI](docs/tui-preview.png)

---

## Latar Belakang

- **Driver bawaan Linux `mt7601u`** hanya membuka mode `managed` (client) dan `monitor` — **tidak ada mode AP/Hotspot sama sekali**.
- **Patch AP native komunitas** (seperti [`veltoscore/mt7601u-ap-dkms`](https://github.com/veltoscore/mt7601u-ap-dkms)) berhasil membuka mode AP tunggal di kernel modern `6.x`/`7.x`, namun belum mengaktifkan mode bersamaan `STA + AP` (`interface combinations are not supported`).
- **Project ini (`mt7601u-softap`)** dibangun di atas `veltoscore/mt7601u-ap-dkms` dengan menambahkan patch **multi-VIF Single-Channel Concurrency ala `mt76x02u`** langsung pada register hardware MT7601U — lengkap dengan **TUI interaktif** tanpa dependensi Python tambahan, **CLI manager**, **QR Code Wi-Fi**, **NAT aman untuk UFW**, serta **DKMS** agar otomatis di-build ulang saat kernel update.

---

## Fitur Utama

| Fitur | Keterangan |
| :--- | :--- |
| **Concurrent STA + AP (SCC)** | Tetap konek ke Wi-Fi (`wlan0`) sekaligus memancarkan hotspot (`ap0`) memakai 1 dongle MT7601U (`148f:7601`) pada channel yang sama. |
| **Fallback Mode AP Tunggal** | Mendukung `--mode ap-only` jika ingin berbagi internet dari kabel LAN/USB tethering atau membuat jaringan lokal tanpa internet. |
| **Native `mac80211` + DKMS** | Terpasang via DKMS (`AUTOINSTALL="yes"`), otomatis di-compile ulang tiap update kernel (teruji di kernel Clang/ThinLTO CachyOS maupun GCC standar). |
| **TUI Interaktif (`mt7601u-softap-tui`)** | Dashboard berbasis Python 3 `curses` (tanpa pip/library tambahan): pantau HP tersambung real-time (Hostname, IP, MAC, bar sinyal, bitrate TX/RX, traffic, uptime), edit pengaturan, dan lihat log live. |
| **QR Code Wi-Fi Langsung di Terminal** | Tekan `[Q]` di TUI untuk memunculkan QR Code (`qrencode`) — tinggal scan pakai kamera HP untuk langsung tersambung. |
| **Aman untuk UFW & `systemd-resolved`** | Otomatis memasang & membersihkan rule `iptables` di atas policy `DROP` UFW, serta mengikat `dnsmasq` khusus ke `ap0` agar tidak bentrok dengan `systemd-resolved` (`127.0.0.53`) maupun Docker. |
| **Uninstall Bersih (`uninstall.sh`)** | Satu perintah untuk menghapus DKMS, CLI, TUI, dan rule NetworkManager, lalu mengembalikan ke driver bawaan kernel. |

---

## Hasil Uji Coba di Hardware Nyata

Diuji langsung di dongle USB **`148f:7601` Ralink/MediaTek MT7601U** (`CachyOS`, Linux **`7.4.0-2-cachyos`**, Clang 23 / ThinLTO, `hostapd 2.12`, `dnsmasq 2.93`, UFW aktif):

- **Uplink (`wlan0`, STA):** `72.2 MBit/s` (MCS 7, Short GI, 20 MHz, Ch 10)
- **Hotspot (`ap0`, AP, WPA2-PSK AES-CCMP):** aktif bersamaan di `phy` dan channel yang sama dengan virtual MAC locally-administered
- **HP Tersambung:** `72.2 MBit/s` TX / `58.5 MBit/s` RX (`~33.9 Mbps` expected throughput), transfer data belasan MB stabil dengan drop <0,3% dan nol warning kernel.

---

## Struktur Repository

```text
mt7601u-softap/
├── driver/                                                   # Source modul kernel DKMS mt7601u yang dipatch (v0.3.0)
├── patches/
│   └── 0001-wifi-mt7601u-add-concurrent-sta-ap-softap-support.patch  # Diff bersih di atas veltoscore/mt7601u-ap-dkms
├── docs/
│   ├── ARCHITECTURE.md                                       # Penjelasan teknis register MAC, multi-VIF & crypto
│   └── tui-preview.png                                       # Preview tampilan TUI
├── mt7601u-softap                                            # Script CLI SoftAP (hostapd + dnsmasq + NAT)
├── mt7601u-softap-tui                                        # Aplikasi TUI interaktif (Python curses + QR Code)
├── install.sh                                                # Installer otomatis (DKMS + CLI + TUI + NetworkManager)
├── uninstall.sh                                              # Uninstaller bersih (balik ke driver bawaan kernel)
├── LICENSE                                                   # GNU General Public License v2.0 (GPL-2.0-only)
├── README.md                                                 # Dokumentasi bahasa Inggris
└── README.id.md                                              # Dokumentasi bahasa Indonesia
```

---

## Prasyarat

- USB Wi-Fi adapter **MediaTek / Ralink MT7601U** (`148f:7601` atau ID USB lain yang didukung `mt7601u`)
- Kernel headers yang sesuai dengan kernel aktif (mis. `linux-cachyos-headers`, `linux-headers`, atau `linux-headers-$(uname -r)`)
- **Secure Boot nonaktif** (atau sudah konfigurasi MOK signing untuk DKMS)
- Paket `dkms`, `hostapd`, `dnsmasq`, `iw`, `iptables`, `python3`, `qrencode` (`install.sh` otomatis memasang dependensi pada Arch/CachyOS, Debian/Ubuntu, dan Fedora)

---

## Instalasi

```bash
git clone https://github.com/cokvrindaa/MT7601U-SoftAP.git
cd MT7601U-SoftAP
sudo ./install.sh
```

> **Catatan:** Pada tahap 5 (`install.sh`), modul `mt7601u` akan di-unload dan di-load ulang dengan versi DKMS hasil patch. Koneksi Wi-Fi akan terputus sekitar 3–5 detik lalu tersambung kembali otomatis lewat NetworkManager.

Verifikasi driver sudah aktif:
```bash
iw list | grep -A 8 -E "Supported interface modes:|valid interface combinations:"
```
Pastikan muncul `* AP` serta `total <= 2, #channels <= 1` (`#{ managed } <= 1, #{ AP } <= 1`).

---

## Cara Pakai

### 1. Mode TUI Interaktif (Paling Gampang)

Cukup jalankan:
```bash
mt7601u-softap
# atau:
mt7601u-softap-tui
```
*(Otomatis meminta `sudo` jika belum dijalankan sebagai root.)*

**Pintasan Keyboard di TUI:**
- **`↑` / `↓` + `Enter`** — Pilih menu
- **`[S]`** — Nyalakan / Matikan Hotspot (toggle)
- **`[R]`** — Restart Hotspot
- **`[E]`** — **Edit Pengaturan** (SSID, Password WPA2, Mode `concurrent`/`ap-only`, Channel, Upstream, Gateway IP/Subnet, DNS) + opsi langsung restart
- **`[Q]`** — Tampilkan **QR Code Wi-Fi** di terminal untuk langsung discan dari kamera HP
- **`[L]`** — **Log Viewer** live (`[1] hostapd`, `[2] dnsmasq`, `[3] kernel`)
- **`[P]`** — Tampilkan / sembunyikan password
- **`[Space]` / `[F5]`** — Refresh manual
- **`[X]` / `Esc`** — Keluar TUI (hotspot tetap aktif di background)

### 2. Mode CLI Langsung

```bash
# Simpan SSID & password default (8–63 karakter)
sudo mt7601u-softap config --ssid "HotspotPC" --password "PasswordKuat123"

# Nyalakan hotspot concurrent (otomatis samakan channel & beacon interval dengan STA)
sudo mt7601u-softap start

# Lihat status driver, daemon, HP tersambung & DHCP lease
sudo mt7601u-softap status

# Lihat log hostapd, dnsmasq, dan kernel
sudo mt7601u-softap logs

# Matikan hotspot & bersihkan ap0 + aturan NAT
sudo mt7601u-softap stop

# Mode AP tunggal (mis. berbagi internet dari LAN atau jaringan lokal offline)
sudo mt7601u-softap start --mode ap-only --channel 6
```

Konfigurasi tersimpan aman di `/etc/mt7601u-softap.conf` (`chmod 600`).

---

## Uninstall / Kembali ke Driver Bawaan

```bash
cd mt7601u-softap
sudo ./uninstall.sh
```
Semua daemon hotspot, modul DKMS `mt7601u-softap`, binary `/usr/local/bin/mt7601u-softap*`, dan aturan NetworkManager akan dibersihkan, lalu driver kernel bawaan `mt7601u` dimuat kembali.

---

## Keterbatasan yang Perlu Diketahui

- **Single-Channel Concurrency (2.4 GHz, 1T1R):** MT7601U hanya memiliki 1 radio 2.4 GHz. Pada mode `concurrent`, channel hotspot **wajib sama** dengan Wi-Fi yang sedang tersambung (otomatis disamakan oleh script), dan airtime dibagi antara uplink dan client hotspot.
- **Tanpa hardware DTIM broadcast/multicast PS buffering:** Chip MT7601U USB tidak memiliki interrupt hardware TBTT/beacondone (alasan utama mengapa driver mainline Linux tidak menyertakan mode AP). Buffering unicast PS tetap jalan lewat `.set_tim`, sedangkan frame broadcast/multicast dikirim langsung lewat EDCA.
- **Update kernel:** DKMS otomatis mem-build ulang modul saat update kernel rutin. Jika di masa depan ada update kernel mayor yang mengubah API internal `mac80211`/`cfg80211`, mungkin perlu penyesuaian kecil pada `driver/`.

---

## Troubleshooting

- **Muncul error `Driver mt7601u yang sedang aktif BELUM mendukung mode AP`:** Modul bawaan kernel masih aktif di RAM. Jalankan `sudo modprobe -r mt7601u && sudo modprobe mt7601u` (atau reboot). Jika Secure Boot aktif, matikan Secure Boot atau sign modul DKMS dengan MOK.
- **HP tersambung tapi tidak ada internet:** Cek `sudo mt7601u-softap status` (pastikan `Upstream` punya default route) dan `sudo mt7601u-softap logs` (cek DHCPACK `dnsmasq` & forwarding DNS).
- **Router Wi-Fi utama berpindah channel:** Restart hotspot (`sudo mt7601u-softap restart` atau tekan `[R]` di TUI) agar `ap0` kembali mengikuti channel `wlan0`.

---

## Kredit & Apresiasi

Project ini tidak mungkin terwujud tanpa kontribusi komunitas open-source Linux wireless:

- **Pembuat & Maintainer Driver Linux `mt7601u`** — **Jakub Kicinski** dan **Felix Fietkau**, serta tabel inisialisasi hardware asli dari Ralink Technology, Inc. (`drivers/net/wireless/mediatek/mt7601u`).
- **Veltos-Core ([`veltoscore/mt7601u-ap-dkms`](https://github.com/veltoscore/mt7601u-ap-dkms))** — Pionir implementasi mode AP native `mac80211`/`nl80211` modern untuk `mt7601u` (perbaikan TSF, engine beacon SRAM, `.set_tim` event-driven, dan kompatibilitas Linux 7.x) yang menjadi fondasi langsung folder `driver/`.
- **Kontributor Linux `mt76` (`mt76x02` / `mt76x0u`)** — **Felix Fietkau**, **Lorenzo Bianconi**, **Stanislaw Gruszka**, dan komunitas OpenWrt / `linux-wireless`, yang arsitektur multi-VIF (`MT_MAC_APC_BSSID`, `MBSS_LOCAL_BIT`, `wiphy->addresses`, serta SW-GTK pada USB)-nya menjadi acuan perluasan concurrent STA+AP di project ini.
- **Ekosistem Userspace Open-Source** — **Jouni Malinen** (`hostapd` / `wpa_supplicant`), **Simon Kelley** (`dnsmasq`), **Kentaro Fukuchi** (`qrencode`), dan para maintainer **DKMS**.
- **Konsep, Pengujian Hardware & Pengembangan** — **cokvrindaa** (pembuat project & pengujian di hardware nyata MT7601U pada CachyOS Linux 7.4), dikembangkan bersama bantuan AI pair-engineering melalui **Google Antigravity**.

---

## Lisensi

Project ini dilisensikan di bawah **GNU General Public License v2.0 (`GPL-2.0-only`)** — lihat file [`LICENSE`](LICENSE). Modul kernel pada [`driver/`](driver/) merupakan turunan dari driver `mt7601u` kernel Linux dan [`veltoscore/mt7601u-ap-dkms`](https://github.com/veltoscore/mt7601u-ap-dkms).
