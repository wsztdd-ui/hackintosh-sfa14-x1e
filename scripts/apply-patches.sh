#!/usr/bin/env bash
# Apply Acer Swift 14 AI (SFA14-11 / X1E-78-100) patches onto a clean
# sqlsec/Snapdragon-Hackintosh checkout (base commit: c0d3d9870e02ab16f64d8cd9a497426002b2ec89).
#
# Verified on 2026-12-29: patches/0001,0004-0006,0007-0016,0017-0021 (and 0002 to
# the build tree) apply cleanly in the order below. patches/xnu/* and the XNU
# series entries added by 0018/0020 (0046/0047/0049/0050) target the XNU source
# tree (build/xnu-x1e/xnu) and require a full kernel rebuild, not KC_ONLY=1.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${1:-$HOME/Snapdragon-Hackintosh}"

[[ -d "$TARGET/.git" ]] || { echo "ERROR: $TARGET is not a Snapdragon-Hackintosh git repo" >&2; exit 1; }

echo "==> Target: $TARGET"
git -C "$TARGET" rev-parse --short HEAD

STATE_DIR="$TARGET/.sfa14-patches-applied"

apply_repo_patch() {
  local name="$1"
  local p="$REPO_ROOT/patches/$name"
  [[ -f "$p" ]] || { echo "ERROR: missing $p" >&2; exit 1; }
  if [[ -f "$STATE_DIR/$name" ]] && ! git -C "$TARGET" apply --check "$p" 2>/dev/null; then
    echo "    skipped  $name (already applied)"
    return 0
  fi
  if git -C "$TARGET" apply --check "$p" 2>/dev/null; then
    git -C "$TARGET" apply "$p"
    mkdir -p "$STATE_DIR"
    touch "$STATE_DIR/$name"
    echo "    applied  $name"
  else
    echo "ERROR: $name does not apply cleanly to $TARGET (this script expects a clean c0d3d98 checkout, patches applied in order)" >&2
    exit 1
  fi
}

# KC / native-kext patch series (ordered). 0002 and 0003 are handled separately below.
KC_PATCHES=(
  0001-sfa14-11-snapdragon-hackintosh.patch
  0004-sfa14-11-usb-usb4-bus-mapping.patch
  0005-sfa14-11-usb-multiport-u3-fix.patch
  0006-sfa14-11-usb-hub-resume-multiport.patch
  0007-sfa14-11-dp0-aux-edid-and-hdmi-dp2.patch
  0008-sfa14-11-usb-webcam-1intr-virtualizer.patch
  0009-sfa14-11-uvc-webcam-and-hdmi-aspect-fit.patch
  0010-sfa14-11-usb-isoch-pre-enqueue-and-rtd2171-wake.patch
  0011-sfa14-11-camera-completion-diag.patch
  0012-sfa14-11-camera-enqueue-diag-and-dp-aux-retry.patch
  0013-sfa14-11-camera-completion-notify.patch
  0015a-sfa14-11-stats-smc-sensors.patch
  0015b-sfa14-11-camera-trace.patch
  0016-sfa14-11-isoch-workloop-signal.patch
  0017-sfa14-11-upstream-sync-wifi-batt-dcvs-usb-rx.patch
  0018-sfa14-11-120hz-display-dp0-diag-cdsp-wifi-xnu0046.patch
  0019-sfa14-11-dp0-phyreset-bpc-and-debug-gate.patch
  0020-sfa14-11-dp0-order-hp-passive-wifi-smb-trackpad-xnu.patch
  0021-sfa14-11-soc-thermal-profiles-and-dp0-bcr-aux-fallback.patch
)

echo "==> Applying KC patch series (${#KC_PATCHES[@]} patches)..."
for p in "${KC_PATCHES[@]}"; do
  apply_repo_patch "$p"
done

# 0002: ArmCpu IRQ init order — patch the generated build tree (not tracked in the repo).
PATCH2="$REPO_ROOT/patches/0002-armcpu-irq-init-order.patch"
for ARMCPU in \
  "$TARGET/build/xnu-x1e/platform/ArmCpu/ArmCpu.cpp" \
  "$TARGET/build/xnu-x1e/26C60/platform/ArmCpu/ArmCpu.cpp"; do
  if [[ -f "$ARMCPU" ]]; then
    echo "==> Checking ArmCpu IRQ init order in $ARMCPU..."
    if grep -q "Newer kernels boot the processor from ml_processor_register" "$ARMCPU"; then
      echo "    already patched (skipping)."
    else
      cp -n "$ARMCPU" "${ARMCPU}.orig" 2>/dev/null || true
      (cd "$TARGET" && patch -p0 -i "$PATCH2") || {
        echo "WARNING: could not auto-patch $ARMCPU (apply $PATCH2 manually)" >&2
      }
    fi
  fi
done

# 0003: UniXNU GOP max mode — applies to the UniXNU (edk2) repo, not this checkout.
echo "==> Note: patches/0003-unixnu-gop-max-mode.patch applies to the UniXNU bootloader repo (package/UniXNUPkg/Library/UniXNULib/Ui.c), not to $TARGET."

# XNU source patches (bsd/kern/sys_work_interval.c): diagnostics first, then the
# os_workgroup_interval instance fix. Full rebuild required (do NOT use KC_ONLY=1).
XNU_PATCHES=(
  0012-xnu-work-interval-diag.patch
  0014-xnu-work-interval-instance.patch
)
XNU_ROOT=""
for cand in "$TARGET/build/xnu-x1e/xnu" "$TARGET/build/xnu-x1e"; do
  if [[ -f "$cand/bsd/kern/sys_work_interval.c" ]]; then XNU_ROOT="$cand"; break; fi
done
if [[ -n "$XNU_ROOT" ]]; then
  echo "==> Checking XNU patches against $XNU_ROOT ..."
  for xp in "${XNU_PATCHES[@]}"; do
    p="$REPO_ROOT/patches/xnu/$xp"
    [[ -f "$p" ]] || { echo "ERROR: missing $p" >&2; exit 1; }
    if patch -p1 -d "$XNU_ROOT" --dry-run < "$p" >/dev/null 2>&1; then
      patch -p1 -d "$XNU_ROOT" < "$p"
      echo "    applied  xnu/$xp"
    elif patch -p1 -R -d "$XNU_ROOT" --dry-run < "$p" >/dev/null 2>&1; then
      echo "    skipped  xnu/$xp (already applied)"
    else
      echo "ERROR: xnu/$xp does not apply cleanly to $XNU_ROOT" >&2
      exit 1
    fi
  done
else
  echo "==> Note: XNU source not found under $TARGET/build/xnu-x1e; apply patches/xnu/0012-*.patch and 0014-*.patch manually to bsd/kern/sys_work_interval.c."
fi

echo "==> Validating boot-args length (<= 1023 bytes)..."
python3 "$TARGET/tools/check-bootargs-len.py"
echo "==> Done."
