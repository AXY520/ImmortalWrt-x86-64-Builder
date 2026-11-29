#!/usr/bin/env bash
set -Eeuo pipefail

: "${ROOTFS_PARTSIZE:?ROOTFS_PARTSIZE is required}"
: "${CUSTOM_ROUTER_IP:=192.168.10.1}"
: "${INCLUDE_DOCKER:=yes}"
: "${ALLOW_WAN_ADMIN:=no}"
: "${GITHUB_TOKEN:=}"

WORKDIR="/home/build/immortalwrt"
STAGING_FILES="/tmp/build-files"
OPENCLASH_CORE_URL="https://raw.githubusercontent.com/vernesong/OpenClash/core/master/meta/clash-linux-amd64-v1.tar.gz"
GEOIP_URL="https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geoip.dat"
GEOSITE_URL="https://github.com/Loyalsoldier/v2ray-rules-dat/releases/latest/download/geosite.dat"

cd "$WORKDIR"

echo "========================================"
echo "Target: x86_64 EFI (ImmortalWrt 25.12 APK)"
echo "RootFS size: ${ROOTFS_PARTSIZE} MB"
echo "LAN IP: ${CUSTOM_ROUTER_IP}"
echo "Include Docker: ${INCLUDE_DOCKER}"
echo "Allow WAN Admin: ${ALLOW_WAN_ADMIN}"
echo "========================================"

# Patch ImageBuilder's native .config to build only squashfs-combined-efi.img.gz
sed -i \
  -e 's/^CONFIG_TARGET_ROOTFS_EXT4FS=y/# CONFIG_TARGET_ROOTFS_EXT4FS is not set/' \
  -e 's/^CONFIG_USES_EXT4=y/# CONFIG_USES_EXT4 is not set/' \
  -e 's/^CONFIG_GRUB_IMAGES=y/# CONFIG_GRUB_IMAGES is not set/' \
  -e 's/^CONFIG_ISO_IMAGES=y/# CONFIG_ISO_IMAGES is not set/' \
  -e 's/^CONFIG_QCOW2_IMAGES=y/# CONFIG_QCOW2_IMAGES is not set/' \
  -e 's/^CONFIG_VDI_IMAGES=y/# CONFIG_VDI_IMAGES is not set/' \
  -e 's/^CONFIG_VMDK_IMAGES=y/# CONFIG_VMDK_IMAGES is not set/' \
  -e 's/^CONFIG_VHDX_IMAGES=y/# CONFIG_VHDX_IMAGES is not set/' \
  "${WORKDIR}/.config"

# Prepare clean staging overlay without mutating host bind mounts
rm -rf "$STAGING_FILES"
mkdir -p "$STAGING_FILES"
cp -a /tmp/repo-files/. "$STAGING_FILES/"

SETTINGS_DIR="${STAGING_FILES}/etc/config"
install -d -m 755 "$SETTINGS_DIR"
printf '%s\n' "$CUSTOM_ROUTER_IP" > "${SETTINGS_DIR}/custom_router_ip.txt"
printf '%s\n' "$ALLOW_WAN_ADMIN" > "${SETTINGS_DIR}/allow-wan-admin"

# Assemble clean package list for x86_64 EFI soft router
PACKAGES=(
  # Base management & LuCI
  curl
  openssh-sftp-server
  kmod-fs-btrfs
  btrfs-progs
  luci-i18n-diskman-zh-cn
  luci-i18n-firewall-zh-cn
  luci-i18n-package-manager-zh-cn
  luci-i18n-ttyd-zh-cn
  luci-i18n-filemanager-zh-cn
  luci-theme-argon
  luci-app-argon-config
  luci-i18n-argon-config-zh-cn

  # OpenClash & dependencies (nftables / fw4)
  luci-app-openclash
  luci-compat
  bash
  dnsmasq-full
  ca-bundle
  ip-full
  ruby
  ruby-yaml
  kmod-tun
  kmod-inet-diag
  kmod-nft-tproxy
  unzip

  # Runtime dependencies for local hportal-openwrt-gateway installation
  firewall4
  luci-base
  nftables-json
  rpcd
)

if [ "$INCLUDE_DOCKER" = "yes" ]; then
  PACKAGES+=(
    docker
    dockerd
    docker-compose
    luci-i18n-dockerman-zh-cn
  )
fi

# Download latest OpenClash .apk into ImageBuilder's local packages/ repo
echo "Fetching latest OpenClash .apk release..."
mkdir -p "${WORKDIR}/packages"
curl_headers=(-H "Accept: application/vnd.github+json" -H "User-Agent: ImmortalWrt-x86-64-Builder")
if [ -n "$GITHUB_TOKEN" ]; then
  curl_headers+=(-H "Authorization: Bearer ${GITHUB_TOKEN}")
fi

OPENCLASH_APK_URL="$(
  curl -fsSL "${curl_headers[@]}" "https://api.github.com/repos/vernesong/OpenClash/releases/latest" \
    | grep -Eo 'https://[^"]+\.apk' \
    | head -n 1
)"

if [ -z "$OPENCLASH_APK_URL" ]; then
  echo "Error: failed to resolve latest OpenClash .apk download URL." >&2
  exit 1
fi

echo "Downloading OpenClash package: ${OPENCLASH_APK_URL}"
curl -fsSL "$OPENCLASH_APK_URL" -o "${WORKDIR}/packages/$(basename "$OPENCLASH_APK_URL")"

# Download OpenClash clash_meta core and GeoIP/GeoSite rules into firmware overlay
echo "Downloading OpenClash clash_meta core and GeoIP/GeoSite databases..."
mkdir -p "${STAGING_FILES}/etc/openclash/core"
curl -fsSL "$OPENCLASH_CORE_URL" | tar -xOz > "${STAGING_FILES}/etc/openclash/core/clash_meta"
chmod 0755 "${STAGING_FILES}/etc/openclash/core/clash_meta"
curl -fsSL "$GEOIP_URL" -o "${STAGING_FILES}/etc/openclash/GeoIP.dat"
curl -fsSL "$GEOSITE_URL" -o "${STAGING_FILES}/etc/openclash/GeoSite.dat"

PACKAGE_LIST="${PACKAGES[*]}"
echo "$(date '+%Y-%m-%d %H:%M:%S') - Building image with packages:"
echo "$PACKAGE_LIST"

make image \
  PROFILE="generic" \
  PACKAGES="$PACKAGE_LIST" \
  FILES="$STAGING_FILES" \
  ROOTFS_PARTSIZE="$ROOTFS_PARTSIZE"

echo "$(date '+%Y-%m-%d %H:%M:%S') - Build completed successfully."
