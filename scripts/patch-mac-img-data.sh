#!/usr/bin/env bash
# Patch an offline macOS 27 APFS Data volume inside mac.img on an Apple Silicon Mac:
#   1. Disables CoreAnimation framebuffer/IOSurface compression & deep framebuffer
#      (CAEnableFramebufferCompression=0, CAEnableIOSurfaceCompression=0, CAEnableDeepFramebuffer=0)
#      in both /Library/Preferences/com.apple.windowserver.plist and .GlobalPreferences.plist
#   2. Installs ad-hoc signed x1e-absentd into /usr/local/libexec/x1e-absentd (if provided)
#   3. Copies Acer SFA14-11 Qualcomm firmware into /private/var/firmware/qcom/x1e80100/ACER/SFA14-11/ (if provided)
#
# Usage:
#   ./scripts/patch-mac-img-data.sh [path/to/mac.img]
#
# Optional env vars:
#   DATA_UUID       APFS Data volume UUID (auto-detected by Role/Name "Data" if unset)
#   ABSENTD_BIN     Path to signed arm64 x1e-absentd binary (or auto-pulled via SFA14_HOST)
#   ACER_FW_DIR     Path to local ACER/SFA14-11 firmware dir (or auto-pulled via SFA14_HOST)
#   SFA14_HOST      SSH host alias to fetch x1e-absentd & firmware from (default: sfa14)
set -euo pipefail

IMG="${1:-$HOME/Workspace/probe/hackintosh/macvm-26C62/mac.img}"
SFA14_HOST="${SFA14_HOST:-sfa14}"
STAGE="/tmp/sfa14-data-stage-$$"
MNT="/tmp/sfa14-mac-data-$$"

[[ -f "$IMG" ]] || { echo "ERROR: missing disk image: $IMG" >&2; exit 1; }

WHOLE_DISK=""
cleanup() {
  if [[ -d "$MNT" ]] && mount | grep -q " on $MNT "; then
    sudo diskutil unmount force "$MNT" >/dev/null 2>&1 || true
  fi
  rmdir "$MNT" >/dev/null 2>&1 || true
  if [[ -n "$WHOLE_DISK" ]]; then
    hdiutil detach "$WHOLE_DISK" -force >/dev/null 2>&1 || true
  fi
  rm -rf "$STAGE"
}
trap cleanup EXIT

mkdir -p "$STAGE/fw" "$MNT"

if [[ -z "${ABSENTD_BIN:-}" ]]; then
  if scp -q "${SFA14_HOST}:~/Snapdragon-Hackintosh/build/x1e-absentd" "$STAGE/x1e-absentd" 2>/dev/null; then
    ABSENTD_BIN="$STAGE/x1e-absentd"
  fi
fi

if [[ -z "${ACER_FW_DIR:-}" ]]; then
  if scp -q "${SFA14_HOST}:/lib/firmware/qcom/x1e80100/ACER/SFA14-11/*" "$STAGE/fw/" 2>/dev/null; then
    ACER_FW_DIR="$STAGE/fw"
  fi
fi

WHOLE_DISK="$(hdiutil attach -imagekey diskimage-class=CRawDiskImage -nomount "$IMG" | awk '/GUID_partition_scheme/{print $1; exit}')"
[[ -n "$WHOLE_DISK" ]] || { echo "ERROR: could not find GUID_partition_scheme disk for $IMG" >&2; exit 1; }
echo "==> Attached $IMG -> $WHOLE_DISK"

# Resolve the APFS Data volume through diskutil's plist tree:
#   WHOLE_DISK -> Containers[].PhysicalStores[].DeviceIdentifier -> that container's Volumes[Roles contains Data].
# A manually supplied DATA_UUID is still checked against that container only, so a host volume UUID is rejected.
resolve_data_device() {
  local raw="${WHOLE_DISK##*/}"
  local wanted="${DATA_UUID:-}"
  python3 - "$raw" "$wanted" <<'PY'
import plistlib
import shutil
import subprocess
import sys

raw, wanted = sys.argv[1], sys.argv[2]
diskutil = shutil.which("diskutil") or "/usr/sbin/diskutil"
proc = subprocess.run([diskutil, "apfs", "list", "-plist"], capture_output=True)
if proc.returncode != 0:
    detail = proc.stderr.decode(errors="replace").strip()
    print(f"ERROR: diskutil apfs list -plist failed: {detail}", file=sys.stderr)
    raise SystemExit(1)
try:
    data = plistlib.loads(proc.stdout)
except Exception as exc:
    print(f"ERROR: cannot parse diskutil apfs list -plist: {exc}", file=sys.stderr)
    raise SystemExit(1)
containers = [
    c for c in data.get("Containers", [])
    if any(str(ps.get("DeviceIdentifier", "")).startswith(raw + "s") for ps in c.get("PhysicalStores", []))
]
if not containers:
    print(f"ERROR: no APFS container backed by {raw} in diskutil apfs list", file=sys.stderr)
    raise SystemExit(1)
volumes = []
for c in containers:
    for v in c.get("Volumes", []):
        roles = v.get("Roles") or []
        name = str(v.get("Name", ""))
        if "Data" in roles or name == "Data" or name.endswith(" - Data"):
            volumes.append(v)
if not volumes:
    print(f"ERROR: APFS container for {raw} has no Data volume", file=sys.stderr)
    raise SystemExit(1)
vol = volumes[0]
if wanted:
    w = wanted.strip().lower()
    matches = [
        v for v in volumes
        if str(v.get("APFSVolumeUUID", "")).lower() == w or str(v.get("DeviceIdentifier", "")).lower() == w
    ]
    if not matches:
        print(
            f"ERROR: DATA_UUID={wanted} does not belong to {raw} "
            f"(Data volume is {vol.get('DeviceIdentifier')} / {vol.get('APFSVolumeUUID')})",
            file=sys.stderr,
        )
        raise SystemExit(1)
    vol = matches[0]
elif len(volumes) > 1:
    ids = ", ".join(str(v.get("DeviceIdentifier")) for v in volumes)
    print(f"ERROR: multiple Data volumes under {raw} ({ids}); set DATA_UUID=", file=sys.stderr)
    raise SystemExit(1)
print(vol["DeviceIdentifier"])
PY
}
DATA_DEV="$(resolve_data_device)" || { echo "ERROR: could not resolve APFS Data volume for $WHOLE_DISK (set DATA_UUID= to a Data volume of this image)" >&2; exit 1; }
[[ -n "$DATA_DEV" ]] || { echo "ERROR: could not auto-detect APFS Data volume for $WHOLE_DISK; set DATA_UUID=" >&2; exit 1; }
echo "==> Mounting Data volume $DATA_DEV at $MNT"

sudo diskutil mount -mountPoint "$MNT" "$DATA_DEV"
sudo diskutil enableOwnership "$MNT"

echo "==> Writing CoreAnimation / WindowServer preferences..."
for p in "$MNT/Library/Preferences/com.apple.windowserver" \
         "$MNT/Library/Preferences/.GlobalPreferences"; do
  sudo defaults write "$p" CAEnableFramebufferCompression -int 0
  sudo defaults write "$p" CAEnableIOSurfaceCompression -int 0
  sudo defaults write "$p" CAEnableDeepFramebuffer -int 0
done
sudo chmod 644 "$MNT/Library/Preferences/com.apple.windowserver.plist" \
               "$MNT/Library/Preferences/.GlobalPreferences.plist"

if [[ -n "${ABSENTD_BIN:-}" && -f "$ABSENTD_BIN" ]]; then
  echo "==> Installing x1e-absentd..."
  sudo mkdir -p "$MNT/usr/local/libexec"
  sudo install -o root -g wheel -m 755 "$ABSENTD_BIN" "$MNT/usr/local/libexec/x1e-absentd"
else
  echo "==> Skipping x1e-absentd (not provided / could not fetch from $SFA14_HOST)"
fi

if [[ -n "${ACER_FW_DIR:-}" && -d "$ACER_FW_DIR" ]]; then
  shopt -s nullglob
  FW_FILES=("$ACER_FW_DIR"/*)
  shopt -u nullglob
  if [[ ${#FW_FILES[@]} -eq 0 ]]; then
    echo "==> Skipping Acer firmware (no files in $ACER_FW_DIR)"
  else
    echo "==> Copying Acer SFA14-11 Qualcomm firmware (${#FW_FILES[@]} file(s))..."
    sudo mkdir -p "$MNT/private/var/firmware/qcom/x1e80100/ACER/SFA14-11"
    sudo cp -f "${FW_FILES[@]}" "$MNT/private/var/firmware/qcom/x1e80100/ACER/SFA14-11/"
    sudo chown -R root:wheel "$MNT/private/var/firmware"
  fi
else
  echo "==> Skipping Acer firmware (not provided / could not fetch from $SFA14_HOST)"
fi

echo "==> Verifying installed preferences & files:"
defaults read "$MNT/Library/Preferences/com.apple.windowserver"
defaults read "$MNT/Library/Preferences/.GlobalPreferences"
ls -la "$MNT/usr/local/libexec/x1e-absentd" 2>/dev/null || true
ls -la "$MNT/private/var/firmware/qcom/x1e80100/ACER/SFA14-11/" 2>/dev/null || true

echo "==> Done! Now delta-sync to $SFA14_HOST:"
echo "    rsync -av --inplace --progress \"$IMG\" ${SFA14_HOST}:~/mac.img"
