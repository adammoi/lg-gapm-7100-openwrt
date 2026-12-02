# LG GAPM-7100 OpenWrt

**English** | [Bahasa Indonesia](README.id.md)

OpenWrt 21.02.0 firmware documentation, SPI NOR flashing guide, stable 2.4 GHz WISP configuration, `opkg` archive feeds, and an optional lightweight web panel for the **LG GAPM-7100** (Realtek RTL8198C).

## Hardware Overview

| Parameter | Specification |
| --- | --- |
| Device | LG GAPM-7100 |
| SoC / Architecture | Realtek RTL8198C (`mips_24kc`, Dual-Core SMP) |
| SPI NOR Flash | Macronix `MX25L25735FMI` — 32 MB SOP-16 (`U4`, JEDEC ID `C2 20 19`) |
| Wireless | Dual-band 5 GHz (`wlan0`, VHT80) + 2.4 GHz (`wlan1`, HT20) via `rtl8192cd.ko` |
| Firmware | OpenWrt `21.02.0` (`r16279-5cc0535800`, Linux `5.4.143`) |

## Firmware Image

Download the 32 MB full SPI NOR flash image from [Releases (`v1.0.0`)](https://github.com/adammoi/lg-gapm-7100-openwrt/releases/tag/v1.0.0):

- **File:** `LG7100-openwrt.BIN` (33,554,432 bytes, clean JFFS2 overlay)
- **SHA-256:** `5aa7985f4f18c1107a177735d75812ded08b709935b7401b938f398cd1daea52`

## Important Limitations & Warnings

### Flashing & Hardware
- **Pin 1 orientation:** Match the CH341A PCB silkscreen (`25 SPI BIOS`, IC notch toward the ZIF lever). Reversed orientation swaps 3.3V and GND and may damage the flash IC.
- **Backup first:** Read and verify a full 32 MB backup of the stock flash before erasing. It contains device-specific calibration data and MAC addresses.
- **Verify after write:** Always verify 100% match in NeoProgrammer before powering the router on.

### Firmware & Packages
- **Do not `sysupgrade` to OpenWrt 22/23/24 or other device images.** The proprietary `rtl8192cd.ko` wireless driver is compiled specifically for kernel `5.4.143`.
- **Do not run `opkg upgrade` on core packages** (`wpad`, `hostapd`, `base-files`, `libubox`, `kernel`, `kmod-*`). Only install compatible user-space packages from the `21.02.0/mips_24kc` archive feeds.

### Wireless Driver (`rtl8192cd.ko`) Constraints
- **Do not configure `mode 'sta'` in `/etc/config/wireless` (or LuCI Scan → Join).** UCI `sta` combined with `channel 'auto'` and `HT40` causes a kernel panic and bootloop. Use `iw` + `/etc/wpa_wwan.conf` via `/etc/rc.local` instead.
- **Keep the 2.4 GHz root AP (`default_radio1`) enabled** when using 2.4 GHz WISP uplink; the driver requires `wlan1` to be up before opening VXD client interface `wlan1-7`.
- **Lock `radio1` channel (`1–13`) and `HT20`.** The 2.4 GHz channel must match the upstream AP channel and must not be set to `auto`.
- **Use WPA2-PSK or Open on the upstream AP.** `rtl8192cd.ko` strips `RSNXE` during scans, causing WPA3 / WPA2-WPA3-Mixed handshakes to fail (`RSNXE mismatch`).
- **Reboot when changing uplink SSID.** The driver's cfg80211 `disconnect()` handler is a stub; restarting `wpa_supplicant` alone leaves `wlan1-7` stuck in `DORMANT (NO-CARRIER)`.

## Flashing via CH341A

### Individual Grabber Clip Wiring (`25 SPI BIOS` → `MX25L25735FMI`)

If using individual test hook clips instead of a SOP-16 adapter, connect the 8 pins in the `25 SPI BIOS` half of the CH341A ZIF socket (lever side) to `U4` (`MX25L25735FMI`, SOP-16) as shown below. Leave `U4` pins `3–6` and `11–14` unconnected.

![CH341A to MX25L25735FMI Grabber Clip Wiring](docs/ch341a-mx25l25735fmi-wiring.svg)

| Signal | CH341A `25 SPI` ZIF Pin | `MX25L25735FMI` (`U4`) Pin | Diagram Wire Color |
| --- | :---: | :---: | --- |
| `CS#` | Pin 1 | Pin 7 | Blue |
| `SO` (`MISO` / `DO`) | Pin 2 | Pin 8 | Teal |
| `WP#` | Pin 3 | Pin 9 | Purple |
| `GND` | Pin 4 | Pin 10 | Black |
| `SI` (`MOSI` / `DI`) | Pin 5 | Pin 15 | Green |
| `SCLK` (`CLK`) | Pin 6 | Pin 16 | Amber |
| `HOLD#` | Pin 7 | Pin 1 (dot / `▼`) | Orange |
| `VCC` (`3.3V`) | Pin 8 | Pin 2 | Red |

> Wire colors are visual references only — verify physical pin positions on both boards before plugging CH341A into USB. If the CH341A power LED dims, `VCC` and `GND` are reversed; unplug immediately.

### Flashing Steps

1. Disconnect power from the router and locate SPI NOR IC `U4` (`MX25L25735FMI`, SOP-16).
2. Connect the IC to a 3.3V CH341A programmer (jumper on `1–2`) with Pin 1 aligned per the `25 SPI BIOS` marking.
3. In NeoProgrammer, click **Detect** and select `MX25L25735E` (`C2 20 19`, 32 MB).
4. **Read IC** → save a stock backup → **Verify IC** until 100% match.
5. Load `LG7100-openwrt.BIN` → **Erase** → **Write** → **Verify** until 100% match.
6. Remove the programmer, power on the router, and wait 1–2 minutes for first boot.

## Initial Configuration

Connect over Ethernet (`192.168.1.1`) via SSH:

```sh
# 1. Set root password
passwd

# 2. Change LAN subnet if your upstream router also uses 192.168.1.0/24
uci set network.lan.ipaddr='192.168.10.1'
uci commit network
/etc/init.d/network restart
```

### Fix `opkg` Feeds

Replace `/etc/opkg/distfeeds.conf` with [configs/distfeeds.conf](configs/distfeeds.conf) (points `mips_24kc` feeds to `archive.openwrt.org/releases/21.02.0/` and disables the defunct core feed).

## Automated Setup (`install.sh`)

[install.sh](install.sh) automates the OpenWrt post-flash configuration on the router. It is idempotent and creates `.bak` backups of existing files before modifying them.

### What `install.sh` Configures
- **Package feeds:** Replaces `/etc/opkg/distfeeds.conf` with working `21.02.0/mips_24kc` archive URLs (backup: `/etc/opkg/distfeeds.conf.bak`).
- **WISP networking & firewall:** Creates `network.wwan` (`device=wlan1-7`, `proto=dhcp`, `force_link=1`), attaches `wwan` and `wlan1-7` to the firewall `wan` zone with NAT (`masq=1`), and adds fallback DNS (`1.1.1.1`, `8.8.8.8`).
- **Radio safety:** Enforces `HT20`, an explicit channel (`1–13`), and keeps root AP `default_radio1` enabled on `radio1`.
- **WISP boot script:** Installs [configs/rc.local](configs/rc.local) to `/etc/rc.local` (backup: `/etc/rc.local.bak`).
- **Optional web panel:** Installs `/www/panel/index.html` and `/www/cgi-bin/panel-api` (`ubus`-authenticated) and redirects `/` to `/panel/` (backup: `/www/index.html.luci.bak`; full LuCI remains at `/cgi-bin/luci`).

### Usage

```sh
# 1. Clone repository on your PC
git clone https://github.com/adammoi/lg-gapm-7100-openwrt.git
cd lg-gapm-7100-openwrt

# 2. Copy files to the router (-O required for OpenWrt 21.02 Dropbear SCP)
scp -O -r . root@192.168.10.1:/tmp/lg7100

# 3. Run installer on the router
ssh root@192.168.10.1 "sh /tmp/lg7100/install.sh && rm -rf /tmp/lg7100"
```

After installation, open `http://<router-ip>/panel/`, sign in with your OpenWrt `root` password, scan nearby 2.4 GHz networks, select the target SSID, and click **Save & Connect**.

### Revert Web Panel to LuCI Default

```sh
rm -rf /www/panel /www/cgi-bin/panel-api
mv /www/index.html.luci.bak /www/index.html
```

### Optional: LuCI Argon Theme

```sh
opkg update
opkg install luci-compat luci-lib-ipkg
# Install luci-theme-argon v2.2.9 (OpenWrt 21.02 compatible) and optional luci-app-argon-config
uci set luci.main.mediaurlbase='/luci-static/argon'
uci commit luci
rm -rf /tmp/luci-indexcache /tmp/luci-modulecache
```

## Failsafe Recovery

If an invalid UCI configuration causes a bootloop, re-flashing the SPI IC is not necessary:

1. Set a static IP of `192.168.1.2/24` on your PC Ethernet adapter.
2. Power on the router and press the Reset button repeatedly when the LED begins blinking until it flashes rapidly.
3. SSH to `root@192.168.1.1` (no password) and revert the wireless configuration:
   ```sh
   mount_root
   uci show wireless
   # Delete offending STA section if present, e.g.: uci delete wireless.wifinet2
   uci set wireless.radio1.channel='6'
   uci set wireless.radio1.htmode='HT20'
   uci set wireless.default_radio1.disabled='0'
   uci commit wireless
   reboot -f
   ```

## Repository Layout

```text
.
├── install.sh                    # Automated setup (WISP, feeds, optional web panel)
├── docs/
│   └── ch341a-mx25l25735fmi-wiring.svg  # CH341A to SOP-16 grabber clip wiring diagram
├── configs/
│   ├── rc.local                  # Bootloop-safe wlan1-7 WISP bootstrap
│   ├── distfeeds.conf            # OpenWrt 21.02.0 archive feeds (mips_24kc)
│   └── wpa_wwan.conf.example     # wpa_supplicant template
└── panel/                        # Optional lightweight web UI (EN / ID)
    ├── cgi-bin/panel-api         # ubus-authenticated CGI JSON API
    └── www/
        ├── index.html            # Redirect / -> /panel/
        └── panel/index.html      # Self-contained dashboard UI
```

## License

- Scripts, configuration files, web panel, and documentation in this repository are licensed under the [MIT License](LICENSE).
- The `LG7100-openwrt.BIN` release binary is a community OpenWrt 21.02.0 build redistributed as-is under its respective upstream licenses (OpenWrt / Linux kernel: GPL-2.0; vendor bootloader and `rtl8192cd.ko` driver remain property of their respective copyright holders).
