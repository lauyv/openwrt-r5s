# NanoPi R5S · OpenWrt 25.12

基于 OpenWrt `v25.12.7`（Rockchip ARMv8、Linux 6.12），使用 SquashFS，根分区大小为 1024 MiB。内置中文 LuCI、Honk 所需内核模块，以及 [lauyv APK 源](https://github.com/lauyv/apk-repository)的公钥和 `latest/aarch64_generic` 地址。Honk 需刷机后安装。

## 构建与下载

在 GitHub Actions 中选择 **Build OpenWrt 25.12 for NanoPi R5S (BTF)**，点击 **Run workflow**。

- `openwrt_ref` 默认使用上述标签。其他分支须兼容 Rockchip 的 Linux 6.12 配置。
- `publish_release` 默认开启。关闭后仍可从 Actions 下载构建产物，保留 14 天。

下载全部附件并放在同一目录，执行 `sha256sum -c sha256sums`。刷机使用 `*nanopi-r5s-squashfs-sysupgrade.img.gz`。其余附件包括软件包清单、构建配置和同次构建的内核模块备份。

构建时会核对 [R5S 配置](config/r5s.config)、内核 BTF 段和 NETKIT 等选项，并检查软件包清单及根文件系统中的 APK 公钥和源地址。

## 刷机后验证与安装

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
