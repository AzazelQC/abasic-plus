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
[ -f README.md ] [ -f README.md ] && cp README.md "$STAGING_DIR/opt/xbc/"[ -f README.md ] && cp README.md "$STAGING_DIR/opt/xbc/" cp README.md "$STAGING_DIR/opt/xbc/"
[ -f CHANGELOG.md ] [ -f README.md ] && cp README.md "$STAGING_DIR/opt/xbc/"[ -f README.md ] && cp README.md "$STAGING_DIR/opt/xbc/" cp CHANGELOG.md "$STAGING_DIR/opt/xbc/"
cp -r doc/* "$STAGING_DIR/opt/xbc/doc/" 2>/dev/null || true
cp -r examples/* "$STAGING_DIR/opt/xbc/examples/" 2>/dev/null || true
cp tests/test_suite.sh tests/*.bas "$STAGING_DIR/opt/xbc/tests/" 2>/dev/null || true

# Exclude any third-party copyrighted BASIC listings
rm -f "$STAGING_DIR/opt/xbc/examples/Legacy_Code/SUPERSTARTREK.BAS" \
      "$STAGING_DIR/opt/xbc/examples/Legacy_Code/HAMURABI.BAS"

# 4. Install multi-user safe /opt/xbc/bin/xbc wrapper with interactive fbc check/installer
cat << 'XBC_EOF' > "$STAGING_DIR/opt/xbc/bin/xbc"
#!/bin/bash
# ABASIC PLUS 64-Bit Transcompiler & Runtime
# Copyright (C) 2026 azazelqc (ABASIC PLUS Project)
# Licensed under the GNU General Public License v3.0 or later.
set -e

export PATH="/opt/xbc/freebasic/bin:$PATH"

ensure_fbc() {
    if command -v fbc >/dev/null 2>&1; then
        return 0
    fi

    echo "FreeBASIC compiler (fbc) was not found on this system."
    echo "ABASIC PLUS requires FreeBASIC (x86_64) as its backend code generator."
    echo
    echo "How would you like to install FreeBASIC?"
    echo "  [1] Download & install official FreeBASIC 1.10.1 into /opt/xbc/freebasic (Recommended)"
    echo "  [2] Add FreeBASIC APT repository/PPA and install via apt"
    echo "  [3] Cancel (I will install fbc manually)"
    echo
    read -r -p "Select an option [1-3]: " CHOICE

    case "$CHOICE" in
        1)
            echo "Downloading FreeBASIC 1.10.1 (linux-x86_64)..."
            TMP_FB=$(mktemp -d /tmp/fbc_install.XXXXXX)
            trap 'rm -rf "$TMP_FB"' RETURN
            FB_URL="https://github.com"
            if command -v curl >/dev/null 2>&1; then
                curl -fL "$FB_URL" -o "$TMP_FB/fbc.tar.xz"
            else
                wget -O "$TMP_FB/fbc.tar.xz" "$FB_URL"
            fi
            tar -xJf "$TMP_FB/fbc.tar.xz" -C "$TMP_FB"
            FB_DIR=$(find "$TMP_FB" -maxdepth 1 -type d -name "FreeBASIC-*" | head -n 1)
            sudo mkdir -p /opt/xbc/freebasic
            sudo cp -r "$FB_DIR"/* /opt/xbc/freebasic/
            export PATH="/opt/xbc/freebasic/bin:$PATH"
            echo "FreeBASIC installed to /opt/xbc/freebasic."
            ;;
        2)
            echo "Adding FreeBASIC repository and installing freebasic..."
            if command -v add-apt-repository >/dev/null 2>&1; then
                sudo add-apt-repository -y ppa:nickolas-p/freebasic || true
            fi
            sudo apt-get update && sudo apt-get install -y freebasic
            ;;
        *)
            echo "Aborted. Please install FreeBASIC (fbc) and re-run xbc."
            exit 1
            ;;
    esac
}

if [ -z "$1" ] || [ -z "$2" ]; then
    echo "Extended Basic Transcompiler - Version 1.0.1 (2026-12-02), built for linux-x86_64 (64bit)"
    echo "Copyright (C) 2026 azazelqc (ABASIC PLUS Project)"
    echo
    echo "usage:  xbc  <input_file>  <output_binary>"
    echo
    exit 1
fi

ensure_fbc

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

# 5. Add postinst notice if fbc isn't installed yet
cat << 'POST_EOF' > "$STAGING_DIR/DEBIAN/postinst"
#!/bin/sh
set -e
if ! command -v fbc >/dev/null 2>&1 && [ ! -x /opt/xbc/freebasic/bin/fbc ]; then
    echo ""
    echo "NOTE: FreeBASIC (fbc) is not currently installed."
    echo "      Run 'xbc <file.bas> <out>' to automatically download and configure FreeBASIC."
    echo ""
fi
exit 0
POST_EOF

chmod 755 "$STAGING_DIR/DEBIAN/postinst" \
          "$STAGING_DIR/opt/xbc/bin/xbc" \
          "$STAGING_DIR/opt/xbc/bin/parcer" \
          "$STAGING_DIR/opt/xbc/build/build_deb.sh" \
          "$STAGING_DIR/opt/xbc/tests/test_suite.sh"

ln -s /opt/xbc/bin/xbc "$STAGING_DIR/usr/local/bin/xbc"

# 6. Write DEBIAN/control with all required C, audio, speech, and X11/OpenGL dev libraries
cat << CTRL_EOF > "$STAGING_DIR/DEBIAN/control"
Package: ${PKG_NAME}
Version: ${VERSION}
Section: devel
Priority: optional
Architecture: ${ARCH}
Maintainer: azazelqc <azazelqc@https://github.com>
Depends: gcc, libc6-dev, curl | wget, xz-utils, libespeak-ng-dev, libpulse-dev, libx11-dev, libxext-dev, libxpm-dev, libxrandr-dev, libxrender-dev, libgl1-mesa-dev, libncurses-dev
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
