# Changelog

All notable changes to **ABASIC PLUS 64-Bit Transcompiler (`xbc`)** are documented in this file in accordance with GNU GPL v3 Section 5(a).

### 2026-12-15 — Added comments in main.bas about developed with ai assistance
- **Modified by:** azazelqc
- **Date:** 2026-12-15
- **Files changed:** `src/main.bas`

### 2026-12-15 — Ensured greater ANSI compliance and corrected Call Graphics(4) for multicolor sprites
- **Modified by:** azazelqc
- **Date:** 2026-12-15
- **Files changed:** `ansi_compliance_testing/results.log,bin/xbc build/build_deb.sh,inc/interpreter.bi inc/vdp_render.bi,inc/xb_api.bi src/main.bas,src/parcer.bas tests/compile_results.log`

### 2026-12-11 — Fixed error where input: spawned a new line
- **Modified by:** azazelqc
- **Date:** 2026-12-11
- **Files changed:** `src/parcer.bak,src/parcer.bas src/parcer.bas.bak,src/parcer.bas.bak2 src/parcer.bas.bak3,src/parcer.bas.bak4`

### 2026-12-10 — Add ANSI X3.113-1987 (Full BASIC) conformance support and compliance suite
- **Modified by:** azazelqc
- **Date:** 2026-12-10
- **Files changed:** `src/parcer.bas,src/parcer.bas.bak src/parcer.bas.bak2,src/parcer.bas.bak3 src/parcer.bas.bak4`

### 2026-12-10 — Re-introduced error on accident breaking ansi complaince.  fixed
- **Modified by:** azazelqc
- **Date:** 2026-12-10
- **Files changed:** `src/parcer.bak,src/parcer.bas`

### 2026-12-10 — Ansi Compliance
- **Modified by:** azazelqc
- **Date:** 2026-12-10
- **Files changed:** `bin/xbc,inc/xb_api.bi src/parcer.bas,tests/compile_results.log`

### 2026-12-09 — feat: add 1964 Dartmouth MAT algebra, multi-var NEXT, and POSIX FORK support
- **Modified by:** azazelqc
- **Date:** 2026-12-09
- **Files changed:** `inc/xb_api.bi,inc/xb_dos.bi src/parcer.bas`

### 2026-12-09 — Fixed corrupted build script
- **Modified by:** azazelqc
- **Date:** 2026-12-09
- **Files changed:** `build/build_deb.sh`

### 2026-12-09 — Corrected Build Script to include Changelogs into git push
- **Modified by:** azazelqc
- **Date:** 2026-12-09
- **Files changed:** `build/build_deb.sh`

## - 2026-12-09
### Added
- 64-bit Linux (`x86_64`) source-to-source BASIC transcompiler (`parcer`) and runtime (`inc/*.bi`).
- Support for 1964 Dartmouth BASIC, 1978 ANSI X3.60 Minimal BASIC, 1981 TI-99/4A Extended BASIC, 1987 Myarc Geneve 9640 ABASIC, and 2026 ABASIC PLUS extensions.
- 5-tier historical conformance test suite (`tests/test_suite.sh`).
- Debian `.deb` packaging script (`build/build_deb.sh`) with interactive FreeBASIC 1.10.1 setup.

### Fixed
- Routed `SUB` bodies and `SUBEND`/`SUBEXIT` statements cleanly into `xb_converted_subs.bi`.
- Moved `ON ... GOSUB` return labels outside `Select Case` blocks.
- Added `RPT` and `SEG` to built-in function recognition so they are not misclassified as arrays.
- Added 2 ms non-blocking `EAGAIN` retry for TCP loopback socket polling in `CALL KEY(#ch, B%, BS%)`.
