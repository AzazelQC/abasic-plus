#!/bin/bash
# ABASIC PLUS 64-Bit Transcompiler & Runtime
# Copyright (C) 2026 azazelqc (ABASIC PLUS Project)
# Licensed under the GNU General Public License v3.0 or later.
set -e

PKG_NAME="abasic-plus"
VERSION="1.0.1"
ARCH="amd64"
XBC_ROOT="/opt/xbc"
STAGING_DIR=$(mktemp -d /tmp/${PKG_NAME}_${VERSION}_${ARCH}.XXXXXX)
trap 'rm -rf "$STAGING_DIR"' EXIT

cd "$XBC_ROOT"

# 1. Rebuild parcer so the packaged binary matches src/parcer.bas
echo "=== Building parcer ==="
mkdir -p bin build
fbc src/parcer.bas -x bin/parcer

# 2. Create target directory layout inside staging tree
mkdir -p "$STAGING_DIR/DEBIAN"
mkdir -p "$STAGING_DIR/opt/xbc/bin"
mkdir -p "$STAGING_DIR/opt/xbc/build"
mkdir -p "$STAGING_DIR/opt/xbc/doc"
mkdir -p "$STAGING_DIR/opt/xbc/examples"
mkdir -p "$STAGING_DIR/opt/xbc/inc"
mkdir -p "$STAGING_DIR/opt/xbc/src"
mkdir -p "$STAGING_DIR/opt/xbc/tests"
mkdir -p "$STAGING_DIR/usr/local/bin"

# 3. Copy compiler, runtime, license, docs, examples, tests, and build script
cp bin/parcer "$STAGING_DIR/opt/xbc/bin/"
cp src/main.bas src/parcer.bas "$STAGING_DIR/opt/xbc/src/"
cp inc/*.bi "$STAGING_DIR/opt/xbc/inc/"
cp build/build_deb.sh "$STAGING_DIR/opt/xbc/build/"
[ -f LICENSE ] && cp LICENSE "$STAGING_DIR/opt/xbc/"
[ -f README.md ] && cp README.md "$STAGING_DIR/opt/xbc/"
cp -r doc/* "$STAGING_DIR/opt/xbc/doc/" 2>/dev/null || true
cp -r examples/* "$STAGING_DIR/opt/xbc/examples/" 2>/dev/null || true
cp tests/test_suite.sh tests/*.bas "$STAGING_DIR/opt/xbc/tests/" 2>/dev/null || true

# Safety filter: exclude any third-party copyrighted BASIC listings from the .deb
rm -f "$STAGING_DIR/opt/xbc/examples/Legacy_Code/SUPERSTARTREK.BAS" \
      "$STAGING_DIR/opt/xbc/examples/Legacy_Code/HAMURABI.BAS"

# 4. Install multi-user safe /opt/xbc/bin/xbc wrapper (uses per-run /tmp workspace)
cat << 'XBC_EOF' > "$STAGING_DIR/opt/xbc/bin/xbc"
#!/bin/bash
# ABASIC PLUS 64-Bit Transcompiler & Runtime
# Copyright (C) 2026 azazelqc (ABASIC PLUS Project)
# Licensed under the GNU General Public License v3.0 or later.
set -e

if [ -z "$1" ] || [ -z "$2" ]; then
    echo "Extended Basic Transcompiler - Version 1.0.1 (2026-12-02), built for linux-x86_64 (64bit)"
    echo "Copyright (C) 2026 azazelqc (ABASIC PLUS Project)"
    echo
    echo "usage:  xbc  <input_file>  <output_binary>"
    echo
    exit 1
fi

SRC_FILE=$(realpath "$1")
OUT_FILE=$(realpath -m "$2")
WORK_DIR=$(mktemp -d /tmp/xbc_build.XXXXXX)
trap 'rm -rf "$WORK_DIR"' EXIT

mkdir -p "$WORK_DIR/.trans_code"
ln -s /opt/xbc/inc "$WORK_DIR/inc"
ln -s /opt/xbc/src "$WORK_DIR/src"

cd "$WORK_DIR"

FIRST_LINE=$(head -n 1 "$SRC_FILE" | tr -d ' \t\r')
if [ "$FIRST_LINE" = "'#RAW_FB" ]; then
    echo "' RAW_FB mode" > .trans_code/xb_converted_variables.bi
    echo "' RAW_FB mode" > .trans_code/xb_converted_subs.bi
    echo "' RAW_FB mode" > .trans_code/xb_converted_data.bi
    cp "$SRC_FILE" .trans_code/xb_converted_program.bi
else
    /opt/xbc/bin/parcer "$SRC_FILE"
fi

fbc -mt -i inc -i . src/main.bas -x "$OUT_FILE"
XBC_EOF

chmod 755 "$STAGING_DIR/opt/xbc/bin/xbc" \
          "$STAGING_DIR/opt/xbc/bin/parcer" \
          "$STAGING_DIR/opt/xbc/build/build_deb.sh" \
          "$STAGING_DIR/opt/xbc/tests/test_suite.sh"

ln -s /opt/xbc/bin/xbc "$STAGING_DIR/usr/local/bin/xbc"

# 5. Include FreeBASIC: depend on apt package if installed via dpkg, or bundle /usr/local install
FBC_DEP=""
if dpkg -s freebasic >/dev/null 2>&1; then
    FBC_DEP="freebasic, "
else
    echo "=== Bundling FreeBASIC runtime/compiler ==="
    FBC_BIN=$(command -v fbc)
    mkdir -p "$STAGING_DIR/usr/local/bin" "$STAGING_DIR/usr/local/lib" "$STAGING_DIR/usr/local/include"
    cp "$FBC_BIN" "$STAGING_DIR/usr/local/bin/fbc"
    [ -d /usr/local/lib/freebasic ] && cp -r /usr/local/lib/freebasic "$STAGING_DIR/usr/local/lib/"
    [ -d /usr/local/include/freebasic ] && cp -r /usr/local/include/freebasic "$STAGING_DIR/usr/local/include/"
fi

# 6. Write DEBIAN/control with all required C, audio, speech, and X11/OpenGL dev libraries
cat << CTRL_EOF > "$STAGING_DIR/DEBIAN/control"
Package: ${PKG_NAME}
Version: ${VERSION}
Section: devel
Priority: optional
Architecture: ${ARCH}
Maintainer: azazelqc <azazelqc@https://github.com>
Depends: ${FBC_DEP}gcc, libc6-dev, libespeak-ng-dev, libpulse-dev, libx11-dev, libxext-dev, libxpm-dev, libxrandr-dev, libxrender-dev, libgl1-mesa-dev, libncurses-dev
Description: ABASIC PLUS 64-Bit Transcompiler for TI-99/4A & Geneve 9640 BASIC
 Source-to-source BASIC compiler targeting 64-bit Linux native executables
 with TMS9918A/v9938 VDP graphics, sprites, TMS9919 sound, and espeak-ng speech.
CTRL_EOF

# 7. Build the .deb into /opt/xbc/build/ (or custom path passed as $1)
OUT_DEB="${1:-$XBC_ROOT/build/${PKG_NAME}_${VERSION}_${ARCH}.deb}"
dpkg-deb --build --root-owner-group "$STAGING_DIR" "$OUT_DEB"

echo
echo "=== Package Built Successfully ==="
echo "Output : $OUT_DEB"
echo "Install: sudo apt install $OUT_DEB"
