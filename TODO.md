# 项目路线图

最后更新：2026-11-29

## 当前目标

- 仅针对 x86_64 EFI 软路由构建精简的 ImmortalWrt 25.12.2（Linux 6.12 + APK）固件。
- 固定集成 OpenClash（含 `clash_meta` 内核与 Geo 数据）、Docker 本体及 `hportal-openwrt-gateway` 运行依赖，去除多余第三方插件。
- 仓库保持公开且不含任何敏感凭据；PPPoE 与 OpenClash 订阅仅保留在本机备份中，刷机后恢复。

## 已完成

- [x] 在本机（仓库外）备份现有软路由的 PPPoE、OpenClash 订阅规则及 hportal 状态。
- [x] 移除 24.10 旧版、ISO 构建、过期 `.config` 与冗余第三方插件脚本。
- [x] 统一为单脚本 `x86-64/build.sh`，直接基于官方 25.12 ImageBuilder `.config` 仅输出 EFI SquashFS 镜像。
- [x] 默认参数对齐现有软路由（`25.12.2`、LAN `192.168.10.1`、RootFS `2G`、开启 Docker、关闭 WAN 管理访问）。
- [x] 固定集成 OpenClash（`.apk` + `clash_meta` + GeoIP/GeoSite）和 `hportal` 运行依赖（`kmod-tun` / `nftables-json`）。

## 下一步

- [ ] 验证 GitHub Actions 25.12.2 完整构建并下载 EFI IMG。
- [ ] 在 `hportal-openwrt-gateway` 仓库补充 `.apk` 打包脚本，构建 25.12 可安装的 `.apk` 包。
- [ ] 刷写新固件后设置 `root` 密码，使用本机恢复脚本恢复 PPPoE 与 OpenClash 订阅配置。
- [ ] 在新系统上安装 `hportal-openwrt-gateway` `.apk` 并验证拨号、OpenClash、Docker 和 hportal 透明网关。
