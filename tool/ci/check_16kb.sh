#!/usr/bin/env bash
# CI only: Google Play's 16 KB page-size check for the release APKs.
#  1. zipalign -c -P 16 -v 4: uncompressed .so files in each APK are
#     16 KB-aligned inside the zip.
#  2. Every .so for arm64-v8a and x86_64 has all ELF LOAD segments aligned
#     to at least 2**14 (16 KB), read with llvm-readelf from the NDK (and
#     re-checked by a small ELF reader, so the verdict never depends on the
#     tool's output format).
# Usage: check_16kb.sh APK_DIR [OUT_FILE]   Exit 1 on any failure.
set -uo pipefail
DIR="${1:-build/app/outputs/flutter-apk}"
OUT="${2:-16kb-report.txt}"
SDK="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
ZIPALIGN=$(ls -d "$SDK"/build-tools/*/zipalign 2>/dev/null | sort -V | tail -1)
READELF=$(ls -d "$SDK"/ndk/*/toolchains/llvm/prebuilt/linux-x86_64/bin/llvm-readelf 2>/dev/null | sort -V | tail -1)
fail=0
: > "$OUT"
log() { echo "$*" | tee -a "$OUT"; }
log "zipalign: ${ZIPALIGN:-not found}"
log "llvm-readelf: ${READELF:-not found}"

for apk in "$DIR"/app-*-release.apk; do
  [ -f "$apk" ] || continue
  log "== zipalign -c -P 16 -v 4 $(basename "$apk")"
  if [ -n "$ZIPALIGN" ]; then
    if "$ZIPALIGN" -c -P 16 -v 4 "$apk" > /tmp/za.txt 2>&1; then
      log "   PASS ($(grep -c '\.so' /tmp/za.txt) .so entries checked)"
      grep '\.so' /tmp/za.txt | sed 's/^/   /' >> "$OUT"
    else
      log "   FAIL"; grep -iE 'BAD|\.so|fail' /tmp/za.txt | sed 's/^/   /' | tee -a "$OUT"; fail=1
    fi
  else
    log "   zipalign missing"; fail=1
  fi
done

python3 - "$DIR" "$READELF" "$OUT" <<'PY' || fail=1
import struct, subprocess, sys, zipfile, glob, os
d, readelf, out = sys.argv[1], sys.argv[2], sys.argv[3]
log = open(out, 'a')
def p(s):
    print(s); log.write(s + '\n')
def loads(data):
    # ELF64 little endian (arm64 / x86_64): (p_offset, p_align) of PT_LOAD
    assert data[:4] == b'\x7fELF' and data[4] == 2
    phoff, = struct.unpack_from('<Q', data, 0x20)
    phentsize, phnum = struct.unpack_from('<HH', data, 0x36)
    r = []
    for i in range(phnum):
        o = phoff + i * phentsize
        ptype, = struct.unpack_from('<I', data, o)
        if ptype == 1:
            r.append(struct.unpack_from('<Q', data, o + 48)[0])
    return r
bad = 0
for apk in sorted(glob.glob(os.path.join(d, 'app-*-release.apk'))):
    z = zipfile.ZipFile(apk)
    for abi in ('arm64-v8a', 'x86_64'):
        sos = [n for n in z.namelist() if n.startswith(f'lib/{abi}/') and n.endswith('.so')]
        if not sos:
            continue
        p(f'== {os.path.basename(apk)} lib/{abi}')
        for n in sos:
            data = z.read(n)
            al = loads(data)
            ok = all(a >= 16384 for a in al)
            tool = ''
            if readelf and os.path.exists(readelf):
                tmp = '/tmp/_so'
                open(tmp, 'wb').write(data)
                txt = subprocess.run([readelf, '-lW', tmp], capture_output=True, text=True).stdout
                aligns = [l.split()[-1] for l in txt.splitlines() if l.strip().startswith('LOAD')]
                tool = ' readelf=' + ','.join(aligns)
            p(f'   {"PASS" if ok else "FAIL"} {n.split("/")[-1]} LOAD align min=2**{min(al).bit_length()-1} ({len(al)} LOAD){tool}')
            if not ok:
                bad += 1
p(f'16KB ELF check: {"PASS" if bad == 0 else f"FAIL ({bad} .so)"}')
sys.exit(1 if bad else 0)
PY
[ "$fail" = 0 ] && log "16KB CHECK: PASS" || log "16KB CHECK: FAIL"
exit $fail
