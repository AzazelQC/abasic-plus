[![Historical Conformance Suite](https://shields.io)](https://github.com)
[![GitHub Release](https://shields.io)](https://github.com)
[![Platform](https://shields.io)](https://github.com)
[![License: GPL v3](https://shields.io)](https://github.com)

**ABASIC PLUS (`xbc`)** compiles 60+ years of classic BASIC—from 1964 Dartmouth BASIC, 1978 ANSI X3.60 Minimal BASIC, and 1987 ANSI X3.113 Full BASIC to TI-99/4A Extended BASIC (1981) and Myarc Geneve 9640 ABASIC (1987)—directly into standalone 64-bit Linux (`x86_64`) native binaries.

Instead of running inside a slow CPU emulator, your BASIC programs compile to native machine code backed by a multithreaded hardware-emulation runtime featuring TMS9918A / v9938 VDP graphics (up to 1920×1024 32-bit RGBA / 24-bit RGB), 32 hardware sprites with pixel-accurate collision, TMS9919 4-channel sound, `espeak-ng` speech synthesis, MDOS path translation (`HDS1.`, `DSK1.`), and native POSIX TCP/IP sockets.

---

### Runtime Execution Flags

Compiled binaries accept the following command-line options at runtime:

```text
Usage: ./{program.bin} [--SPLASH] [--HEADLESS|--SILENT-EXIT] [--ANSI-BASIC] [--TI-BASIC|--ABASIC]
```

#### Display & Startup

| Flag | Description |
| :--- | :--- |
| `--SPLASH` | Display a classic-style system power-on splash screen (requires `--TI-BASIC`). |

#### Prompting & I/O Controls

| Flag | Description |
| :--- | :--- |
| `--HEADLESS` | Use standard I/O (`stdin`/`stdout`) instead of the graphical VDP interface. |
| `--SILENT-EXIT` | Skip the `"Press Any Key to Exit"` prompt when the program finishes (implied by `--HEADLESS`). |

#### Compatibility & Dialect Modes

| Flag | Description |
| :--- | :--- |
| `--ANSI-BASIC` | Enforce full ANSI Minimal & Full BASIC test suite compliance. |
| `--TI-BASIC` | Start with a classic green screen in `32×24` Extended BASIC Graphics Mode. |
| `--ABASIC` | Start the program in Text Mode 2 (`80×24` text). |
