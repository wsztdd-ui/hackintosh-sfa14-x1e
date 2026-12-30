#!/usr/bin/env bash
# Install NativeAdrenoMetalV2.bundle and XnuCpuMetal.bundle into an offline mac.img APFS Data volume.
set -euo pipefail

IMG="${1:-$HOME/Workspace/probe/hackintosh/macvm-26C62/mac.img}"
XNU_CPU_BUNDLE="${XNU_CPU_BUNDLE:-$HOME/Workspace/probe/hackintosh/hackintosh-sfa14-x1e/upstream/xnulinux/gpu/xnu-cpu-metal/dist/XnuCpuMetal.bundle}"
ADRENO_BUNDLE="${ADRENO_BUNDLE:-$HOME/x1e-native-metal/build-bundle/NativeAdrenoMetalV2.bundle}"
MNT="/tmp/macvm-data-$$"

[[ -f "$IMG" ]] || { echo "Missing $IMG" >&2; exit 1; }
[[ -d "$XNU_CPU_BUNDLE" ]] || { echo "Missing $XNU_CPU_BUNDLE" >&2; exit 1; }
[[ -d "$ADRENO_BUNDLE" ]] || { echo "Missing $ADRENO_BUNDLE" >&2; exit 1; }

WHOLE_DISK="$(hdiutil attach -imagekey diskimage-class=CRawDiskImage -nomount "$IMG" | awk '/GUID_partition_scheme/{print $1; exit}')"
[[ -n "$WHOLE_DISK" ]] || { echo "ERROR: could not find GUID_partition_scheme disk for $IMG" >&2; exit 1; }
echo "Attached $IMG -> $WHOLE_DISK"

cleanup() {
  if mount | grep -q " on $MNT "; then
    sudo diskutil unmount force "$MNT" >/dev/null 2>&1 || true
  fi
  rmdir "$MNT" >/dev/null 2>&1 || true
  hdiutil detach "$WHOLE_DISK" -force >/dev/null 2>&1 || true
}
trap cleanup EXIT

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
[[ -n "$DATA_DEV" ]] || { echo "Could not locate APFS Data volume for $WHOLE_DISK; set DATA_UUID=" >&2; exit 1; }

mkdir -p "$MNT"
sudo diskutil mount -mountPoint "$MNT" "$DATA_DEV"
sudo diskutil enableOwnership "$MNT"

GPUB="$MNT/Library/GPUBundles"
sudo mkdir -p "$GPUB"

echo "==> Installing XnuCpuMetal.bundle..."
sudo rm -rf "$GPUB/XnuCpuMetal.bundle"
sudo ditto "$XNU_CPU_BUNDLE" "$GPUB/XnuCpuMetal.bundle"

echo "==> Installing NativeAdrenoMetalV2.bundle..."
sudo rm -rf "$GPUB/NativeAdrenoMetalV2.bundle"
sudo ditto "$ADRENO_BUNDLE" "$GPUB/NativeAdrenoMetalV2.bundle"
sudo chmod -R go-w "$GPUB/NativeAdrenoMetalV2.bundle"
sudo codesign --force --sign - --pagesize 4096 --identifier org.x1e.NativeAdrenoMetalV2 "$GPUB/NativeAdrenoMetalV2.bundle"
sudo touch "$GPUB/NativeAdrenoMetal.publish"
sudo chmod 644 "$GPUB/NativeAdrenoMetal.publish"

sudo chown -R root:wheel "$GPUB"
sudo codesign --verify --strict "$GPUB/NativeAdrenoMetalV2.bundle"
ls -la "$GPUB"
echo "==> Done! Both bundles installed into $IMG."
