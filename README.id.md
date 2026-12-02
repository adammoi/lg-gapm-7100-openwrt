# LG GAPM-7100 OpenWrt

[English](README.md) | **Bahasa Indonesia**

Dokumentasi firmware OpenWrt 21.02.0, panduan flashing SPI NOR, konfigurasi WISP 2.4 GHz yang stabil, feed arsip `opkg`, serta panel web ringan opsional untuk **LG GAPM-7100** (Realtek RTL8198C).

## Ringkasan Hardware

| Parameter | Spesifikasi |
| --- | --- |
| Perangkat | LG GAPM-7100 |
| SoC / Arsitektur | Realtek RTL8198C (`mips_24kc`, Dual-Core SMP) |
| SPI NOR Flash | Macronix `MX25L25735FMI` — 32 MB SOP-16 (`U4`, JEDEC ID `C2 20 19`) |
| Wireless | Dual-band 5 GHz (`wlan0`, VHT80) + 2.4 GHz (`wlan1`, HT20) via `rtl8192cd.ko` |
| Firmware | OpenWrt `21.02.0` (`r16279-5cc0535800`, Linux `5.4.143`) |

## Unduh Firmware

Unduh image full dump SPI NOR 32 MB melalui [Releases (`v1.0.0`)](https://github.com/adammoi/lg-gapm-7100-openwrt/releases/tag/v1.0.0):

- **File:** `LG7100-openwrt.BIN` (33.554.432 byte, overlay JFFS2 bersih)
- **SHA-256:** `5aa7985f4f18c1107a177735d75812ded08b709935b7401b938f398cd1daea52`

## Batasan & Peringatan Penting

### Flashing & Hardware
- **Orientasi Pin 1:** Sesuaikan dengan tanda silkscreen PCB CH341A (`25 SPI BIOS`, lekukan IC menghadap tuas ZIF). Posisi terbalik menukar jalur 3.3V dan GND serta berisiko merusak IC flash.
- **Backup terlebih dahulu:** Baca dan verifikasi backup penuh 32 MB firmware bawaan sebelum menghapus isi chip. Backup menyimpan data kalibrasi radio dan alamat MAC perangkat.
- **Verifikasi setelah menulis:** Pastikan hasil Verify di NeoProgrammer cocok 100% sebelum menyalakan router.

### Firmware & Paket
- **Jangan jalankan `sysupgrade` ke OpenWrt 22/23/24 atau image perangkat lain.** Driver wireless proprietary `rtl8192cd.ko` dikompilasi khusus untuk kernel `5.4.143`.
- **Jangan jalankan `opkg upgrade` pada paket inti** (`wpad`, `hostapd`, `base-files`, `libubox`, `kernel`, `kmod-*`). Hanya pasang paket tambahan kompatibel dari feed arsip `21.02.0/mips_24kc`.

### Batasan Driver Wireless (`rtl8192cd.ko`)
- **Jangan menambahkan `mode 'sta'` di `/etc/config/wireless` (atau menu Scan → Join di LuCI).** Kombinasi UCI `sta` dengan `channel 'auto'` dan `HT40` menyebabkan kernel panic dan bootloop. Gunakan `iw` + `/etc/wpa_wwan.conf` melalui `/etc/rc.local`.
- **Pastikan AP root 2.4 GHz (`default_radio1`) tetap aktif** saat menggunakan uplink WISP 2.4 GHz; driver mewajibkan `wlan1` aktif lebih dulu sebelum interface client VXD `wlan1-7` dibuka.
- **Kunci channel `radio1` (`1–13`) dan `HT20`.** Channel 2.4 GHz harus sama dengan channel AP sumber dan tidak boleh diset `auto`.
- **Gunakan WPA2-PSK atau Open pada AP sumber.** Driver `rtl8192cd.ko` membuang elemen `RSNXE` saat pemindaian sehingga handshake WPA3 / WPA2-WPA3-Mixed gagal (`RSNXE mismatch`).
- **Lakukan reboot saat mengganti SSID uplink.** Fungsi `disconnect()` cfg80211 pada driver berupa stub kosong; memulai ulang `wpa_supplicant` saja membuat `wlan1-7` tertahan pada status `DORMANT (NO-CARRIER)`.

## Flashing Menggunakan CH341A

### Skema Kabel Metode Jepit Satu-per-Satu (`25 SPI BIOS` → `MX25L25735FMI`)

Jika menggunakan klip jepit satuan (test hook) tanpa adaptor SOP-16, sambungkan 8 pin pada bagian `25 SPI BIOS` di soket ZIF CH341A (sisi tuas) ke IC `U4` (`MX25L25735FMI`, SOP-16) sesuai diagram berikut. Biarkan pin `3–6` dan `11–14` pada `U4` tidak tersambung.

![Skema Kabel CH341A ke MX25L25735FMI Metode Jepit Satuan](docs/ch341a-mx25l25735fmi-wiring.svg)

| Sinyal | Pin ZIF `25 SPI` CH341A | Pin `MX25L25735FMI` (`U4`) | Warna Kabel di Diagram |
| --- | :---: | :---: | --- |
| `CS#` | Pin 1 | Pin 7 | Biru |
| `SO` (`MISO` / `DO`) | Pin 2 | Pin 8 | Toska |
| `WP#` | Pin 3 | Pin 9 | Ungu |
| `GND` | Pin 4 | Pin 10 | Hitam |
| `SI` (`MOSI` / `DI`) | Pin 5 | Pin 15 | Hijau |
| `SCLK` (`CLK`) | Pin 6 | Pin 16 | Kuning / Amber |
| `HOLD#` | Pin 7 | Pin 1 (titik / `▼`) | Oranye |
| `VCC` (`3.3V`) | Pin 8 | Pin 2 | Merah |

> Warna kabel hanya sebagai panduan visual — pastikan posisi fisik pin sesuai di kedua papan sebelum mencolokkan CH341A ke USB. Jika LED CH341A meredup, jalur `VCC` dan `GND` terbalik; segera cabut USB.

### Langkah Flashing

1. Cabut adaptor daya router dan temukan IC SPI NOR `U4` (`MX25L25735FMI`, SOP-16).
2. Pasang IC ke programmer CH341A 3.3V (jumper pada posisi `1–2`) dengan Pin 1 sesuai penandaan `25 SPI BIOS`.
3. Pada NeoProgrammer, klik **Detect** lalu pilih `MX25L25735E` (`C2 20 19`, 32 MB).
4. Klik **Read IC** → simpan backup bawaan → **Verify IC** hingga 100% cocok.
5. Muat `LG7100-openwrt.BIN` → **Erase** → **Write** → **Verify** hingga 100% cocok.
6. Lepas programmer, sambungkan adaptor daya, dan tunggu 1–2 menit untuk boot pertama.

## Konfigurasi Awal

Hubungkan kabel Ethernet (`192.168.1.1`) melalui SSH:

```sh
# 1. Atur password root
passwd

# 2. Ubah subnet LAN jika router utama juga memakai 192.168.1.0/24
uci set network.lan.ipaddr='192.168.10.1'
uci commit network
/etc/init.d/network restart
```

### Perbaikan Feed `opkg`

Ganti `/etc/opkg/distfeeds.conf` dengan [configs/distfeeds.conf](configs/distfeeds.conf) (mengarahkan feed `mips_24kc` ke `archive.openwrt.org/releases/21.02.0/` dan menonaktifkan feed core yang tidak aktif).

## Instalasi Otomatis (`install.sh`)

[install.sh](install.sh) mengotomatiskan konfigurasi OpenWrt setelah flashing di router. Skrip ini idempoten (aman dijalankan ulang) dan membuat cadangan `.bak` sebelum mengubah file bawaan.

### Perubahan yang Dilakukan `install.sh`
- **Feed paket:** Mengganti `/etc/opkg/distfeeds.conf` dengan URL arsip `21.02.0/mips_24kc` (cadangan: `/etc/opkg/distfeeds.conf.bak`).
- **Jaringan WISP & firewall:** Membuat `network.wwan` (`device=wlan1-7`, `proto=dhcp`, `force_link=1`), menautkan `wwan` dan `wlan1-7` ke zona firewall `wan` dengan NAT (`masq=1`), serta menambah DNS cadangan (`1.1.1.1`, `8.8.8.8`).
- **Keamanan radio 2.4 GHz:** Mengunci `HT20`, channel eksplisit (`1–13`), dan memastikan AP root `default_radio1` tetap aktif di `radio1`.
- **Skrip boot WISP:** Memasang [configs/rc.local](configs/rc.local) ke `/etc/rc.local` (cadangan: `/etc/rc.local.bak`).
- **Panel web opsional:** Memasang `/www/panel/index.html` dan `/www/cgi-bin/panel-api` (terautentikasi `ubus`) serta mengalihkan `/` ke `/panel/` (cadangan: `/www/index.html.luci.bak`; LuCI lengkap tetap ada di `/cgi-bin/luci`).

### Cara Menjalankan

```sh
# 1. Clone repository di PC
git clone https://github.com/adammoi/lg-gapm-7100-openwrt.git
cd lg-gapm-7100-openwrt

# 2. Salin file ke router (opsi -O wajib untuk Dropbear SCP OpenWrt 21.02)
scp -O -r . root@192.168.10.1:/tmp/lg7100

# 3. Jalankan installer di router
ssh root@192.168.10.1 "sh /tmp/lg7100/install.sh && rm -rf /tmp/lg7100"
```

Setelah selesai, buka `http://<ip-router>/panel/`, masuk dengan password `root` OpenWrt, pindai jaringan 2.4 GHz sekitar, pilih SSID tujuan, lalu klik **Simpan & Sambungkan**.

### Mengembalikan Halaman Utama ke LuCI

```sh
rm -rf /www/panel /www/cgi-bin/panel-api
mv /www/index.html.luci.bak /www/index.html
```

### Opsional: Tema LuCI Argon

```sh
opkg update
opkg install luci-compat luci-lib-ipkg
# Pasang luci-theme-argon v2.2.9 (kompatibel OpenWrt 21.02) dan opsional luci-app-argon-config
uci set luci.main.mediaurlbase='/luci-static/argon'
uci commit luci
rm -rf /tmp/luci-indexcache /tmp/luci-modulecache
```

## Pemulihan Failsafe

Jika kesalahan konfigurasi UCI menyebabkan bootloop, IC SPI tidak perlu di-flash ulang:

1. Atur IP statis `192.168.1.2/24` pada antarmuka Ethernet PC.
2. Nyalakan router lalu tekan tombol Reset berulang kali saat LED mulai berkedip hingga kedipan menjadi cepat.
3. Login SSH ke `root@192.168.1.1` (tanpa password) lalu kembalikan konfigurasi wireless:
   ```sh
   mount_root
   uci show wireless
   # Hapus section STA yang bermasalah bila ada, contoh: uci delete wireless.wifinet2
   uci set wireless.radio1.channel='6'
   uci set wireless.radio1.htmode='HT20'
   uci set wireless.default_radio1.disabled='0'
   uci commit wireless
   reboot -f
   ```

## Struktur Repository

```text
.
├── install.sh                    # Instalasi otomatis (WISP, feeds, panel web opsional)
├── docs/
│   └── ch341a-mx25l25735fmi-wiring.svg  # Diagram kabel CH341A ke SOP-16 metode jepit satuan
├── configs/
│   ├── rc.local                  # Bootstrap WISP wlan1-7 anti-bootloop
│   ├── distfeeds.conf            # Feed arsip OpenWrt 21.02.0 (mips_24kc)
│   └── wpa_wwan.conf.example     # Template wpa_supplicant
└── panel/                        # Panel web ringan opsional (EN / ID)
    ├── cgi-bin/panel-api         # Backend CGI JSON terautentikasi ubus
    └── www/
        ├── index.html            # Pengalihan / -> /panel/
        └── panel/index.html      # Antarmuka dashboard mandiri
```

## Lisensi

- Skrip, file konfigurasi, panel web, dan dokumentasi dalam repository ini dilisensikan di bawah [MIT License](LICENSE).
- File binary `LG7100-openwrt.BIN` pada halaman Releases adalah build komunitas OpenWrt 21.02.0 yang didistribusikan apa adanya (*as-is*) mengikuti lisensi masing-masing komponen asalnya (OpenWrt / kernel Linux: GPL-2.0; bootloader vendor dan driver `rtl8192cd.ko` tetap menjadi milik pemegang hak cipta masing-masing).
