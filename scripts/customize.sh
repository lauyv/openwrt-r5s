#!/usr/bin/env bash
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OPENWRT_DIR="${1:?Usage: customize.sh <openwrt-dir>}"

EXPECTED_KEY_SHA256="0263a148343487ea5a2a411095fd913628985d5d198b89eded84767f60e1b738"
KEY_FILE="${REPO_ROOT}/files/etc/apk/keys/apk-repository.pem"

if [[ ! -f "${KEY_FILE}" ]]; then
  echo "ERROR: Missing public key file: ${KEY_FILE}" >&2
  exit 1
fi

if command -v sha256sum >/dev/null 2>&1; then
  ACTUAL_KEY_SHA256="$(sha256sum "${KEY_FILE}" | awk '{print $1}')"
else
  ACTUAL_KEY_SHA256="$(shasum -a 256 "${KEY_FILE}" | awk '{print $1}')"
fi
if [[ "${ACTUAL_KEY_SHA256}" != "${EXPECTED_KEY_SHA256}" ]]; then
  echo "ERROR: Public key SHA-256 mismatch!" >&2
  echo "  Expected: ${EXPECTED_KEY_SHA256}" >&2
  echo "  Actual:   ${ACTUAL_KEY_SHA256}" >&2
  exit 1
fi

KERNEL_CFG="${OPENWRT_DIR}/target/linux/rockchip/armv8/config-6.12"
if [[ ! -f "$KERNEL_CFG" ]]; then
  echo "Missing Rockchip kernel config: $KERNEL_CFG" >&2
  exit 1
fi

if grep -qE '^(# )?CONFIG_NETKIT(=| is not set)' "$KERNEL_CFG"; then
  sed -i.bak -E 's/^(# )?CONFIG_NETKIT(=.*| is not set)$/CONFIG_NETKIT=y/' "$KERNEL_CFG"
  rm -f "$KERNEL_CFG.bak"
else
  printf '\nCONFIG_NETKIT=y\n' >> "$KERNEL_CFG"
fi
grep -Fxq CONFIG_NETKIT=y "$KERNEL_CFG"

# FullCone NAT (Linux 6.12 + nftables + firewall4 + LuCI)
FULLCONE_DIR="${REPO_ROOT}/patches/fullcone"

GENERIC_KERNEL_CFG="$OPENWRT_DIR/target/linux/generic/config-6.12"
[[ -f "$GENERIC_KERNEL_CFG" && -d "$OPENWRT_DIR/target/linux/generic/hack-6.12" ]] || {
  echo "Missing Linux 6.12 generic kernel tree in $OPENWRT_DIR" >&2
  exit 1
}
cp -a "$FULLCONE_DIR/package" "$FULLCONE_DIR/target" "$OPENWRT_DIR/"

# The kmod selects this option via KCONFIG when included in the image.
if ! grep -qE '^(# )?CONFIG_NF_CONNTRACK_CHAIN_EVENTS(=| is not set)' "$GENERIC_KERNEL_CFG"; then
  printf '\n# CONFIG_NF_CONNTRACK_CHAIN_EVENTS is not set\n' >> "$GENERIC_KERNEL_CFG"
fi

# Regenerate Makefile.in to include the new libnftnl expression.
LIBNFTNL_MK="$OPENWRT_DIR/package/libs/libnftnl/Makefile"
if ! grep -Fxq 'PKG_FIXUP:=autoreconf' "$LIBNFTNL_MK"; then
  sed -i.bak 's/^PKG_INSTALL:=1$/PKG_FIXUP:=autoreconf\
PKG_INSTALL:=1/' "$LIBNFTNL_MK"
  rm -f "$LIBNFTNL_MK.bak"
  grep -Fxq 'PKG_FIXUP:=autoreconf' "$LIBNFTNL_MK"
fi

for change in "$FULLCONE_DIR"/luci/*.patch; do
  if ! git -C "$OPENWRT_DIR/feeds/luci" apply --reverse --check "$change" 2>/dev/null; then
    git -C "$OPENWRT_DIR/feeds/luci" apply "$change"
  fi
done

mkdir -p "$OPENWRT_DIR/files"
cp -a "$REPO_ROOT/files/." "$OPENWRT_DIR/files/"

# Only change defaults used when /etc/config/system is first generated.
mkdir -p "$OPENWRT_DIR/files/bin"
cp "$OPENWRT_DIR/package/base-files/files/bin/config_generate" "$OPENWRT_DIR/files/bin/"
patch -d "$OPENWRT_DIR/files/bin" -p1 -F0 -f < "$REPO_ROOT/config/time-defaults.patch"
chmod 0755 "$OPENWRT_DIR/files/bin/config_generate"

chmod 0644 "$OPENWRT_DIR/files/etc/apk/keys/apk-repository.pem" \
  "$OPENWRT_DIR/files/etc/apk/repositories.d/customfeeds.list"
