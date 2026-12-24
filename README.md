# NanoPi R5S · OpenWrt 25.12

基于 OpenWrt `v25.12.7`（`rockchip/armv8`、Linux 6.12），为 NanoPi R5S 预配置 Honk 所需的内核功能和软件源。**Honk 需刷机后安装。**

## 与 OpenWrt 官方固件的区别

下表对比 [OpenWrt 25.12.7 官方 R5S 镜像](https://downloads.openwrt.org/releases/25.12.7/targets/rockchip/armv8/)和本仓库的默认构建。官方软件包以[发布清单](https://downloads.openwrt.org/releases/25.12.7/targets/rockchip/armv8/openwrt-25.12.7-rockchip-armv8.manifest)为准，内核选项参考[上游默认配置](https://github.com/openwrt/openwrt/blob/v25.12.7/config/Config-kernel.in)。

| 项目 | 官方固件 | 本仓库 |
| --- | --- | --- |
| 镜像格式 | 提供 SquashFS 和 ext4 | 仅构建 SquashFS |
| 根分区 | 104 MiB | 1024 MiB，增加 920 MiB 用于安装软件和存放数据 |
| 内核 BTF | 默认关闭 | 关闭精简调试信息，启用原生 BTF，供 eBPF CO-RE 程序使用 |
| 内核跟踪 | 默认未启用 ftrace 和 BPF 事件跟踪 | 启用动态 ftrace、Kprobes、BPF 事件和性能事件 |
| NETKIT | 默认关闭 | 将 `CONFIG_NETKIT=y` 写入 Rockchip 内核配置 |
| cgroup 与网络命名空间 | 默认支持 cgroup BPF 和网络命名空间 | 保留这些功能，并在构建时检查 `CGROUP_BPF` 和 `NET_NS` |
| Honk 内核模块 | 未预装右列模块 | 预装 `kmod-veth`、`kmod-sched-core`、`kmod-sched-bpf`、`kmod-nft-queue`，后者自动引入 `kmod-nfnetlink-queue` |
| 透明代理与网络诊断 | 未预装右列模块 | 预装 `kmod-tun`、`kmod-nft-tproxy`、`kmod-nft-socket`、`kmod-inet-diag`、`kmod-netlink-diag` |
| CAKE 流量整形 | 未预装右列模块 | 预装 `kmod-ifb` 和 `kmod-sched-cake`，需自行配置流量整形规则 |
| 连接跟踪 | 基础连接跟踪 | 预装 `kmod-nf-conntrack-netlink`，命令行工具 `conntrack` 按需安装 |
| FullCone NAT | 未支持 FullCone NAT | 基于 Linux 6.12 与 `nftables`/`firewall4` 集成 `kmod-nft-fullcone`（含多订阅者 conntrack 事件链补丁，与 `nf_conntrack_netlink` 共存），默认启用 IPv4 FullCone NAT，可在 LuCI 中开关 |
| WireGuard / NetBird | 未预装 WireGuard 内核模块 | 预装 `kmod-wireguard`，NetBird 客户端按需安装 |
| LuCI | 已含 `luci-ssl`，未预装简体中文语言包 | 保留 `luci-ssl`，预装简体中文语言包 |
| CPU 调频 | 默认使用 `schedutil` | 启动时将低于 816 MHz 的最低频率调至 816 MHz，保留调频策略和最高频率 |
| 时区与校时 | UTC，使用 OpenWrt NTP 池，接受 DHCP 下发的时间服务器 | 上海（`Asia/Shanghai`，UTC+8），仅启用 NTP 客户端，使用[预设的四个服务器](config/time-defaults.patch)，不接受 DHCP 下发的时间服务器 |
| APK 软件源 | 使用官方源，已含 `apk-mbedtls` 和 `ca-bundle` | 保留官方源，另添加 [lauyv APK 源](https://github.com/lauyv/apk-repository)的 `latest/aarch64_generic` 通道及签名公钥 |

自编译内核的 ABI 可能与官方内核不同。补装 `kmod-*` 时，优先使用同次构建的 `*-rockchip-armv8-kmods.tar.gz` 中的模块。

## 构建与下载

在 GitHub Actions 中选择 **Build OpenWrt 25.12 for NanoPi R5S (BTF)**，点击 **Run workflow**。

- `openwrt_ref` 默认使用 `v25.12.7`。其他分支须兼容 Rockchip 的 Linux 6.12 配置。
- `publish_release` 默认开启。关闭后仍可从 Actions 下载构建产物，保留 14 天。

工作流分别缓存源码下载和编译结果。编译缓存使用 ccache，容量上限为 1 GiB，仅在同一运行器架构和 OpenWrt 源码提交下复用。可在 Actions 运行摘要中查看缓存命中情况和磁盘占用。并行编译失败后会自动单线程重试。若构建最终失败，已生成的下载、编译和重试日志会作为附件保留 7 天。

只有发布任务具有仓库写权限。发布前会重新下载本次构建的附件并核验 SHA-256，发布标签指向触发构建的仓库提交。

下载全部附件并放在同一目录，执行 `sha256sum -c sha256sums`。产物文件名包含 OpenWrt 版本号（格式为 `openwrt-<OpenWrt 版本>-rockchip-armv8-*`），刷机使用 `*-friendlyarm_nanopi-r5s-squashfs-sysupgrade.img.gz`。排查问题时可对照同次构建的文件。

| 文件 | 用途 |
| --- | --- |
| `firmware-info.txt` | 查看固件仓库提交、OpenWrt 版本与提交、内核版本及构建链接 |
| `config.buildinfo`、`feeds.buildinfo`、`version.buildinfo` | 核对构建选项、软件源提交及 OpenWrt 版本 |
| `profiles.json`、`*.manifest` | 查看设备镜像信息和软件包清单 |
| `kernel.config`、`kernel.vermagic` | 查看最终内核配置及 OpenWrt 为内核模块生成的配置哈希 |
| `*-rockchip-armv8-kmods.tar.gz` | 获取同次编译的内核模块备份 |

构建时会核对 [R5S 配置](config/r5s.config)、内核 BTF 段、NETKIT 和 `NF_CONNTRACK_CHAIN_EVENTS` 等选项，并检查软件包清单、`nft_fullcone` 模块与用户态集成，以及根文件系统中的 APK 公钥和源地址。

## 刷机后验证与安装

全新刷机或恢复出厂设置后，默认使用 `ntp.ntsc.ac.cn`、`ntp.tencent.com`、`ntp.aliyun.com`、 和 `ntp1.aliyun.com`。保留配置升级会沿用已有的时区和 NTP 设置，可在 LuCI 的「系统 → 系统」中修改。

通过 SSH 登录，确认 BTF 文件存在且能读取 cgroup v2 控制器列表。

```sh
ls -lh /sys/kernel/btf/vmlinux
cat /sys/fs/cgroup/cgroup.controllers
```

安装 Honk（`latest` 源可能包含预发布版本）。

```sh
apk update
apk add luci-app-honk
```

## CPU 调频

查看 CPU 调频策略、最低频率和最高频率（频率单位为 kHz）。

```sh
cd /sys/devices/system/cpu/cpufreq/policy0
cat scaling_governor scaling_min_freq scaling_max_freq
```

如需恢复内核默认值，执行 `/etc/init.d/r5s-cpufreq disable` 后重启。若系统不支持 816 MHz 或最高频率低于该值，脚本会跳过调整。

## 按需安装 NetBird

固件已包含 NetBird 所需的 WireGuard 内核模块。刷机后可通过 SSH 安装客户端。

```sh
apk update
apk add netbird
```

## 连接跟踪

需要排查网络问题时，通过 SSH 安装命令行工具。

```sh
apk update
apk add conntrack
```

用 `conntrack -L` 查看连接，或用 `conntrack -E` 监听新建和销毁事件，按 Ctrl+C 停止。

## FullCone NAT

全新刷机或恢复出厂设置后，默认启用 IPv4 FullCone NAT（`fullcone=1`），IPv6 FullCone NAT 默认关闭（`fullcone6=0`）。可在 LuCI 的「网络 → 防火墙」中直接开关，保留配置升级会沿用已有防火墙设置。

FullCone 对启用地址伪装的区域生效。已有 UDP 映射可接收来自其他外部地址和端口的流量，其他协议仍按普通地址伪装处理。配置了 `masq_src` 或 `masq_dest` 的区域继续使用普通地址伪装，以保留地址限制。若 `nft` 规则检查失败，firewall4 也会回退到普通地址伪装。

通过 SSH 检查内核模块和实际生效的规则。默认 WAN 应同时出现 IPv4 的 `dstnat` 和 `srcnat` 两条 FullCone 规则。

```sh
lsmod | grep nft_fullcone
nft list table inet fw4 | grep fullcone
```
