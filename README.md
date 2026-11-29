# x86-64 ImmortalWrt Builder

这是一个精简的 **x86_64 EFI** 专用 ImmortalWrt 25.12（Linux 6.12 + APK）ImageBuilder 自动化项目。

仓库保持公开，因此**不包含任何 PPPoE 账号密码或 OpenClash 订阅配置**；刷机后在本地恢复配置并按需安装自编译的 `hportal-openwrt-gateway` APK 包即可。

## 固定包含的软件

- **基础管理**：`curl`、`openssh-sftp-server`、`kmod-fs-btrfs`、`btrfs-progs`、`luci-theme-argon`、`luci-app-argon-config`、`diskman`、`firewall`、`package-manager`、`ttyd`、`filemanager`
- **科学上网**：`luci-app-openclash`（自动拉取最新 `.apk` + `clash_meta` 内核 + `GeoIP.dat` / `GeoSite.dat` 及完整 `nftables` 依赖）
- **hportal 依赖**：`firewall4`、`kmod-tun`、`luci-base`、`nftables-json`、`rpcd`
- **Docker**（默认开启，可关）：`docker`、`dockerd`、`docker-compose`、`luci-i18n-dockerman-zh-cn`

## 构建参数

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| `firmware_version` | `25.12.2` | 可选 `25.12.2` / `25.12.1` / `25.12.0` |
| `rootfs_size` | `2G` | 可选 `1G` / `2G` / `3G` / `4G` |
| `custom_router_ip` | `192.168.10.1` | 多网口模式下的 LAN 管理地址 |
| `include_docker` | `yes` | 是否集成 Docker 本体及 LuCI 管理 |
| `allow_wan_admin` | `no` | 默认拒绝从 WAN 访问管理服务 |

## 构建方式

- **自动构建**：推送对 `.github/workflows/build-x86-64.yml`、`files/**` 或 `x86-64/**` 的修改到 `master` 分支时自动触发。
- **手动构建**：在 GitHub `Actions` 页面选择 `Build x86-64 ImmortalWrt` → `Run workflow`。
- **产物获取**：构建完成后从 Release `Autobuild-x86-64` 下载 `squashfs-combined-efi.img.gz`。

## 默认网络规则

- 多网口设备将第一个物理网口（`eth0`）设为 WAN（默认 DHCP / DHCPv6），其余网口加入 `br-lan`，LAN 地址为 `192.168.10.1/24`。
- 单网口设备回退为 LAN DHCP 客户端模式。
- WAN 入站默认 `REJECT`；如启用 Docker，首次启动会自动配置 `docker` 防火墙区域（`172.16.0.0/12`）。
- 默认用户为 `root`，初始密码为空；刷机后请先设置密码，再从本机恢复 PPPoE 和 OpenClash 订阅配置。

## 目录结构

```text
.github/workflows/   x86_64 25.12 构建与运行记录清理工作流
files/               固件覆盖层与首次启动初始化脚本 (99-custom.sh)
x86-64/              ImageBuilder 25.12 构建脚本 (build.sh)
```
