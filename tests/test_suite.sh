#!/bin/bash
# ABASIC PLUS 64-Bit Transcompiler & Runtime
# Copyright (C) 2026 azazelqc (ABASIC PLUS Project)
# Licensed under the GNU General Public License v3.0 or later.
set -u

cd /opt/xbc || exit 1
mkdir -p tests /opt/tmp
chmod 777 /opt/tmp 2>/dev/null || true

# Rebuild parcer first to ensure latest compiler rules are active
echo "=== Building parcer ==="
if ! fbc src/parcer.bas -x bin/parcer; then
    echo "[FATAL] Failed to compile parcer.bas"
    exit 1
fi

# ----------------------------------------------------------------------------
# Tier 0: Raw 1964 GE-225 Dartmouth BASIC
# ----------------------------------------------------------------------------
cat << 'EOF' > tests/01_dartmouth_1964.bas
10 READ A1, A2, A3, A4
15 LET D = A1 * A4 - A3 * A2
20 IF D = 0 THEN 65
30 READ B1, B2
37 LET X1 = (B1 * A4 - B2 * A2) / D
42 LET X2 = (A1 * B2 - A3 * B1) / D
55 PRINT X1, X2
60 GO TO 30
65 PRINT "NO UNIQUE SOLUTION"
70 DATA 1, 2, 4
80 DATA 2, -7, 5
85 DATA 1, 3, 4, -7
90 END
EOF

# ----------------------------------------------------------------------------
# Tier 1: ANSI X3.60 Minimal BASIC (NBS Conformance)
# ----------------------------------------------------------------------------
cat << 'EOF' > tests/02_nbs_minimal.bas
10 OPTION BASE 1
20 DIM M(2, 2)
30 DEF FNA(X, Y) = X ^ 2 + Y ^ 2
40 PASS = 0
50 FAIL = 0
100 REM --- TEST 1: ZERO-TRIP FOR LOOP ---
110 Z = 0
120 FOR I = 5 TO 1
130 Z = Z + 1
140 NEXT I
150 IF Z = 0 THEN 180
160 PRINT "FAIL T1: ZERO-TRIP FOR"
170 FAIL = FAIL + 1
175 GOTO 200
180 PRINT "PASS T1: ZERO-TRIP FOR"
190 PASS = PASS + 1
200 REM --- TEST 2: NEGATIVE STEP FOR LOOP ---
210 S = 0
220 FOR I = 10 TO 2 STEP -2
230 S = S + I
240 NEXT I
250 IF S = 30 THEN 280
260 PRINT "FAIL T2: NEG STEP ="; S
270 FAIL = FAIL + 1
275 GOTO 300
280 PRINT "PASS T2: NEG STEP"
290 PASS = PASS + 1
300 REM --- TEST 3: UNARY MINUS VS EXPONENT (-X^2 = -9) ---
310 X = 3
320 Y = -X ^ 2
330 IF Y = -9 THEN 360
340 PRINT "FAIL T3: -X^2 ="; Y
350 FAIL = FAIL + 1
355 GOTO 400
360 PRINT "PASS T3: -X^2 = -9"
370 PASS = PASS + 1
400 REM --- TEST 4: RESTORE <LINE> ---
410 READ A, B
420 RESTORE 910
430 READ C
440 IF C = 300 THEN 470
450 PRINT "FAIL T4: RESTORE 910 ="; C
460 FAIL = FAIL + 1
465 GOTO 500
470 PRINT "PASS T4: RESTORE 910"
480 PASS = PASS + 1
500 REM --- TEST 5: ON..GOSUB & DEF FN ---
510 K = 2
520 ON K GOSUB 810, 820
530 R = FNA(3, 4)
540 IF M(2, 2) = 99 AND R = 25 THEN 570
550 PRINT "FAIL T5: GOSUB/DEF FN"
560 FAIL = FAIL + 1
565 GOTO 600
570 PRINT "PASS T5: GOSUB/DEF FN"
580 PASS = PASS + 1
600 PRINT "SUMMARY PASS:"; PASS; "FAIL:"; FAIL
610 END
810 M(1, 1) = 11
815 RETURN
820 M(2, 2) = 99
825 RETURN
900 DATA 100, 200
910 DATA 300, 400
EOF

# ----------------------------------------------------------------------------
# Tier 2: TI-99/4A Extended BASIC Conformance
# ----------------------------------------------------------------------------
cat << 'EOF' > tests/03_ti_xb.bas
10 OPTION BASE 1
20 PASS = 0
30 FAIL = 0
100 REM --- T1: TI STRING INTRINSICS & '&' CONCATENATION ---
110 A$ = "HELLO" & " " & "TI99"
120 B$ = SEG$(A$, 7, 4)
130 C$ = RPT$("*", 3)
140 IF B$ = "TI99" AND C$ = "***" AND LEN(A$) = 10 THEN 170
150 PRINT "FAIL T1: STRINGS -> "; B$; " "; C$
160 FAIL = FAIL + 1 :: GOTO 200
170 PRINT "PASS T1: SEG$/RPT$/&"
180 PASS = PASS + 1
200 REM --- T2: MULTI-STATEMENT '::' & IF-THEN-ELSE ---
210 K = 0 :: FOR I = 1 TO 4 :: K = K + I :: NEXT I
220 IF K = 10 THEN R$ = "OK" ELSE R$ = "BAD"
230 IF R$ = "OK" THEN 260
240 PRINT "FAIL T2: :: / IF-ELSE ->"; K
250 FAIL = FAIL + 1 :: GOTO 300
260 PRINT "PASS T2: :: & IF-ELSE"
270 PASS = PASS + 1
300 REM --- T3: MULTI-ASSIGN & RESERVED IDENTIFIERS ---
310 AX, BX, LEFT, ST = 7
320 Z = AX + BX + LEFT + ST
330 IF Z = 28 THEN 360
340 PRINT "FAIL T3: MULTI/RESERVED ->"; Z
350 FAIL = FAIL + 1 :: GOTO 400
360 PRINT "PASS T3: MULTI-ASSIGN & RESERVED"
370 PASS = PASS + 1
400 REM --- T4: USER SUB WITH BYREF ARGS ---
410 V = 10 :: W$ = "ABASIC"
420 CALL BOOST(V, W$)
430 IF V = 25 AND W$ = "ABASIC64" THEN 460
440 PRINT "FAIL T4: USER SUB ->"; V; W$
450 FAIL = FAIL + 1 :: GOTO 500
460 PRINT "PASS T4: USER SUB BYREF"
470 PASS = PASS + 1
500 REM --- T5: VDP GCHAR & SPRITE COINC ---
510 CALL HCHAR(5, 10, 65, 3)
520 CALL GCHAR(5, 11, CH)
530 CALL SPRITE(#1, 65, 2, 50, 50, #2, 65, 7, 52, 52)
540 CALL COINC(#1, #2, 4, HIT)
550 CALL DELSPRITE(ALL)
560 IF CH = 65 AND HIT = -1 THEN 590
570 PRINT "FAIL T5: VDP/SPRITE ->"; CH; HIT
580 FAIL = FAIL + 1 :: GOTO 600
590 PRINT "PASS T5: VDP GCHAR & COINC"
600 PASS = PASS + 1
605 REM --- T6: FILE I/O ROUNDTRIP ---
610 OPEN #1:"/opt/tmp/xb_conf_io.txt",OUTPUT
620 PRINT #1:"GENEVE9640"
630 CLOSE #1
640 OPEN #1:"/opt/tmp/xb_conf_io.txt",INPUT
650 LINPUT #1:F$
660 CLOSE #1
670 DELETE "/opt/tmp/xb_conf_io.txt"
680 IF F$ = "GENEVE9640" THEN 710
690 PRINT "FAIL T6: FILE I/O -> "; F$
700 FAIL = FAIL + 1 :: GOTO 750
710 PRINT "PASS T6: FILE I/O ROUNDTRIP"
720 PASS = PASS + 1
750 PRINT "SUMMARY PASS:"; PASS; "FAIL:"; FAIL
760 END
800 SUB BOOST(N, T$)
810 N = N + 15
820 T$ = T$ & "64"
830 SUBEND
EOF

# ----------------------------------------------------------------------------
# Tier 3: Myarc Geneve 9640 ABASIC Conformance
# ----------------------------------------------------------------------------
cat << 'EOF' > tests/04_geneve_abasic.bas
10 OPTION BASE 1
20 PASS = 0
30 FAIL = 0
100 REM --- T1: GENEVE V9938 GRAPHICS & POINT ---
110 CALL GRAPHICS(4)
120 CALL DCOLOR(4, 2)
130 CALL BOX(20, 20, 60, 60, 4, 1)
140 CALL CIRCLE(1, 100, 100, 20, 7)
150 CALL POINT(40, 40, PX)
160 CALL GRAPHICS(0)
170 CALL SCREEN(8)
180 IF PX > 0 THEN 210
190 PRINT "FAIL T1: V9938 POINT ->"; PX
200 FAIL = FAIL + 1 :: GOTO 230
210 PRINT "PASS T1: GENEVE V9938 GFX"
220 PASS = PASS + 1
230 REM --- T2: 2-ARG CALL SCREEN & PALETTE ---
240 CALL PALETTE(8, 2, 7, 7)
250 CALL SCREEN(2, 8)
260 PRINT "PASS T2: CALL PALETTE/SCREEN"
270 PASS = PASS + 1
300 REM --- T3: SUBEXIT EARLY RETURN ---
310 R = 0
320 CALL CHECKEXIT(5, R)
330 IF R = 50 THEN 360
340 PRINT "FAIL T3: SUBEXIT ->"; R
350 FAIL = FAIL + 1 :: GOTO 400
360 PRINT "PASS T3: SUBEXIT EARLY RETURN"
370 PASS = PASS + 1
400 REM --- T4: GENEVE MDOS HDS1. PATH ---
410 OPEN #1:"HDS1.opt.tmp.GENEVE_P3",OUTPUT
420 PRINT #1:"MDOS9640"
430 CLOSE #1
440 OPEN #1:"HDS1.opt.tmp.GENEVE_P3",INPUT
450 LINPUT #1:P$
460 CLOSE #1
470 DELETE "HDS1.opt.tmp.GENEVE_P3"
480 IF P$ = "MDOS9640" THEN 510
490 PRINT "FAIL T4: HDS1 PATH -> "; P$
500 FAIL = FAIL + 1 :: GOTO 550
510 PRINT "PASS T4: GENEVE HDS1 PATH"
520 PASS = PASS + 1
550 PRINT "SUMMARY PASS:"; PASS; "FAIL:"; FAIL
560 END
800 SUB CHECKEXIT(X, OUTVAL)
810 OUTVAL = X * 10
820 IF X = 5 THEN SUBEXIT
830 OUTVAL = 999
840 SUBEND
EOF

# ----------------------------------------------------------------------------
# Tier 4: ABASIC PLUS 64-Bit Linux Extensions
# ----------------------------------------------------------------------------
cat << 'EOF' > tests/05_abasic_plus.bas
10 OPTION BASE 1
20 PASS = 0
30 FAIL = 0
100 REM --- T1: 24-BIT RGB WIDESCREEN MODE 11 ---
110 CALL GRAPHICS(11)
120 CALL BOX(10, 10, 80, 80, RGB(0, 220, 120), 1)
130 CALL POINT(40, 40, RGBPX)
140 CALL GRAPHICS(0)
150 CALL SCREEN(8)
160 IF RGBPX <> 0 THEN 190
170 PRINT "FAIL T1: 24-BIT RGB ->"; RGBPX
180 FAIL = FAIL + 1 :: GOTO 220
190 PRINT "PASS T1: 24-BIT RGB MODE 11"
200 PASS = PASS + 1
220 REM --- T2: INTEGER '%' SUFFIX VARIABLES ---
230 A% = 15 :: B% = 27
240 C% = A% + B%
250 IF C% = 42 THEN 280
260 PRINT "FAIL T2: INT % VARS ->"; C%
270 FAIL = FAIL + 1 :: GOTO 320
280 PRINT "PASS T2: INTEGER % VARIABLES"
290 PASS = PASS + 1
320 REM --- T3: POSIX TCP LOOPBACK SOCKET ---
330 OPEN #10:"SKT.LISTEN:19640"
340 OPEN #11:"SKT.127.0.0.1:19640"
350 CALL ACCEPT(10, 12)
360 PRINT #11:"PING_64BIT"
370 LINPUT #12:MSG$
380 IF MSG$ = "PING_64BIT" THEN 410
390 PRINT "FAIL T3: TCP SOCKET -> "; MSG$
400 FAIL = FAIL + 1 :: GOTO 440
410 PRINT "PASS T3: POSIX TCP LOOPBACK"
420 PASS = PASS + 1
440 REM --- T4: NON-BLOCKING CALL KEY(#12, B%, BS%) ---
450 PRINT #11:"Z";
460 CALL KEY(#12, B%, BS%)
470 CLOSE #12 :: CLOSE #11 :: CLOSE #10
480 IF BS% = 1 AND B% = 90 THEN 510
490 PRINT "FAIL T4: CALL KEY(#12) ->"; B%; BS%
500 FAIL = FAIL + 1 :: GOTO 550
510 PRINT "PASS T4: NON-BLOCKING SKT KEY"
520 PASS = PASS + 1
550 PRINT "SUMMARY PASS:"; PASS; "FAIL:"; FAIL
560 END
EOF

# ----------------------------------------------------------------------------
# Execute All 5 Suites with Provenance Metadata (Author, Dialect, Year)
# ----------------------------------------------------------------------------
TOTAL_SUITES=0
PASSED_SUITES=0
FAILED_SUITES=0
SUMMARY_LINES=""

for SRC in tests/*.bas; do
    NAME=$(basename "$SRC" .bas)
    BIN="tests/${NAME}.bin"
    TOTAL_SUITES=$((TOTAL_SUITES + 1))

    case "$NAME" in
        01_dartmouth_1964)
            AUTHOR="John G. Kemeny & Thomas E. Kurtz (Dartmouth College / GE-225)"
            DIALECT="Original Dartmouth BASIC (1st Edition)"
            YEAR="1964"
            ;;
        02_nbs_minimal)
            AUTHOR="U.S. National Bureau of Standards (NBS / ANSI X3.60)"
            DIALECT="ANSI Minimal BASIC Conformance Suite"
            YEAR="1978"
            ;;
        03_ti_xb)
            AUTHOR="Texas Instruments (TI-99/4A Home Computer)"
            DIALECT="TI Extended BASIC"
            YEAR="1981"
            ;;
        04_geneve_abasic)
            AUTHOR="Myarc Inc. (Geneve 9640 / v9938 MDOS)"
            DIALECT="Myarc Advanced BASIC (ABASIC)"
            YEAR="1987"
            ;;
        05_abasic_plus)
            AUTHOR="ABASIC PLUS Project / Linux x86_64"
            DIALECT="ABASIC PLUS - 64 BIT Extensions"
            YEAR="2026"
            ;;
        *)
            AUTHOR="Unknown"
            DIALECT="Custom BASIC Suite"
            YEAR="N/A"
            ;;
    esac

    echo
    echo "========================================================================"
    echo "Suite   : $NAME"
    echo "Dialect : $DIALECT ($YEAR)"
    echo "Origin  : $AUTHOR"
    echo "========================================================================"

    if ! ./bin/xbc "$SRC" "$BIN"; then
        echo "[FAIL] $NAME ($DIALECT, $YEAR) failed compilation"
        FAILED_SUITES=$((FAILED_SUITES + 1))
        SUMMARY_LINES="${SUMMARY_LINES}\n  [FAIL] $YEAR | $DIALECT ($AUTHOR)"
        continue
    fi

    OUTPUT=$("$BIN" --headless --silent-exit 2>&1)
    EXIT_CODE=$?
    echo "$OUTPUT"

    if [ $EXIT_CODE -ne 0 ]; then
        echo "[FAIL] $NAME ($DIALECT, $YEAR) crashed or exited with code $EXIT_CODE"
        FAILED_SUITES=$((FAILED_SUITES + 1))
        SUMMARY_LINES="${SUMMARY_LINES}\n  [FAIL] $YEAR | $DIALECT ($AUTHOR)"
    elif echo "$OUTPUT" | grep -q "FAIL T"; then
        echo "[FAIL] $NAME ($DIALECT, $YEAR) reported test assertion failures"
        FAILED_SUITES=$((FAILED_SUITES + 1))
        SUMMARY_LINES="${SUMMARY_LINES}\n  [FAIL] $YEAR | $DIALECT ($AUTHOR)"
    elif [ "$NAME" = "01_dartmouth_1964" ] && ! echo "$OUTPUT" | grep -q "\* DATA ERROR IN 30"; then
        echo "[FAIL] $NAME ($DIALECT, $YEAR) did not trap * DATA ERROR IN 30"
        FAILED_SUITES=$((FAILED_SUITES + 1))
        SUMMARY_LINES="${SUMMARY_LINES}\n  [FAIL] $YEAR | $DIALECT ($AUTHOR)"
    else
        echo "[PASS] $NAME — $DIALECT ($YEAR)"
        PASSED_SUITES=$((PASSED_SUITES + 1))
        SUMMARY_LINES="${SUMMARY_LINES}\n  [PASS] $YEAR | $DIALECT ($AUTHOR)"
    fi
done

echo
echo "========================================================================"
echo "HISTORICAL LINEAGE CONFORMANCE SUMMARY ($PASSED_SUITES / $TOTAL_SUITES PASSED)"
echo "========================================================================"
printf "%b\n" "$SUMMARY_LINES"
echo "========================================================================"
[ $FAILED_SUITES -eq 0 ]
