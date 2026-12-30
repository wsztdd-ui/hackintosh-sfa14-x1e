#!/usr/bin/env bash
# Apply Acer Swift 14 AI (SFA14-11 / X1E-78-100) patches onto a clean
# sqlsec/Snapdragon-Hackintosh checkout (base commit: c0d3d9870e02ab16f64d8cd9a497426002b2ec89).
#
# Verified on 2026-12-30: all 45 KC patches (0001, 0004-0021, 0022a-0027d) apply
# cleanly in the order below (0002 applies to the generated build tree; 0003
# targets UniXNU edk2). patches/xnu/* (0012, 0014, 0051-0056, 0058, 0059) and the XNU
# series entries added by 0018/0020 (0046/0047/0049/0050) target the XNU source
# tree (build/xnu-x1e/xnu) and require a full kernel rebuild, not KC_ONLY=1.
#
# State: $TARGET/.sfa14-patches-applied/manifest.v1 records the target base SHA,
# every applied patch's SHA256 and the post-apply SHA256 of every touched file.
# Re-runs verify the manifest first; a missing or modified patched file is a hard
# error instead of being silently treated as "already applied".
#
# Note: patches/ath12k/0001-station-power-save-sfa14.patch and
# patches/ath12k/0002-wifi-mhi-m3-sleep.patch are standalone audit references
# equivalent to the in-memory patchers wired by 0023f and 0027d respectively;
# do not apply either of them separately.
set -euo pipefail

REPO_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${1:-$HOME/Snapdragon-Hackintosh}"

[[ -d "$TARGET/.git" ]] || { echo "ERROR: $TARGET is not a Snapdragon-Hackintosh git repo" >&2; exit 1; }
TARGET="$(cd "$TARGET" && pwd)"

echo "==> Target: $TARGET"
git -C "$TARGET" rev-parse --short HEAD
BASE_SHA="$(git -C "$TARGET" rev-parse HEAD)"

STATE_DIR="$TARGET/.sfa14-patches-applied"
MANIFEST="$STATE_DIR/manifest.v1"
STATE_VALID=0
MANIFEST_DIRTY=0

WORK="$(mktemp -d /tmp/sfa14-apply.XXXXXX)"
trap 'rm -rf "$WORK"' EXIT
RECORDS="$WORK/records"   # patch <name> <sha256>
TOUCHED="$WORK/touched"   # target-relative paths
: > "$RECORDS"
: > "$TOUCHED"

sha256_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | awk '{print $1}'
  else
    shasum -a 256 "$1" | awk '{print $1}'
  fi
}

record_patch() {
  local name="$1"
  local sha
  sha="$(sha256_of "$REPO_ROOT/patches/$name")"
  if ! grep -q "^patch $name " "$RECORDS"; then
    printf 'patch %s %s\n' "$name" "$sha" >> "$RECORDS"
    MANIFEST_DIRTY=1
  fi
}

record_file() {
  if ! grep -qxF "$1" "$TOUCHED"; then
    printf '%s\n' "$1" >> "$TOUCHED"
    MANIFEST_DIRTY=1
  fi
}

record_git_patch_files() {
  local p="$1"
  local rel
  while IFS= read -r rel; do
    [[ -n "$rel" ]] || continue
    record_file "$rel"
  done < <(git -C "$TARGET" apply --numstat "$p" 2>/dev/null | awk '{print $3}')
}

# Verify an existing manifest: base SHA, every patch SHA256 and every touched file's SHA256.
# Any mismatch is a hard error (prevents the old ".sfa14-patches-applied marker" false positive).
verify_manifest() {
  [[ -f "$MANIFEST" ]] || return 1
  local mbase
  mbase="$(awk '$1 == "base" { print $2; exit }' "$MANIFEST")"
  if [[ -z "$mbase" ]]; then
    echo "ERROR: corrupt patch-state manifest $MANIFEST (no base commit)" >&2
    exit 1
  fi
  if [[ "$mbase" != "$BASE_SHA" ]]; then
    echo "ERROR: patch-state base commit mismatch: manifest has ${mbase}, target HEAD is $BASE_SHA" >&2
    echo "       Use a clean c0d3d98 checkout or restore the tree before re-running." >&2
    exit 1
  fi
  local kind a b p cur rel
  while read -r kind a b; do
    case "$kind" in
      patch)
        p="$REPO_ROOT/patches/$a"
        [[ -f "$p" ]] || { echo "ERROR: manifest references missing patch $a" >&2; exit 1; }
        cur="$(sha256_of "$p")"
        if [[ "$cur" != "$b" ]]; then
          echo "ERROR: patch $a changed since the state was recorded (manifest $b, current $cur)" >&2
          echo "       Use a clean c0d3d98 checkout and re-apply." >&2
          exit 1
        fi
        printf 'patch %s %s\n' "$a" "$cur" >> "$RECORDS"
        ;;
      file)
        rel="$a"
        if [[ ! -f "$TARGET/$rel" ]]; then
          echo "ERROR: patched file is missing: $rel (state manifest in $STATE_DIR is stale)" >&2
          echo "       Restore $rel or use a clean c0d3d98 checkout." >&2
          exit 1
        fi
        cur="$(sha256_of "$TARGET/$rel")"
        if [[ "$cur" != "$b" ]]; then
          echo "ERROR: patched file was modified after patching: $rel (manifest $b, current $cur)" >&2
          echo "       Restore $rel or use a clean c0d3d98 checkout." >&2
          exit 1
        fi
        printf '%s\n' "$rel" >> "$TOUCHED"
        ;;
    esac
  done < <(grep -v '^[[:space:]]*#' "$MANIFEST" || true)
  STATE_VALID=1
  return 0
}

write_manifest() {
  [[ "$MANIFEST_DIRTY" == 1 || "$STATE_VALID" == 0 ]] || return 0
  mkdir -p "$STATE_DIR"
  local tmp="$STATE_DIR/.manifest.v1.$$"
  {
    echo "# sfa14-patches manifest v1"
    echo "base $BASE_SHA"
    sort -u "$RECORDS"
    while IFS= read -r rel; do
      [[ -n "$rel" && -f "$TARGET/$rel" ]] || continue
      printf 'file %s %s\n' "$rel" "$(sha256_of "$TARGET/$rel")"
    done < <(sort -u "$TOUCHED")
  } > "$tmp"
  mv -f "$tmp" "$MANIFEST"
  # Drop legacy per-patch marker files (the old state format).
  find "$STATE_DIR" -maxdepth 1 -type f ! -name manifest.v1 -delete 2>/dev/null || true
  STATE_VALID=1
  MANIFEST_DIRTY=0
}

if [[ -f "$MANIFEST" ]]; then
  echo "==> Verifying existing patch-state manifest ($MANIFEST)..."
  verify_manifest
  echo "    manifest OK ($(grep -c '^patch ' "$RECORDS" || true) patches, $(grep -c '^file ' "$MANIFEST" || true) files)"
fi

apply_repo_patch() {
  local name="$1"
  local p="$REPO_ROOT/patches/$name"
  local sha
  [[ -f "$p" ]] || { echo "ERROR: missing $p" >&2; exit 1; }
  sha="$(sha256_of "$p")"
  if [[ "$STATE_VALID" == 1 ]]; then
    if grep -qxF "patch $name $sha" "$RECORDS"; then
      echo "    present  $name"
      return 0
    fi
    echo "ERROR: state manifest exists but $name is not recorded; state is inconsistent" >&2
    echo "       Use a clean c0d3d98 checkout." >&2
    exit 1
  fi
  if git -C "$TARGET" apply --check "$p" 2>/dev/null; then
    git -C "$TARGET" apply "$p"
    record_patch "$name"
    record_git_patch_files "$p"
    echo "    applied  $name"
  else
    echo "ERROR: $name does not apply cleanly to $TARGET (this script expects a clean c0d3d98 checkout, patches applied in order)" >&2
    exit 1
  fi
}

# KC / native-kext patch series (ordered, 45 patches). 0002 and 0003 are handled separately below.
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
  0022a-sfa14-11-dp0-lttpr.patch
  0022b-sfa14-11-boot-v-defer-native2560.patch
  0023a-sfa14-11-wcd9385-headphone-full.patch
  0023b-sfa14-11-bootv-clean.patch
  0023c-sfa14-11-dp0-warmreboot-teardown.patch
  0023d-sfa14-11-iomfb-yuv-unsupported.patch
  0023e-sfa14-11-nvme-klog-apst.patch
  0023f-sfa14-11-wifi-station-power-save.patch
  0023g-sfa14-11-bt-kc-data-margin.patch
  0024a-sfa14-11-tier-b-battery-saver.patch
  0024b-sfa14-11-usb-irq-line-phase1.patch
  0024c-sfa14-11-ext-display-sky28u1.patch
  0024d-sfa14-11-dp0-liveclk-reset-diag.patch
  0024e-sfa14-11-dp0-park-read-before-gate.patch
  0024f-sfa14-11-dp0-ctrl13-underrun-settle.patch
  0025a-sfa14-11-pcie-aspm-stage0-ro.patch
  0025b-sfa14-11-ext-display-single-vig3-sky28u1.patch
  0026a-dp0-ps8830-0x85-and-diag.patch
  0026b-power-sfa-profile-fixes.patch
  0026c-dualhead-gpu-diag.patch
  0026d-ext-cursor-park.patch
  0026e-dp0-clear-stale-ctl-and-dump.patch
  0027a-wifi-imsi-sleep-mask.patch
  0027b-wifi-kpower-idempotent.patch
  0027c-lid-wake-transition.patch
  0027d-wifi-mhi-m3-sleep.patch
)

echo "==> Applying KC patch series (${#KC_PATCHES[@]} patches)..."
for p in "${KC_PATCHES[@]}"; do
  apply_repo_patch "$p"
done

# 0002: ArmCpu IRQ init order — patch the generated build tree (not tracked in the repo).
PATCH2_NAME="0002-armcpu-irq-init-order.patch"
PATCH2="$REPO_ROOT/patches/$PATCH2_NAME"
[[ -f "$PATCH2" ]] || { echo "ERROR: missing $PATCH2" >&2; exit 1; }
if ! head -n 5 "$PATCH2" | grep -q '^--- ' || ! head -n 5 "$PATCH2" | grep -q '^+++ '; then
  echo "ERROR: $PATCH2 is not a unified diff (missing ---/+++ header)" >&2
  exit 1
fi
ARMCPU_FILES=()
if [[ -d "$TARGET/build" ]]; then
  while IFS= read -r f; do
    ARMCPU_FILES+=("$f")
  done < <(find "$TARGET/build" -type f -path '*/platform/ArmCpu/ArmCpu.cpp' | sort)
fi
if [[ ${#ARMCPU_FILES[@]} -eq 0 ]]; then
  echo "==> Note: build/*/platform/ArmCpu/ArmCpu.cpp not found under $TARGET/build; 0002 will be applied once the build tree exists."
else
  for ARMCPU in "${ARMCPU_FILES[@]}"; do
    rel="${ARMCPU#"$TARGET"/}"
    if grep -q "Newer kernels boot the processor from ml_processor_register" "$ARMCPU"; then
      echo "    present  $PATCH2_NAME ($rel)"
      record_patch "$PATCH2_NAME"
      record_file "$rel"
      continue
    fi
    echo "==> Patching ArmCpu IRQ init order in $rel..."
    cp -n "$ARMCPU" "${ARMCPU}.orig" 2>/dev/null || true
    if patch --batch -N "$ARMCPU" "$PATCH2"; then
      record_patch "$PATCH2_NAME"
      record_file "$rel"
      echo "    applied  $PATCH2_NAME ($rel)"
    else
      echo "ERROR: could not apply $PATCH2 to $rel" >&2
      exit 1
    fi
  done
fi

# 0003: UniXNU GOP max mode — applies to the UniXNU (edk2) repo, not this checkout.
echo "==> Note: patches/0003-unixnu-gop-max-mode.patch applies to the UniXNU bootloader repo (package/UniXNUPkg/Library/UniXNULib/Ui.c), not to $TARGET."

# Sync XNU series patches (0051-0056, 0058, 0059) into $TARGET/patches/xnu-x1e/ so fresh full builds pick them up.
XNU_SERIES_PATCHES=(
  0051-sfa14-sleep-bisect.patch
  0052-sfa14-sleep-runtime-bisect-and-gicv3-wfi.patch
  0053-sfa14-bootv-no-secondary-bars.patch
  0054-sfa14-sleep-gwdt-fix.patch
  0055-sfa14-sleep-park-state-machine.patch
  0056-sfa14-sleep-sysctl-hygiene.patch
  0058-sfa14-pm-ptrauth-override-checks.patch
  0059-sfa14-sleep-stage4-hppir-wait.patch
)
if [[ -f "$TARGET/patches/xnu-x1e/series" ]]; then
  echo "==> Registering XNU series patches (${#XNU_SERIES_PATCHES[@]} patches) in $TARGET/patches/xnu-x1e/..."
  for sp in "${XNU_SERIES_PATCHES[@]}"; do
    cp "$REPO_ROOT/patches/xnu/$sp" "$TARGET/patches/xnu-x1e/$sp"
    if ! grep -qxF "$sp" "$TARGET/patches/xnu-x1e/series"; then
      printf '%s\n' "$sp" >> "$TARGET/patches/xnu-x1e/series"
      echo "    added    patches/xnu-x1e/$sp"
    else
      echo "    present  patches/xnu-x1e/$sp"
    fi
  done
fi

# XNU source patches: work-interval diagnostics/instance fix (0012/0014) + S2Idle
# scaffold/runtime/bisection/GWDT/park/sysctl (0051-0056) + boot-v secondary-bar
# removal (0053) + ptrauth PM override checks (0058) + Stage 4 HPPIR bounded wait (0059).
# Full rebuild required whenever XNU patches change (do NOT use KC_ONLY=1).
XNU_PATCHES=(
  0012-xnu-work-interval-diag.patch
  0014-xnu-work-interval-instance.patch
  0051-sfa14-sleep-bisect.patch
  0052-sfa14-sleep-runtime-bisect-and-gicv3-wfi.patch
  0053-sfa14-bootv-no-secondary-bars.patch
  0054-sfa14-sleep-gwdt-fix.patch
  0055-sfa14-sleep-park-state-machine.patch
  0056-sfa14-sleep-sysctl-hygiene.patch
  0058-sfa14-pm-ptrauth-override-checks.patch
  0059-sfa14-sleep-stage4-hppir-wait.patch
)
XNU_ROOT=""
for cand in "$TARGET/build/xnu-x1e/xnu" "$TARGET/build/xnu-x1e"; do
  if [[ -f "$cand/bsd/kern/sys_work_interval.c" ]]; then XNU_ROOT="$cand"; break; fi
done
if [[ -n "$XNU_ROOT" ]]; then
  echo "==> Checking XNU patches (${#XNU_PATCHES[@]} patches) against $XNU_ROOT ..."
  for xp in "${XNU_PATCHES[@]}"; do
    name="xnu/$xp"
    p="$REPO_ROOT/patches/$name"
    [[ -f "$p" ]] || { echo "ERROR: missing $p" >&2; exit 1; }
    if grep -qxF "patch $name $(sha256_of "$p")" "$RECORDS"; then
      echo "    present  $name"
      continue
    fi
    if patch -p1 -d "$XNU_ROOT" --dry-run < "$p" >/dev/null 2>&1; then
      patch -p1 -d "$XNU_ROOT" < "$p"
      record_patch "$name"
      while IFS= read -r rel; do
        [[ -n "$rel" ]] || continue
        record_file "${XNU_ROOT#"$TARGET"/}/$rel"
      done < <(sed -n 's|^+++ [^/]*/||p' "$p" | grep -v '^/dev/null$' || true)
      echo "    applied  $name"
    elif patch -p1 -R -d "$XNU_ROOT" --dry-run < "$p" >/dev/null 2>&1; then
      record_patch "$name"
      while IFS= read -r rel; do
        [[ -n "$rel" ]] || continue
        record_file "${XNU_ROOT#"$TARGET"/}/$rel"
      done < <(sed -n 's|^+++ [^/]*/||p' "$p" | grep -v '^/dev/null$' || true)
      echo "    present  $name (already applied)"
    else
      echo "ERROR: $name does not apply cleanly to $XNU_ROOT" >&2
      exit 1
    fi
  done
else
  echo "==> Note: XNU source not found under $TARGET/build/xnu-x1e; apply patches/xnu/0012-*.patch and 0014-*.patch manually once unpacked (0051-0056/0058/0059 are registered in patches/xnu-x1e/series)."
fi

write_manifest

echo "==> Validating boot-args length (<= 1023 bytes)..."
BOOTCHECK="$TARGET/tools/check-bootargs-len.py"
if [[ -f "$BOOTCHECK" ]]; then
  python3 "$BOOTCHECK"
else
  echo "    tools/check-bootargs-len.py not found; using built-in fallback check"
  python3 - "$TARGET/config/unixnu.toml" <<'PY'
import re
import sys
from pathlib import Path

MAX_BOOTARGS_BYTES = 1023
path = Path(sys.argv[1])
if not path.is_file():
    print(f"WARNING: {path} not found; skipping boot-args length check")
    raise SystemExit(0)
text = path.read_text(encoding="utf-8")
entries = []
try:
    import tomllib
    for idx, entry in enumerate(tomllib.loads(text).get("entry", []), 1):
        if isinstance(entry, dict) and "args" in entry:
            entries.append((str(entry.get("id") or f"entry-{idx}"), entry["args"]))
except Exception:
    cur_id = None
    in_entry = False
    idx = 0
    for raw in text.splitlines():
        line = raw.strip()
        if re.fullmatch(r"\[\[\s*entry\s*\]\]\s*(?:#.*)?", line):
            in_entry = True
            idx += 1
            cur_id = f"entry-{idx}"
            continue
        if line.startswith("["):
            in_entry = False
            continue
        if not in_entry:
            continue
        m_id = re.match(r'^id\s*=\s*"([^"]*)"', line)
        if m_id:
            cur_id = m_id.group(1)
            continue
        m_args = re.fullmatch(r'args\s*=\s*"([^"\\]*)"\s*(?:#.*)?', line)
        if m_args:
            entries.append((cur_id, m_args.group(1)))
if not entries:
    print(f"ERROR: {path}: no [[entry]] with args found", file=sys.stderr)
    raise SystemExit(1)
errors = []
max_seen = 0
for entry_id, args in entries:
    if not isinstance(args, str):
        errors.append(f"entry '{entry_id}' args must be a string")
        continue
    nbytes = len(args.encode("utf-8"))
    max_seen = max(max_seen, nbytes)
    if not args.isascii() or "\0" in args:
        errors.append(f"entry '{entry_id}' requires ASCII boot args without NUL")
    if nbytes > MAX_BOOTARGS_BYTES:
        errors.append(f"entry '{entry_id}' args is {nbytes} bytes (limit {MAX_BOOTARGS_BYTES}; XNU BOOT_LINE_LENGTH=1024)")
if errors:
    for err in errors:
        print(f"ERROR: {err}", file=sys.stderr)
    raise SystemExit(1)
print(f"OK (fallback): {path.name}: {len(entries)} entries checked, max {max_seen}/{MAX_BOOTARGS_BYTES} bytes")
PY
fi
echo "==> Done."
