#!/bin/sh
# Installer for LG GAPM-7100 Simple Web Panel & Bootloop-Proof WISP Uplink
# Target: OpenWrt 21.02.0 (rtl819x / rtl8198c, kernel 5.4.143)
set -e

if [ "$(id -u)" -ne 0 ]; then
  echo "Error: run this script as root on the router."
  exit 1
fi

if [ ! -f /etc/openwrt_release ]; then
  echo "Error: /etc/openwrt_release not found. Run this script on OpenWrt."
  exit 1
fi

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

echo "[1/5] Installing web panel & CGI API..."
mkdir -p /www/panel /www/cgi-bin
[ -f /www/index.html.luci.bak ] || { [ -f /www/index.html ] && cp /www/index.html /www/index.html.luci.bak; }
cp "$SCRIPT_DIR/panel/cgi-bin/panel-api" /www/cgi-bin/panel-api
cp "$SCRIPT_DIR/panel/www/panel/index.html" /www/panel/index.html
cp "$SCRIPT_DIR/panel/www/index.html" /www/index.html
chmod 755 /www/cgi-bin/panel-api
chmod 644 /www/panel/index.html /www/index.html

echo "[2/5] Updating opkg distfeeds to OpenWrt 21.02.0 archive..."
[ -f /etc/opkg/distfeeds.conf.bak ] || { [ -f /etc/opkg/distfeeds.conf ] && cp /etc/opkg/distfeeds.conf /etc/opkg/distfeeds.conf.bak; }
cp "$SCRIPT_DIR/configs/distfeeds.conf" /etc/opkg/distfeeds.conf
chmod 644 /etc/opkg/distfeeds.conf

echo "[3/5] Configuring wwan interface, firewall NAT, DNS fallback, and radio1 safety..."
uci set network.wwan=interface
uci set network.wwan.proto='dhcp'
uci set network.wwan.device='wlan1-7'
uci set network.wwan.force_link='1'
uci commit network

# Find firewall 'wan' zone safely and attach wwan + wlan1-7
WAN_IDX=""
for i in 0 1 2 3 4 5; do
  zname=$(uci -q get firewall.@zone[$i].name || true)
  if [ "$zname" = "wan" ]; then
    WAN_IDX="$i"
    break
  fi
done
if [ -n "$WAN_IDX" ]; then
  uci -q get "firewall.@zone[$WAN_IDX].network" | grep -qw 'wwan' || uci add_list "firewall.@zone[$WAN_IDX].network=wwan"
  uci -q get "firewall.@zone[$WAN_IDX].device" | grep -qw 'wlan1-7' || uci add_list "firewall.@zone[$WAN_IDX].device=wlan1-7"
  uci set "firewall.@zone[$WAN_IDX].masq=1"
  uci commit firewall
else
  echo "Warning: firewall 'wan' zone not found; attach 'wwan' and 'wlan1-7' manually."
fi

# Fallback public DNS so WISP works across any upstream subnet
uci -q get dhcp.@dnsmasq[0].server | grep -qw '1.1.1.1' || uci add_list dhcp.@dnsmasq[0].server='1.1.1.1'
uci -q get dhcp.@dnsmasq[0].server | grep -qw '8.8.8.8' || uci add_list dhcp.@dnsmasq[0].server='8.8.8.8'
uci commit dhcp

# Enforce rtl8192cd.ko safety on 2.4 GHz radio1 (HT20 + root AP active + explicit channel)
CUR_CH=$(uci -q get wireless.radio1.channel || echo "")
case "$CUR_CH" in
  1|2|3|4|5|6|7|8|9|10|11|12|13) ;;
  *) uci set wireless.radio1.channel='6' ;;
esac
uci set wireless.radio1.htmode='HT20'
uci set wireless.radio1.disabled='0'
uci set wireless.default_radio1.disabled='0'
uci commit wireless

echo "[4/5] Installing bootloop-proof /etc/rc.local WISP bootstrap..."
[ -f /etc/rc.local.bak ] || { [ -f /etc/rc.local ] && cp /etc/rc.local /etc/rc.local.bak; }
cp "$SCRIPT_DIR/configs/rc.local" /etc/rc.local
chmod 755 /etc/rc.local

echo "[5/5] Verifying shell syntax..."
sh -n /www/cgi-bin/panel-api
sh -n /etc/rc.local

/etc/init.d/firewall reload >/dev/null 2>&1 || true
/etc/init.d/dnsmasq reload >/dev/null 2>&1 || true

LAN_IP=$(uci -q get network.lan.ipaddr || echo "192.168.1.1")
echo ""
echo "Installation complete!"
echo "Open: http://${LAN_IP}/panel/"
echo "Note: If your upstream router also uses ${LAN_IP}, change LG7100 LAN IP first (e.g. 192.168.10.1)."
echo "Sign in with your OpenWrt root password, scan a 2.4 GHz Wi-Fi uplink, and click Save & Connect."
