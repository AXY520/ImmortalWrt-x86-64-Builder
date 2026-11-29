#!/bin/sh
# First-boot initialization for x86_64 EFI ImmortalWrt

LOGFILE="/etc/config/uci-defaults-log.txt"
echo "Starting 99-custom.sh at $(date)" >>"$LOGFILE"

read_setting() {
    setting_file="$1"
    default_value="$2"
    if [ -f "$setting_file" ]; then
        tr -d '\r\n' <"$setting_file"
    else
        printf '%s' "$default_value"
    fi
}

IP_VALUE_FILE="/etc/config/custom_router_ip.txt"
ALLOW_WAN_ADMIN_FILE="/etc/config/allow-wan-admin"

custom_ip="$(read_setting "$IP_VALUE_FILE" "192.168.10.1")"
allow_wan_admin="$(read_setting "$ALLOW_WAN_ADMIN_FILE" "no")"

# Default to rejecting WAN administrative access unless explicitly enabled at build time
wan_input="REJECT"
if [ "$allow_wan_admin" = "yes" ]; then
    wan_input="ACCEPT"
fi

wan_zone="$(uci show firewall | sed -n "s/^\(firewall\.[^.]*\)\.name='wan'$/\1/p" | head -n 1)"
if [ -n "$wan_zone" ]; then
    uci set "${wan_zone}.input=${wan_input}"
    echo "WAN input policy: $wan_input" >>"$LOGFILE"
else
    echo "Cannot find WAN firewall zone." >>"$LOGFILE"
fi

# Resolve time.android.com for Android TV connectivity checks
uci add dhcp domain >/dev/null
uci set "dhcp.@domain[-1].name=time.android.com"
uci set "dhcp.@domain[-1].ip=203.107.6.88"

# Detect physical Ethernet interfaces (eth* / en*)
ifnames=""
for iface in /sys/class/net/*; do
    iface_name="$(basename "$iface")"
    if [ -e "$iface/device" ] && echo "$iface_name" | grep -Eq '^(eth|en)'; then
        ifnames="$ifnames $iface_name"
    fi
done
ifnames="$(echo "$ifnames" | awk '{$1=$1};1')"

count="$(echo "$ifnames" | wc -w)"
echo "Detected physical interfaces: $ifnames (count=$count)" >>"$LOGFILE"

if [ "$count" -eq 1 ]; then
    # Single-NIC fallback (e.g., VM testing): DHCP client on LAN
    uci set network.lan.proto='dhcp'
    uci -q delete network.lan.ipaddr
    uci -q delete network.lan.netmask
    uci -q delete network.lan.gateway
    uci -q delete network.lan.dns
elif [ "$count" -gt 1 ]; then
    # Multi-NIC x86_64 router: first NIC -> WAN (DHCP), remaining NICs -> br-lan
    wan_ifname="$(echo "$ifnames" | awk '{print $1}')"
    lan_ifnames="$(echo "$ifnames" | cut -d ' ' -f2-)"
    echo "Using x86_64 mapping: WAN=$wan_ifname LAN=$lan_ifnames" >>"$LOGFILE"

    uci set network.wan=interface
    uci set network.wan.device="$wan_ifname"
    uci set network.wan.proto='dhcp'

    uci set network.wan6=interface
    uci set network.wan6.device="$wan_ifname"
    uci set network.wan6.proto='dhcpv6'

    br_section="$(uci show network | awk -F '[.=]' '/\.@?device\[[0-9]+\]\.name=.br-lan.$/ {print $2; exit}')"
    if [ -n "$br_section" ]; then
        uci -q delete "network.${br_section}.ports"
        for port in $lan_ifnames; do
            uci add_list "network.${br_section}.ports=${port}"
        done
        echo "Updated br-lan ports: $lan_ifnames" >>"$LOGFILE"
    else
        echo "Error: cannot find device 'br-lan'." >>"$LOGFILE"
    fi

    uci set network.lan.proto='static'
    uci set network.lan.ipaddr="$custom_ip"
    uci set network.lan.netmask='255.255.255.0'
    echo "Set LAN IP: $custom_ip" >>"$LOGFILE"
fi

# Clean up temporary build-time marker files
rm -f "$IP_VALUE_FILE" "$ALLOW_WAN_ADMIN_FILE"

# Allow ttyd and dropbear on configured interfaces (WAN access still governed by firewall)
if uci -q get ttyd.@ttyd[0] >/dev/null 2>&1; then
    uci -q delete ttyd.@ttyd[0].interface
fi
if uci -q get dropbear.@dropbear[0] >/dev/null 2>&1; then
    uci set dropbear.@dropbear[0].Interface=''
fi

# Configure Docker firewall zone when dockerd is installed
if command -v dockerd >/dev/null 2>&1; then
    echo "Configuring Docker firewall zone..." >>"$LOGFILE"
    uci -q delete firewall.docker

    for idx in $(uci show firewall | sed -n 's/^firewall\.@forwarding\[\([0-9]*\)\]=forwarding$/\1/p' | sort -rn); do
        src="$(uci -q get "firewall.@forwarding[${idx}].src")"
        dest="$(uci -q get "firewall.@forwarding[${idx}].dest")"
        if [ "$src" = "docker" ] || [ "$dest" = "docker" ]; then
            uci -q delete "firewall.@forwarding[${idx}]"
        fi
    done

    uci set firewall.docker=zone
    uci set firewall.docker.name='docker'
    uci set firewall.docker.input='ACCEPT'
    uci set firewall.docker.output='ACCEPT'
    uci set firewall.docker.forward='ACCEPT'
    uci add_list firewall.docker.subnet='172.16.0.0/12'

    uci add firewall forwarding >/dev/null
    uci set firewall.@forwarding[-1].src='docker'
    uci set firewall.@forwarding[-1].dest='lan'

    uci add firewall forwarding >/dev/null
    uci set firewall.@forwarding[-1].src='docker'
    uci set firewall.@forwarding[-1].dest='wan'

    uci add firewall forwarding >/dev/null
    uci set firewall.@forwarding[-1].src='lan'
    uci set firewall.@forwarding[-1].dest='docker'
fi

uci commit

# Update firmware release description
if [ -f /etc/openwrt_release ]; then
    sed -i "s/DISTRIB_DESCRIPTION='[^']*'/DISTRIB_DESCRIPTION='Custom x86-64 ImmortalWrt'/" /etc/openwrt_release
fi

exit 0
