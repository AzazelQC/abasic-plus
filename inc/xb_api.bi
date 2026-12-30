' ABASIC PLUS 64-Bit Transcompiler & Runtime
' Copyright (C) 2026 azazelqc (ABASIC PLUS Project)
'
' This program is free software: you can redistribute it and/or modify
' it under the terms of the GNU General Public License as published by
' the Free Software Foundation, either version 3 of the License, or
' (at your option) any later version.
'
' This program is distributed in the hope that it will be useful,
' but WITHOUT ANY WARRANTY; without even the implied warranty of
' MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
' GNU General Public License for more details.
'
' You should have received a copy of the GNU General Public License
' along with this program.  If not, see <https://gnu.org>.

#pragma once
#include once "crt.bi"
#include once "speech.bi"
#include once "sound.bi"
#inclib "espeak-ng"
#include once "crt/unistd.bi"

#Ifndef MSG_DONTWAIT
  #Define MSG_DONTWAIT &h40
#EndIf

#Ifndef EWOULDBLOCK
  #Define EWOULDBLOCK EAGAIN
#EndIf

Dim Shared As UByte hiResFg = 4 ' Light Green
Dim Shared As UByte hiResBg = 2 ' Black
Dim Shared As Long _mi, _mj
DIM SHARED AS INTEGER xb_forecolor = 16
DIM SHARED AS INTEGER xb_backcolor = 1

Private Sub VDP_DrawHiResCharLocked(ByVal row As Integer, ByVal col As Integer, ByVal ch As UByte)
    Dim As Integer charH = IIf(HW.gfxMode >= 4 AndAlso HW.gfxMode <= 7, 8, 16)
    Dim As Integer x0 = (col - 1) * 8
    Dim As Integer y0 = (row - 1) * charH
    Dim As UInteger bgCol = VDP_ResolveDrawColor(0)
    Dim As UInteger fgCol = VDP_ResolveDrawColor(1)

    If HW.bgColor80 > 1 Then
        Line vdpHiResBuffer, (x0, y0)-(x0 + 7, y0 + charH - 1), bgCol, BF
    End If
    If ch = 127 Then
        Line vdpHiResBuffer, (x0 + 1, y0 + 1)-(x0 + 6, y0 + charH - 2), fgCol, BF
    ElseIf charH = 8 Then
        ' Modes 4..7: Draw custom 8x8 patternTable glyph (supports CALL CHAR tiles!)
        For py As Integer = 0 To 7
            Dim As UByte bits = HW.patternTable(ch, py)
            For px As Integer = 0 To 7
                If (bits And (1 Shl (7 - px))) <> 0 AndAlso HW.fgColor80 > 1 Then
                    PSet vdpHiResBuffer, (x0 + px, y0 + py), fgCol
                End If
            Next px
        Next py
    ElseIf ch > 32 AndAlso HW.fgColor80 > 1 Then
        Draw String vdpHiResBuffer, (x0, y0), Chr(ch), fgCol
    End If
End Sub

Private Sub VDP_ScrollHiResLocked()
    Dim As Integer charH = IIf(HW.gfxMode >= 4 AndAlso HW.gfxMode <= 7, 8, 16)
    Dim As Integer w = vdpHiResBuffer->width
    Dim As Integer h = vdpHiResBuffer->height
    Dim As UInteger bgCol = VDP_ResolveDrawColor(0)
    Dim As FB.Image Ptr tmp = ImageCreate(w, h - charH, bgCol)
    Get vdpHiResBuffer, (0, charH)-(w - 1, h - 1), tmp
    Put vdpHiResBuffer, (0, 0), tmp, PSet
    Line vdpHiResBuffer, (0, h - charH)-(w - 1, h - 1), bgCol, BF
    ImageDestroy(tmp)
End Sub

' Internal scroll helper (assumes HW.mutex is already locked)
Private Sub VDP_ScrollUpLocked()
    memmove(@HW.screenTable(0), @HW.screenTable(32), 736) ' Rows 2..24 -> 1..23
    memset(@HW.screenTable(736), 32, 32)                  ' Clear row 24 with spaces
    HW.bgDirty = True
End Sub

Sub XB_InitText()
    Static As String * 16 upperHex(32 To 95) = { _
        "0000000000000000", "1010101010001000", "2828280000000000", "28287C287C282800", _ ' 32-35:   ! " #
        "3854503814543800", "60640810204C0C00", "2050502054483400", "0808100000000000", _ ' 36-39: $ % & '
        "0810202020100800", "2010080808102000", "0028107C10280000", "0010107C10100000", _ ' 40-43: ( ) * +
        "0000000000181830", "0000007C00000000", "0000000000181800", "0004081020400000", _ ' 44-47: , - . /
        "38444C5464443800", "1030101010103800", "3844040810207C00", "3844041804443800", _ ' 48-51: 0 1 2 3
        "081828487C080800", "7C40780404443800", "1820407844443800", "7C04081020202000", _ ' 52-55: 4 5 6 7
        "3844443844443800", "3844443C04083000", "0018180018180000", "0018180018183000", _ ' 56-59: 8 9 : ;
        "0810204020100800", "00007C007C000000", "2010080408102000", "3844040810001000", _ ' 60-63: < = > ?
        "38445C545C403800", "3844447C44444400", "7844447844447800", "3844404040443800", _ ' 64-67: @ A B C
        "7844444444447800", "7C40407840407C00", "7C40407840404000", "3844405C44443800", _ ' 68-71: D E F G
        "4444447C44444400", "3810101010103800", "0404040444443800", "4448506050484400", _ ' 72-75: H I J K
        "4040404040407C00", "446C545444444400", "4464544C44444400", "3844444444443800", _ ' 76-79: L M N O
        "7844447840404000", "3844444454483400", "7844447850484400", "3844403804443800", _ ' 80-83: P Q R S
        "7C10101010101000", "4444444444443800", "4444444444281000", "44444454546C4400", _ ' 84-87: T U V W
        "4444281028444400", "4444281010101000", "7C04081020407C00", "3820202020203800", _ ' 88-91: X Y Z [
        "0040201008040000", "3808080808083800", "1028440000000000", "0000000000007C00"  _ ' 92-95: \ ] ^ _
    }

    Static As String * 16 lowerHex(96 To 127) = { _
        "0010080000000000", "000038447C444400", "0000784478447800", "0000384040403800", _ ' 96-99:   ` a b c
        "0000784444447800", "00007C4078407C00", "00007C4078404000", "000038405C443800", _ ' 100-103: d e f g
        "000044447C444400", "0000381010103800", "0000080808483000", "0000444870484400", _ ' 104-107: h i j k
        "0000404040407C00", "0000446C54444400", "000064544C444400", "0000384444443800", _ ' 108-111: l m n o
        "0000784478404000", "0000384444543804", "0000784478484400", "0000384038047800", _ ' 112-115: p q r s
        "00007C1010101000", "0000444444443800", "0000444444281000", "0000444454542800", _ ' 116-119: t u v w
        "0000442810284400", "0000444428101000", "00007C0810207C00", "1820204020201800", _ ' 120-123: x y z {
        "1010100010101000", "3008080408083000", "0000205408000000", "7C7C7C7C7C7C7C00"  _ ' 124-127: | } ~ CURSOR
    }

    MutexLock(HW.mutex)
    For ch As Integer = 32 To 95
        For r As Integer = 0 To 7
            HW.patternTable(ch, r) = Val("&H" & Mid(upperHex(ch), r * 2 + 1, 2))
        Next r
    Next ch

    For ch As Integer = 96 To 127
        For r As Integer = 0 To 7
            HW.patternTable(ch, r) = Val("&H" & Mid(lowerHex(ch), r * 2 + 1, 2))
        Next r
    Next ch

    ' Default TI-99/4A boot color: Sets 1-16 (indices 4..19) = Black (2) FG on Transparent (1) BG
    For s As Integer = 4 To 19
        HW.colorTable(s) = ((2 - 1) Shl 4) Or ((1 - 1) And &H0F)
    Next s

    memset(@HW.screenTable(0), 32, 768)
    xbCursorRow = 24
    xbCursorCol = 3
    HW.gfxMode  = 0
    HW.bgDirty  = True
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallClear()
    MutexLock(HW.mutex)
	
    If HW.gfxMode > 0 Then
        Dim As UInteger bgCol = VDP_ResolveDrawColor(0)
        Line vdpHiResBuffer, (0, 0)-(vdpHiResBuffer->width - 1, vdpHiResBuffer->height - 1), bgCol, BF
		memset(@HW.screenTable(0), 32, 768)
        xbCursorRow = 1
        xbCursorCol = 1
    Else
        memset(@HW.screenTable(0), 32, 768)
        xbCursorRow = 24
        xbCursorCol = 3
        HW.bgDirty = True
    End If
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallScreen Overload (ByVal colorVal As UInteger)
    MutexLock(HW.mutex)
    If HW.gfxMode = 0 Then
        HW.backdrop = CByte(colorVal And &HFF)
        HW.bgDirty = True
    Else
        HW.bgColor80 = colorVal
        If HW.gfxMode <= 6 AndAlso colorVal >= 1 AndAlso colorVal <= 16 Then
            hiResBg = CByte(colorVal)
        End If
        Dim As UInteger bgCol = VDP_ResolveDrawColor(0)
        Line vdpHiResBuffer, (0, 0)-(vdpHiResBuffer->width - 1, vdpHiResBuffer->height - 1), bgCol, BF
    End If
    MutexUnlock(HW.mutex)
End Sub

' Geneve 9640 ABASIC 2-argument CALL SCREEN(fg, bg)
Sub XB_CallScreen Overload (ByVal fgVal As UInteger, ByVal bgVal As UInteger)
    MutexLock(HW.mutex)
    If HW.gfxMode = 0 Then
        HW.backdrop = CByte(bgVal And &HFF)
        For s As Integer = 4 To 19
            HW.colorTable(s) = (((fgVal - 1) And &H0F) Shl 4) Or ((bgVal - 1) And &H0F)
        Next s
        HW.bgDirty = True
    Else
        HW.fgColor80 = fgVal
        HW.bgColor80 = bgVal
        If HW.gfxMode <= 6 Then
            If fgVal >= 1 AndAlso fgVal <= 16 Then hiResFg = CByte(fgVal)
            If bgVal >= 1 AndAlso bgVal <= 16 Then hiResBg = CByte(bgVal)
        End If
        Dim As UInteger bgCol = VDP_ResolveDrawColor(0)
        Line vdpHiResBuffer, (0, 0)-(vdpHiResBuffer->width - 1, vdpHiResBuffer->height - 1), bgCol, BF
    End If
    MutexUnlock(HW.mutex)
End Sub

' Geneve 9640 ABASIC CALL PALETTE(reg 1..16, r, g, b)
' Accepts v9938 3-bit levels (0..7) or full 8-bit RGB (0..255)
Sub XB_CallPalette(ByVal regNum As Integer, ByVal r As Integer, ByVal g As Integer, ByVal b As Integer)
    If regNum < 1 Or regNum > 16 Then Exit Sub
    Dim As UByte rr = IIf(r <= 7, (r And 7) * 255 \ 7, r And &HFF)
    Dim As UByte gg = IIf(g <= 7, (g And 7) * 255 \ 7, g And &HFF)
    Dim As UByte bb = IIf(b <= 7, (b And 7) * 255 \ 7, b And &HFF)
    MutexLock(HW.mutex)
    TI_Palette(regNum) = RGBA(rr, gg, bb, 255)
    HW.bgDirty = True
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallColor Overload (charSet As Integer, fg As UByte, bg As UByte)
    If charSet < 0 Or charSet > 16 Then Exit Sub
    MutexLock(HW.mutex)
    If HW.gfxMode > 0 Then
        HW.fgColor80 = fg
        hiResFg = fg
        If bg >= 1 AndAlso bg <= 16 Then
            HW.bgColor80 = bg
            hiResBg = bg
        End If
    Else
        HW.colorTable(charSet + 3) = ((fg - 1) Shl 4) Or ((bg - 1) And &H0F)
        HW.bgDirty = True
    End If
    MutexUnlock(HW.mutex)
End Sub

' --- Multi-set & Sprite Overloads for XB_CallColor ---
Sub XB_CallColor Overload (s1 As Integer, fg1 As UByte, bg1 As UByte, _
                           s2 As Integer, fg2 As UByte, bg2 As UByte)
    XB_CallColor(s1, fg1, bg1)
    XB_CallColor(s2, fg2, bg2)
End Sub

Sub XB_CallColor Overload (s1 As Integer, fg1 As UByte, bg1 As UByte, _
                           s2 As Integer, fg2 As UByte, bg2 As UByte, _
                           s3 As Integer, fg3 As UByte, bg3 As UByte, _
                           s4 As Integer, fg4 As UByte, bg4 As UByte)
    XB_CallColor(s1, fg1, bg1) : XB_CallColor(s2, fg2, bg2)
    XB_CallColor(s3, fg3, bg3) : XB_CallColor(s4, fg4, bg4)
End Sub

Sub XB_CallColor Overload (s1 As Integer, fg1 As UByte, bg1 As UByte, _
                           s2 As Integer, fg2 As UByte, bg2 As UByte, _
                           s3 As Integer, fg3 As UByte, bg3 As UByte, _
                           s4 As Integer, fg4 As UByte, bg4 As UByte, _
                           s5 As Integer, fg5 As UByte, bg5 As UByte)
    XB_CallColor(s1, fg1, bg1) : XB_CallColor(s2, fg2, bg2)
    XB_CallColor(s3, fg3, bg3) : XB_CallColor(s4, fg4, bg4)
    XB_CallColor(s5, fg5, bg5)
End Sub

Sub XB_CallColor Overload (s1 As Integer, fg1 As UByte, bg1 As UByte, _
                           s2 As Integer, fg2 As UByte, bg2 As UByte, _
                           s3 As Integer, fg3 As UByte, bg3 As UByte, _
                           s4 As Integer, fg4 As UByte, bg4 As UByte, _
                           s5 As Integer, fg5 As UByte, bg5 As UByte, _
                           s6 As Integer, fg6 As UByte, bg6 As UByte)
    XB_CallColor(s1, fg1, bg1) : XB_CallColor(s2, fg2, bg2)
    XB_CallColor(s3, fg3, bg3) : XB_CallColor(s4, fg4, bg4)
    XB_CallColor(s5, fg5, bg5) : XB_CallColor(s6, fg6, bg6)
End Sub

Sub XB_CallChar Overload (ch As UByte, hexPattern As String)
    MutexLock(HW.mutex)
    For row As Integer = 0 To 7
        Dim As String byteHex = Mid(hexPattern, row * 2 + 1, 2)
        HW.patternTable(ch, row) = IIf(Len(byteHex) = 2, Val("&H" & byteHex), 0)
    Next row
    HW.bgDirty = True
    MutexUnlock(HW.mutex)
End Sub

' --- Multi-char Overloads for XB_CallChar ---
Sub XB_CallChar Overload (ch1 As UByte, pat1 As String, ch2 As UByte, pat2 As String)
    XB_CallChar(ch1, pat1)
    XB_CallChar(ch2, pat2)
End Sub

Sub XB_CallChar Overload (ch1 As UByte, pat1 As String, ch2 As UByte, pat2 As String, _
                          ch3 As UByte, pat3 As String, ch4 As UByte, pat4 As String)
    XB_CallChar(ch1, pat1)
    XB_CallChar(ch2, pat2)
    XB_CallChar(ch3, pat3)
    XB_CallChar(ch4, pat4)
End Sub

' --- CHARSET: Restores default TI-99/4A character patterns (32..127) ---
Sub XB_CallCharset()
    Dim As Integer savedRow = xbCursorRow, savedCol = xbCursorCol
    Dim As Integer savedMode = HW.gfxMode
    XB_InitText()
    MutexLock(HW.mutex)
    xbCursorRow = savedRow
    xbCursorCol = savedCol
    HW.gfxMode  = savedMode
    HW.bgDirty  = True
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallGChar(ByVal row As Integer, ByVal col As Integer, ByRef outChar As Double)
    If row < 1 Or row > 24 Or col < 1 Or col > 32 Then outChar = 32 : Exit Sub
    MutexLock(HW.mutex)
    outChar = HW.screenTable((row - 1) * 32 + (col - 1))
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallHChar(row As Integer, col As Integer, ch As UByte, count As Integer = 1)
    MutexLock(HW.mutex)
    If HW.gfxMode > 0 Then
        Dim As Integer charH   = IIf(HW.gfxMode >= 4 AndAlso HW.gfxMode <= 7, 8, 16)
        Dim As Integer maxRows = vdpHiResBuffer->height \ charH
        Dim As Integer maxCols = vdpHiResBuffer->width \ 8
        Dim As Integer r = row, c = col
        For i As Integer = 0 To count - 1
            If r >= 1 AndAlso r <= maxRows AndAlso c >= 1 AndAlso c <= maxCols Then
                VDP_DrawHiResCharLocked(r, c, ch)
                If r <= 24 AndAlso c <= 32 Then
                    HW.screenTable((r - 1) * 32 + (c - 1)) = ch
                End If
            End If
            c += 1
            If c > maxCols Then c = 1 : r += 1
        Next i
        MutexUnlock(HW.mutex)
        Exit Sub
    End If

    Dim As Integer startIdx = (row - 1) * 32 + (col - 1)
    For i As Integer = 0 To count - 1
        HW.screenTable((startIdx + i) Mod 768) = ch
    Next i
    HW.bgDirty = True
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallVChar(row As Integer, col As Integer, ch As UByte, count As Integer = 1)
    MutexLock(HW.mutex)
    If HW.gfxMode > 0 Then
        Dim As Integer charH   = IIf(HW.gfxMode >= 4 AndAlso HW.gfxMode <= 7, 8, 16)
        Dim As Integer maxRows = vdpHiResBuffer->height \ charH
        Dim As Integer maxCols = vdpHiResBuffer->width \ 8
        Dim As Integer r = row, c = col
        For i As Integer = 0 To count - 1
            If r >= 1 AndAlso r <= maxRows AndAlso c >= 1 AndAlso c <= maxCols Then
                VDP_DrawHiResCharLocked(r, c, ch)
                If r <= 24 AndAlso c <= 32 Then
                    HW.screenTable((r - 1) * 32 + (c - 1)) = ch
                End If
            End If
            r += 1
            If r > maxRows Then
                r = 1
                c += 1
                If c > maxCols Then c = 1
            End If
        Next i
        MutexUnlock(HW.mutex)
        Exit Sub
    End If

    Dim As Integer r = row - 1, c = col - 1
    For i As Integer = 0 To count - 1
        HW.screenTable((r Mod 24) * 32 + (c Mod 32)) = ch
        r += 1
        If r >= 24 Then r = 0 : c += 1
    Next i
    HW.bgDirty = True
    MutexUnlock(HW.mutex)
End Sub


Dim Shared As Integer xbHeadlessCol = 1
Const XB_HEADLESS_MARGIN = 70
Const XB_HEADLESS_ZONE   = 14

Sub XB_HeadlessEmitChar(ByVal ch As UByte)
    If ch = 10 Then
        fprintf(stdout, !"\n")
        xbHeadlessCol = 1
    ElseIf ch >= 32 Then
        If xbHeadlessCol > XB_HEADLESS_MARGIN Then
            fprintf(stdout, !"\n")
            xbHeadlessCol = 1
        End If
        fputc(ch, stdout)
        xbHeadlessCol += 1
    End If
End Sub

Sub XB_Print(ByVal text As String, ByVal newLine As Boolean = True)
    If HW.headless Then
        If Len(text) > 0 AndAlso Len(text) <= XB_HEADLESS_MARGIN Then
            If xbHeadlessCol > 1 AndAlso (xbHeadlessCol + Len(text) - 1 > XB_HEADLESS_MARGIN) Then
                XB_HeadlessEmitChar(10)
            End If
        End If
        For i As Integer = 1 To Len(text)
            XB_HeadlessEmitChar(Asc(Mid(text, i, 1)))
        Next i
        If newLine Then
            XB_HeadlessEmitChar(10)
        End If
        fflush(stdout)
        Exit Sub
    End If

    MutexLock(HW.mutex)
    If HW.gfxMode > 0 Then
        Dim As Integer maxCols = vdpHiResBuffer->width \ 8
        ' Dim As Integer maxRows = vdpHiResBuffer->height \ 16
		Dim As Integer charH = IIf(HW.gfxMode >= 4 AndAlso HW.gfxMode <= 7, 8, 16)
		Dim As Integer maxRows = vdpHiResBuffer->height \ charH


        For i As Integer = 1 To Len(text)
            Dim As UByte ch = Asc(Mid(text, i, 1))
            If ch = 10 Then
                xbCursorCol = 1 : xbCursorRow += 1
            ElseIf ch = 8 Then
                If xbCursorCol > 1 Then xbCursorCol -= 1
                Continue For
            ElseIf ch >= 32 Then
                VDP_DrawHiResCharLocked(xbCursorRow, xbCursorCol, ch)
                xbCursorCol += 1
                If xbCursorCol > maxCols Then xbCursorCol = 1 : xbCursorRow += 1
            End If
            If xbCursorRow > maxRows Then VDP_ScrollHiResLocked() : xbCursorRow = maxRows
        Next i

        If newLine Then
            xbCursorCol = 1 : xbCursorRow += 1
            If xbCursorRow > maxRows Then VDP_ScrollHiResLocked() : xbCursorRow = maxRows
        End If
        MutexUnlock(HW.mutex)
        Exit Sub
    End If

    For i As Integer = 1 To Len(text)
        Dim As UByte ch = Asc(Mid(text, i, 1))
        If ch = 10 Then
            xbCursorCol = 3
            xbCursorRow += 1
        ElseIf ch = 8 Then
            If xbCursorCol > 3 Then xbCursorCol -= 1
            Continue For
        ElseIf ch >= 32 Then
            HW.screenTable((xbCursorRow - 1) * 32 + (xbCursorCol - 1)) = ch
            xbCursorCol += 1
            If xbCursorCol > 30 Then
                xbCursorCol = 3
                xbCursorRow += 1
            End If
        End If
        If xbCursorRow > 24 Then
            VDP_ScrollUpLocked()
            xbCursorRow = 24
        End If
    Next i

    If newLine Then
        xbCursorCol = 3
        xbCursorRow += 1
        If xbCursorRow > 24 Then
            VDP_ScrollUpLocked()
            xbCursorRow = 24
        End If
    End If
    HW.bgDirty = True
    MutexUnlock(HW.mutex)
End Sub

Sub XB_PrintComma()
    If HW.headless Then
        Dim As Integer lastZoneStart = XB_HEADLESS_MARGIN - XB_HEADLESS_ZONE + 1
        If xbHeadlessCol >= lastZoneStart Then
            XB_HeadlessEmitChar(10)
        Else
            Dim As Integer nextZone = ((xbHeadlessCol - 1) \ XB_HEADLESS_ZONE + 1) * XB_HEADLESS_ZONE + 1
            While xbHeadlessCol < nextZone
                XB_HeadlessEmitChar(32)
            Wend
        End If
        fflush(stdout)
        Exit Sub
    End If
    Dim As Integer curCol = IIf(HW.gfxMode = 0, xbCursorCol - 2, xbCursorCol)
    Dim As Integer pad = 14 - ((curCol - 1) Mod 14)
    If pad <= 0 Then pad = 14
    XB_Print(Space(pad), False)
End Sub

Function XB_GetEsc() As Double
    Dim As Boolean v = False
    MutexLock(HW.mutex) : v = HW.escPressed : HW.escPressed = False : MutexUnlock(HW.mutex)
    Return IIf(v, -1, 0)
End Function

Function XB_GetBreak() As Double
    Dim As Boolean v = False
    MutexLock(HW.mutex) : v = HW.breakPressed : HW.breakPressed = False : MutexUnlock(HW.mutex)
    Return IIf(v, -1, 0)
End Function

#IfDef __FB_VERSION__
Function XB_GetKey() As String
    Dim As String k = ""
    MutexLock(HW.mutex)
    If HW.keyLen > 0 Then
        k = Left(HW.keyQueue, 1)
        If HW.keyLen > 1 Then
            Mid(HW.keyQueue, 1, HW.keyLen - 1) = Mid(HW.keyQueue, 2, HW.keyLen - 1)
        End If
        HW.keyLen -= 1
    End If
    MutexUnlock(HW.mutex)
    Return k
End Function
#Else
Function XB_GetKey() As String
    Dim As String k = ""
    MutexLock(HW.mutex)
    If HW.keyLen > 0 Then
        k = Left(HW.keyQueue, 1)
        HW.keyQueue = ""
        HW.keyLen = 0
    End If
    MutexUnlock(HW.mutex)
    Return k
End Function
#EndIf

Dim Shared As Double xbInputNums(64)
Dim Shared As String xbInputStrs(64)

Function XB_IsStrictAnsiNumber(ByVal s As String, ByRef outVal As Double) As Boolean
    Dim As String t = Trim(s)
    Dim As Integer n = Len(t)
    If n = 0 Then Return False

    Dim As Integer i = 1
    Dim As String c = Mid(t, i, 1)
    If c = "+" OrElse c = "-" Then i += 1

    Dim As Integer intDigits = 0
    While i <= n
        c = Mid(t, i, 1)
        If c >= "0" AndAlso c <= "9" Then
            intDigits += 1
            i += 1
        Else
            Exit While
        End If
    Wend

    Dim As Integer fracDigits = 0
    If i <= n AndAlso Mid(t, i, 1) = "." Then
        i += 1
        While i <= n
            c = Mid(t, i, 1)
            If c >= "0" AndAlso c <= "9" Then
                fracDigits += 1
                i += 1
            Else
                Exit While
            End If
        Wend
    End If

    If intDigits + fracDigits = 0 Then Return False

    If i <= n Then
        c = Mid(t, i, 1)
        If c <> "E" AndAlso c <> "e" Then Return False
        i += 1
        If i <= n Then
            c = Mid(t, i, 1)
            If c = "+" OrElse c = "-" Then i += 1
        End If
        Dim As Integer expDigits = 0
        While i <= n
            c = Mid(t, i, 1)
            If c >= "0" AndAlso c <= "9" Then
                expDigits += 1
                i += 1
            Else
                Return False
            End If
        Wend
        If expDigits = 0 Then Return False
    End If

    If i <= n Then Return False

    Dim As String norm = ""
    For k As Integer = 1 To n
        Dim As String ck = Mid(t, k, 1)
        If ck = "E" Then ck = "e"
        norm += ck
    Next k

    Dim As Double v = Val(norm)
    If v <> v OrElse Abs(v) > 1.0e38 Then Return False
    outVal = v
    Return True
End Function

Function XB_ReadRawInputLine(ByVal prompt As String) As String
    If Len(prompt) > 0 Then XB_Print(prompt, False)

    If HW.headless Then
        Dim As ZString * 4096 zbuf
        If fgets(@zbuf, 4096, stdin) = 0 Then
            HW.systemRunning = False
            Return ""
        End If
        Dim As String lineIn = zbuf
        While Len(lineIn) > 0 AndAlso (Right(lineIn, 1) = Chr(10) OrElse Right(lineIn, 1) = Chr(13))
            lineIn = Left(lineIn, Len(lineIn) - 1)
        Wend
        xbHeadlessCol = 1
        Return lineIn
    End If

    Dim As String lineBuf = ""
    Dim As Double blinkTimer = Timer
    Dim As Boolean cursorOn = True

    While HW.systemRunning
        If Timer - blinkTimer >= 0.25 Then
            cursorOn = Not cursorOn
            blinkTimer = Timer
            MutexLock(HW.mutex)
            If HW.gfxMode > 0 Then
                VDP_DrawHiResCharLocked(xbCursorRow, xbCursorCol, IIf(cursorOn, 127, 32))
            Else
                HW.screenTable((xbCursorRow - 1) * 32 + (xbCursorCol - 1)) = IIf(cursorOn, 127, 32)
                HW.bgDirty = True
            End If
            MutexUnlock(HW.mutex)
        End If

        Dim As String k = XB_GetKey()
        If Len(k) > 0 Then
            MutexLock(HW.mutex)
            If HW.gfxMode > 0 Then
                VDP_DrawHiResCharLocked(xbCursorRow, xbCursorCol, 32)
            Else
                HW.screenTable((xbCursorRow - 1) * 32 + (xbCursorCol - 1)) = 32
                HW.bgDirty = True
            End If
            MutexUnlock(HW.mutex)

            Dim As Integer code = Asc(k)
            If code = 13 Then
                XB_Print("", True)
                Return lineBuf
            ElseIf (code = 8 Or code = 127) And Len(lineBuf) > 0 Then
                lineBuf = Left(lineBuf, Len(lineBuf) - 1)
                xbCursorCol -= 1
                Dim As Integer minCol = IIf(HW.gfxMode > 0, 1, 3)
                Dim As Integer maxCol = IIf(HW.gfxMode > 0, vdpHiResBuffer->width \ 8, 30)

                If xbCursorCol < minCol Then
                    xbCursorCol = maxCol
                    If xbCursorRow > 1 Then xbCursorRow -= 1
                End If
                MutexLock(HW.mutex)
                If HW.gfxMode > 0 Then
                    VDP_DrawHiResCharLocked(xbCursorRow, xbCursorCol, 32)
                Else
                    HW.screenTable((xbCursorRow - 1) * 32 + (xbCursorCol - 1)) = 32
                    HW.bgDirty = True
                End If
                MutexUnlock(HW.mutex)
            ElseIf code >= 32 And code <= 126 Then
                lineBuf += k
                XB_Print(k, False)
            End If
        End If
        Sleep 10, 1
    Wend
    Return ""
End Function

'Sub XB_InputAnsi(ByVal prompt As String, ByVal typeMask As String)
'    Dim As Integer expected = Len(typeMask)
'    Dim As String curPrompt = prompt
'
'    While HW.systemRunning
'        Dim As String raw = XB_ReadRawInputLine(curPrompt)
'        If Not HW.systemRunning Then Exit Sub'
'
'       Dim As Integer fieldCount = 0
'        Dim As String rawFields(64)
'        Dim As Boolean ok = True
'        Dim As Boolean inQ = False
'        Dim As String cur = ""
'
'       If Len(Trim(raw)) = 0 Then
'            If HW.ansi_basic Then
'                ok = False
'            Else
'                For k As Integer = 1 To expected
'                    rawFields(k) = IIf(Mid(typeMask, k, 1) = "N", "0", "")
'                Next k
'                fieldCount = expected
'                ok = True
'            End If
'        Else
'        	For idx As Integer = 1 To Len(raw) + 1
'                Dim As String ch = IIf(idx <= Len(raw), Mid(raw, idx, 1), ",")
'                If ch = Chr(34) Then
'                    inQ = Not inQ
'                    cur += ch
'                ElseIf ch = "," AndAlso (Not inQ) Then
'                    fieldCount += 1
'                    If fieldCount > 64 Then ok = False : Exit For
'                    rawFields(fieldCount) = cur
'                    cur = ""
'                Else
'                    cur += ch
'                End If
'            Next idx
'            If inQ Then ok = False
'        End If
'
'        If ok AndAlso fieldCount <> expected Then
'            ok = False
'        End If
'
'        If ok Then
'            For i As Integer = 1 To expected
'                Dim As String fRaw = rawFields(i)
'                Dim As String fTrim = Trim(fRaw)
'                Dim As String vType = Mid(typeMask, i, 1)
'
'                If vType = "N" Then
'                    If InStr(fTrim, Chr(34)) > 0 Then ok = False : Exit For
'                    Dim As Double numVal = 0
'                    If Not XB_IsStrictAnsiNumber(fTrim, numVal) Then
'                        ok = False : Exit For
'                    End If
'                    xbInputNums(i) = numVal
'                Else
'                    If Left(fTrim, 1) = Chr(34) Then
'                        If Len(fTrim) < 2 OrElse Right(fTrim, 1) <> Chr(34) Then
'                            ok = False : Exit For
'                        End If
'                        Dim As String inner = Mid(fTrim, 2, Len(fTrim) - 2)
'                        If InStr(inner, Chr(34)) > 0 Then
'                            ok = False : Exit For
'                        End If
'                        If Len(inner) > 255 Then
'                            ok = False : Exit For
'                        End If
'                        xbInputStrs(i) = inner
'                    Else
'                        If Len(fTrim) = 0 Then ok = False : Exit For
'                        If InStr(fTrim, Chr(34)) > 0 OrElse InStr(fTrim, "?") > 0 OrElse _
'                           InStr(fTrim, ";") > 0 OrElse InStr(fTrim, "*") > 0 Then
'                            ok = False : Exit For
'                        End If
'                        If Len(fTrim) > 255 Then ok = False : Exit For
'                        xbInputStrs(i) = fTrim
'                    End If
'                End If
'            Next i
'        End If
'
'        If ok Then Exit Sub
'		
'        XB_Print("?REDO", True)
'        curPrompt = "? "
'    Wend
'End Sub

Sub XB_InputAnsi(ByVal prompt As String, ByVal typeMask As String)
    Dim As Integer expected = Len(typeMask)
    Dim As String curPrompt = prompt

    While HW.systemRunning
        Dim As String raw = XB_ReadRawInputLine(curPrompt)
        If Not HW.systemRunning Then Exit Sub

        Dim As Integer fieldCount = 0
        Dim As String rawFields(64)
        Dim As Boolean ok = True
        Dim As Boolean inQ = False
        Dim As String cur = ""

        If Len(Trim(raw)) = 0 Then
            If HW.ansi_basic Then
                ok = False
            Else
                For k As Integer = 1 To expected
                    rawFields(k) = IIf(Mid(typeMask, k, 1) = "N", "0", "")
                Next k
                fieldCount = expected
                ok = True
            End If
        Else
            For idx As Integer = 1 To Len(raw) + 1
                Dim As String ch = IIf(idx <= Len(raw), Mid(raw, idx, 1), ",")
                If ch = Chr(34) Then
                    inQ = Not inQ
                    cur += ch
                ElseIf ch = "," AndAlso (Not inQ) Then
                    fieldCount += 1
                    If fieldCount > 64 Then ok = False : Exit For
                    rawFields(fieldCount) = cur
                    cur = ""
                Else
                    cur += ch
                End If
            Next idx
            If inQ Then ok = False
        End If

        If ok AndAlso fieldCount <> expected Then
            ok = False
        End If

        If ok Then
            For i As Integer = 1 To expected
                Dim As String fRaw = rawFields(i)
                Dim As String fTrim = Trim(fRaw)
                Dim As String vType = Mid(typeMask, i, 1)

                If vType = "N" Then
                    If InStr(fTrim, Chr(34)) > 0 Then ok = False : Exit For
                    Dim As Double numVal = 0
                    If Not XB_IsStrictAnsiNumber(fTrim, numVal) Then
                        ok = False : Exit For
                    End If
                    xbInputNums(i) = numVal
                Else
                    If Left(fTrim, 1) = Chr(34) Then
                        If Len(fTrim) < 2 OrElse Right(fTrim, 1) <> Chr(34) Then
                            ok = False : Exit For
                        End If
                        Dim As String inner = Mid(fTrim, 2, Len(fTrim) - 2)
                        If InStr(inner, Chr(34)) > 0 Then
                            ok = False : Exit For
                        End If
                        If Len(inner) > 255 Then
                            ok = False : Exit For
                        End If
                        xbInputStrs(i) = inner
                    Else
                        If Len(fTrim) = 0 Then
                            If HW.ansi_basic Then
                                ok = False : Exit For
                            Else
                                xbInputStrs(i) = ""
                            End If
                        Else
                            If InStr(fTrim, Chr(34)) > 0 OrElse InStr(fTrim, "?") > 0 OrElse _
                               InStr(fTrim, ";") > 0 OrElse InStr(fTrim, "*") > 0 Then
                                ok = False : Exit For
                            End If
                            If Len(fTrim) > 255 Then ok = False : Exit For
                            xbInputStrs(i) = fTrim
                        End If
                    End If
                End If
            Next i
        End If

        If ok Then Exit Sub

        XB_Print("?REDO", True)
        curPrompt = "? "
    Wend
End Sub


Function XB_InputGetNum(ByVal idx As Integer) As Double
    Return xbInputNums(idx)
End Function

Function XB_InputGetStr(ByVal idx As Integer) As String
    Return xbInputStrs(idx)
End Function

Function XB_Input(ByVal prompt As String = "? ") As String
    XB_InputAnsi(prompt, "S")
    Return xbInputStrs(1)
End Function

Sub XB_DisplayAt(ByVal row As Integer, ByVal col As Integer, ByVal text As String, ByVal fieldSize As Integer = 0)
	DIM AS INTEGER fg, bg
    MutexLock(HW.mutex)
  
    If HW.gfxMode > 0 Then
        Dim As Integer charH   = IIf(HW.gfxMode >= 4 AndAlso HW.gfxMode <= 7, 8, 16)
        Dim As Integer maxRows = vdpHiResBuffer->height \ charH
        Dim As Integer maxCols = vdpHiResBuffer->width \ 8

        If row < 1 Or row > maxRows Or col < 1 Or col > maxCols Then MutexUnlock(HW.mutex) : Exit Sub

        Dim As Integer maxLen = IIf(fieldSize > 0, fieldSize, maxCols - col + 1)
        If col + maxLen - 1 > maxCols Then maxLen = maxCols - col + 1

        For i As Integer = 0 To maxLen - 1
            Dim As UByte ch = IIf(i < Len(text), Asc(Mid(text, i + 1, 1)), 32)
            If row <= 24 AndAlso (col + i) <= 32 Then
			    HW.screenTable((row - 1) * 32 + (col + i - 1)) = ch
			End If
            VDP_DrawHiResCharLocked(row, col + i, ch)
        Next i
        MutexUnlock(HW.mutex)
        Exit Sub
    End If

    If row < 1 Or row > 24 Or col < 1 Or col > 28 Then MutexUnlock(HW.mutex) : Exit Sub
    Dim As Integer maxLen = IIf(fieldSize > 0, fieldSize, 29 - col)
    If col + maxLen - 1 > 28 Then maxLen = 29 - col

    Dim As Integer baseIdx = (row - 1) * 32 + (col + 1)
    memset(@HW.screenTable(baseIdx), 32, maxLen)

    Dim As Integer writeLen = IIf(Len(text) < maxLen, Len(text), maxLen)
    For i As Integer = 1 To writeLen
        HW.screenTable(baseIdx + i - 1) = Asc(Mid(text, i, 1))
    Next i
    HW.bgDirty = True
    MutexUnlock(HW.mutex)
End Sub

Sub XB_AcceptAt overload (ByVal row As Integer, ByVal col As Integer, ByRef outVal As String, ByVal validSet As String = "", ByVal fieldSize As Integer = 0)
	DIM AS INTEGER fg, bg
   	Dim As Integer charH = IIf(HW.gfxMode >= 4 AndAlso HW.gfxMode <= 7, 8, 16)
	Dim As Integer maxRows = IIf(HW.gfxMode > 0, vdpHiResBuffer->height \ charH, 24)

   'Dim As Integer maxRows = IIf(HW.gfxMode > 0, vdpHiResBuffer->height \ 16, 24)
    Dim As Integer maxCols = IIf(HW.gfxMode > 0, vdpHiResBuffer->width \ 8, 28)
    If row < 1 Or row > maxRows Or col < 1 Or col > maxCols Then Exit Sub

    Dim As Integer maxLen = IIf(fieldSize <> 0, Abs(fieldSize), maxCols - col + 1)
    If col + maxLen - 1 > maxCols Then maxLen = maxCols - col + 1

    Dim As String buf = ""
    Dim As Integer baseIdx = (row - 1) * 32 + (col + 1)
    Dim As Double blinkTimer = Timer
    Dim As Boolean cursorOn = True

    While HW.systemRunning
        If Timer - blinkTimer >= 0.25 Then
            cursorOn = Not cursorOn
            blinkTimer = Timer
            Dim As Integer curPos = IIf(Len(buf) < maxLen, Len(buf), maxLen - 1)
            MutexLock(HW.mutex)
            If HW.gfxMode > 0 Then
                VDP_DrawHiResCharLocked(row, col + curPos, IIf(cursorOn, 127, 32))
            Else
                HW.screenTable(baseIdx + curPos) = IIf(cursorOn, 127, 32)
                HW.bgDirty = True
            End If
            MutexUnlock(HW.mutex)
        End If

        Dim As String k = XB_GetKey()
        If Len(k) > 0 Then
            Dim As Integer code = Asc(k)
            If code >= 97 And code <= 122 Then k = UCase(k) : code = Asc(k)

            If code = 13 Then
                MutexLock(HW.mutex)
                If HW.gfxMode > 0 Then
                    For i As Integer = 0 To maxLen - 1
                        VDP_DrawHiResCharLocked(row, col + i, IIf(i < Len(buf), Asc(Mid(buf, i + 1, 1)), 32))
                    Next i
                Else
                    For i As Integer = 0 To maxLen - 1
                        HW.screenTable(baseIdx + i) = IIf(i < Len(buf), Asc(Mid(buf, i + 1, 1)), 32)
                    Next i
                    HW.bgDirty = True
                End If
                MutexUnlock(HW.mutex)
                outVal = buf
                Exit Sub
            ElseIf (code = 8 Or code = 127) And Len(buf) > 0 Then
                buf = Left(buf, Len(buf) - 1)
                MutexLock(HW.mutex)
                If HW.gfxMode > 0 Then
                    For i As Integer = 0 To maxLen - 1
                        VDP_DrawHiResCharLocked(row, col + i, IIf(i < Len(buf), Asc(Mid(buf, i + 1, 1)), 32))
                    Next i
                Else
                    For i As Integer = 0 To maxLen - 1
                        HW.screenTable(baseIdx + i) = IIf(i < Len(buf), Asc(Mid(buf, i + 1, 1)), 32)
                    Next i
                    HW.bgDirty = True
                End If
                MutexUnlock(HW.mutex)
            ElseIf ((code >= 32 And code <= 126) Or (code >= 1 And code <= 15 And code <> 8 And code <> 13)) And Len(buf) < maxLen Then
                Dim As Boolean ok = True
                If Len(validSet) > 0 Then
                    ok = (InStr(validSet, k) > 0)
                    If (Not ok) AndAlso CBool((InStr(validSet, "UALPHA") > 0) Or (InStr(validSet, "NUMERIC") > 0) Or (code < 32)) Then ok = True
                End If
                If ok Then
                    buf += k
                    MutexLock(HW.mutex)
                    Dim As Integer dispCode = code
                    If code = 11 Then dispCode = Asc("^")
                    If code = 10 Then dispCode = Asc("v")
                    If code = 8  Then dispCode = Asc("<")
                    If code = 9  Then dispCode = Asc(">")
                    If HW.gfxMode > 0 Then
                        VDP_DrawHiResCharLocked(row, col + Len(buf) - 1, dispCode)
                    Else
                        HW.screenTable(baseIdx + Len(buf) - 1) = dispCode
                        HW.bgDirty = True
                    End If
                    MutexUnlock(HW.mutex)
                End If
            End If
        End If
        Sleep 10, 1
    Wend
    outVal = buf
End Sub

Sub XB_AcceptAt Overload (ByVal row As Integer, ByVal col As Integer, ByRef outNum As Double, ByVal validSet As String = "", ByVal fieldSize As Integer = 0)
    Dim As String tmpStr = ""
    XB_AcceptAt(row, col, tmpStr, validSet, fieldSize)
    outNum = Val(tmpStr)
End Sub

' ============================================================================
' Additional TI-99/4A Extended BASIC CALL Wrappers & Multi-Arg Overloads
' ============================================================================

Sub XB_CallSpriteColor Overload (ByVal spNum As Integer, ByVal fg As UByte)
    If spNum < 1 Or spNum > 32 Then Exit Sub
    MutexLock(HW.mutex)
    HW.sprites(spNum).colorIdx = fg
    For r As Integer = 0 To 15
        HW.sprites(spNum).lineColor(r) = fg
        HW.sprites(spNum).ccFlag(r)    = False
    Next r
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallSpriteColor Overload (ByVal spNum As Integer, ByVal row As Integer, ByVal fg As UByte, ByVal cc As Integer = 0)
    If spNum < 1 Or spNum > 32 Or row < 0 Or row > 15 Then Exit Sub
    MutexLock(HW.mutex)
    HW.sprites(spNum).lineColor(row) = fg
    HW.sprites(spNum).ccFlag(row)    = (cc <> 0)
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallSpriteColor Overload (ByVal spNum As Integer, _
    ByVal c0 As UByte,  ByVal c1 As UByte,  ByVal c2 As UByte,  ByVal c3 As UByte, _
    ByVal c4 As UByte,  ByVal c5 As UByte,  ByVal c6 As UByte,  ByVal c7 As UByte, _
    ByVal c8 As UByte,  ByVal c9 As UByte,  ByVal c10 As UByte, ByVal c11 As UByte, _
    ByVal c12 As UByte, ByVal c13 As UByte, ByVal c14 As UByte, ByVal c15 As UByte, _
    ByVal ccMask As Integer = 0)

    If spNum < 1 Or spNum > 32 Then Exit Sub
    Dim As UByte cols(0 To 15) = {c0, c1, c2, c3, c4, c5, c6, c7, c8, c9, c10, c11, c12, c13, c14, c15}

    MutexLock(HW.mutex)
    HW.sprites(spNum).colorIdx = c0
    For r As Integer = 0 To 15
        HW.sprites(spNum).lineColor(r) = cols(r)
        HW.sprites(spNum).ccFlag(r)    = ((ccMask And (1 Shl r)) <> 0)
    Next r
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallSprite Overload (spNum As Integer, ch As UByte, colr As UByte, y As Single, x As Single, vy As Single = 0, vx As Single = 0)
    If spNum < 1 Or spNum > 32 Then Exit Sub
    MutexLock(HW.mutex)
    With HW.sprites(spNum)
        .active = True : .charCode = ch : .colorIdx = colr
        For r As Integer = 0 To 15
            .lineColor(r) = colr
            .ccFlag(r)    = False
        Next r
        .y = y - 1     : .x = x - 1
        .vy = vy       : .vx = vx
    End With
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallMotion Overload (spNum As Integer, vy As Single, vx As Single)
    If spNum < 1 Or spNum > 32 Then Exit Sub
    MutexLock(HW.mutex)
    HW.sprites(spNum).vy = vy
    HW.sprites(spNum).vx = vx
    MutexUnlock(HW.mutex)
End Sub

' --- MAGNIFY: Sets sprite magnification mode (1..4) ---
Sub XB_CallMagnify(mag As Integer)
    MutexLock(HW.mutex)
    HW.magnify = mag
    MutexUnlock(HW.mutex)
End Sub

' --- Multi-sprite Overloads for XB_CallSprite ---
Sub XB_CallSprite Overload (sp1 As Integer, ch1 As UByte, c1 As UByte, y1 As Single, x1 As Single, _
                            sp2 As Integer, ch2 As UByte, c2 As UByte, y2 As Single, x2 As Single)
    XB_CallSprite(sp1, ch1, c1, y1, x1)
    XB_CallSprite(sp2, ch2, c2, y2, x2)
End Sub

Sub XB_CallSprite Overload (sp1 As Integer, ch1 As UByte, c1 As UByte, y1 As Single, x1 As Single, _
                            sp2 As Integer, ch2 As UByte, c2 As UByte, y2 As Single, x2 As Single, _
                            sp3 As Integer, ch3 As UByte, c3 As UByte, y3 As Single, x3 As Single)
    XB_CallSprite(sp1, ch1, c1, y1, x1)
    XB_CallSprite(sp2, ch2, c2, y2, x2)
    XB_CallSprite(sp3, ch3, c3, y3, x3)
End Sub

Sub XB_CallSprite Overload (sp1 As Integer, ch1 As UByte, c1 As UByte, y1 As Single, x1 As Single, vy1 As Single, vx1 As Single, _
                            sp2 As Integer, ch2 As UByte, c2 As UByte, y2 As Single, x2 As Single, vy2 As Single, vx2 As Single)
    XB_CallSprite(sp1, ch1, c1, y1, x1, vy1, vx1)
    XB_CallSprite(sp2, ch2, c2, y2, x2, vy2, vx2)
End Sub

Sub XB_CallSprite Overload (sp1 As Integer, ch1 As UByte, c1 As UByte, y1 As Single, x1 As Single, vy1 As Single, vx1 As Single, _
                            sp2 As Integer, ch2 As UByte, c2 As UByte, y2 As Single, x2 As Single, vy2 As Single, vx2 As Single, _
                            sp3 As Integer, ch3 As UByte, c3 As UByte, y3 As Single, x3 As Single, vy3 As Single, vx3 As Single)
    XB_CallSprite(sp1, ch1, c1, y1, x1, vy1, vx1)
    XB_CallSprite(sp2, ch2, c2, y2, x2, vy2, vx2)
    XB_CallSprite(sp3, ch3, c3, y3, x3, vy3, vx3)
End Sub

Sub XB_CallSprite Overload (sp1 As Integer, ch1 As UByte, c1 As UByte, y1 As Single, x1 As Single, vy1 As Single, vx1 As Single, _
                            sp2 As Integer, ch2 As UByte, c2 As UByte, y2 As Single, x2 As Single, vy2 As Single, vx2 As Single, _
                            sp3 As Integer, ch3 As UByte, c3 As UByte, y3 As Single, x3 As Single, vy3 As Single, vx3 As Single, _
                            sp4 As Integer, ch4 As UByte, c4 As UByte, y4 As Single, x4 As Single, vy4 As Single, vx4 As Single)
    XB_CallSprite(sp1, ch1, c1, y1, x1, vy1, vx1)
    XB_CallSprite(sp2, ch2, c2, y2, x2, vy2, vx2)
    XB_CallSprite(sp3, ch3, c3, y3, x3, vy3, vx3)
    XB_CallSprite(sp4, ch4, c4, y4, x4, vy4, vx4)
End Sub

' --- Multi-sprite Overload for XB_CallMotion ---
Sub XB_CallMotion Overload (sp1 As Integer, vy1 As Single, vx1 As Single, _
                            sp2 As Integer, vy2 As Single, vx2 As Single)
    XB_CallMotion(sp1, vy1, vx1)
    XB_CallMotion(sp2, vy2, vx2)
End Sub

' --- POSITION: Returns 1-based sprite (row/y, col/x) ---
Sub XB_CallPosition(spNum As Integer, ByRef y As Double, ByRef x As Double)
    If spNum < 1 Or spNum > 32 Then Exit Sub
    MutexLock(HW.mutex)
    y = HW.sprites(spNum).y + 1
    x = HW.sprites(spNum).x + 1
    MutexUnlock(HW.mutex)
End Sub

' --- LOCATE: Moves sprite immediately to 1-based (y, x) ---
' --- LOCATE: Moves 1..4 sprites immediately to 1-based (y, x) ---
Sub XB_CallLocate Overload (spNum As Integer, y As Single, x As Single)
    If spNum < 1 Or spNum > 32 Then Exit Sub
    MutexLock(HW.mutex)
    HW.sprites(spNum).y = y - 1
    HW.sprites(spNum).x = x - 1
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallLocate Overload (sp1 As Integer, y1 As Single, x1 As Single, _
                            sp2 As Integer, y2 As Single, x2 As Single)
    XB_CallLocate(sp1, y1, x1)
    XB_CallLocate(sp2, y2, x2)
End Sub

Sub XB_CallLocate Overload (sp1 As Integer, y1 As Single, x1 As Single, _
                            sp2 As Integer, y2 As Single, x2 As Single, _
                            sp3 As Integer, y3 As Single, x3 As Single)
    XB_CallLocate(sp1, y1, x1)
    XB_CallLocate(sp2, y2, x2)
    XB_CallLocate(sp3, y3, x3)
End Sub

Sub XB_CallLocate Overload (sp1 As Integer, y1 As Single, x1 As Single, _
                            sp2 As Integer, y2 As Single, x2 As Single, _
                            sp3 As Integer, y3 As Single, x3 As Single, _
                            sp4 As Integer, y4 As Single, x4 As Single)
    XB_CallLocate(sp1, y1, x1)
    XB_CallLocate(sp2, y2, x2)
    XB_CallLocate(sp3, y3, x3)
    XB_CallLocate(sp4, y4, x4)
End Sub


' --- PATTERN: Changes sprite character pattern ---
'Sub XB_CallPattern(spNum As Integer, ch As UByte)
'    If spNum < 1 Or spNum > 32 Then Exit Sub
'    MutexLock(HW.mutex)
'    HW.sprites(spNum).charCode = ch
'    MutexUnlock(HW.mutex)
'End Sub

Sub XB_CallPattern Overload (spNum As Integer, ch As UByte)
    If spNum < 1 Or spNum > 32 Then Exit Sub
    MutexLock(HW.mutex)
    HW.sprites(spNum).charCode = ch
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallPattern Overload (sp1 As Integer, ch1 As UByte, sp2 As Integer, ch2 As UByte)
    XB_CallPattern(sp1, ch1)
    XB_CallPattern(sp2, ch2)
End Sub

Sub XB_CallPattern Overload (sp1 As Integer, ch1 As UByte, sp2 As Integer, ch2 As UByte, sp3 As Integer, ch3 As UByte)
    XB_CallPattern(sp1, ch1)
    XB_CallPattern(sp2, ch2)
    XB_CallPattern(sp3, ch3)
End Sub

Sub XB_CallPattern Overload (sp1 As Integer, ch1 As UByte, sp2 As Integer, ch2 As UByte, sp3 As Integer, ch3 As UByte, sp4 As Integer, ch4 As UByte)
    XB_CallPattern(sp1, ch1)
    XB_CallPattern(sp2, ch2)
    XB_CallPattern(sp3, ch3)
    XB_CallPattern(sp4, ch4)
End Sub

' --- DELSPRITE: Deactivates 1..N sprites, or all sprites if spNum = -1 (ALL) ---
Sub XB_CallDelsprite Overload (spNum As Integer)
    MutexLock(HW.mutex)
    If spNum = -1 Then
        For i As Integer = 1 To 32
            HW.sprites(i).active = False
        Next i
    ElseIf spNum >= 1 And spNum <= 32 Then
        HW.sprites(spNum).active = False
    End If
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallDelsprite Overload (sp1 As Integer, sp2 As Integer)
    XB_CallDelsprite(sp1)
    XB_CallDelsprite(sp2)
End Sub

Sub XB_CallDelsprite Overload (sp1 As Integer, sp2 As Integer, sp3 As Integer)
    XB_CallDelsprite(sp1)
    XB_CallDelsprite(sp2)
    XB_CallDelsprite(sp3)
End Sub

' --- DISTANCE: Returns squared pixel distance between two sprites (TI XB standard) ---
Sub XB_CallDistance(ByVal sp1 As Integer, ByVal sp2 As Integer, ByRef outDist As Double)
    If sp1 < 1 Or sp1 > 32 Or sp2 < 1 Or sp2 > 32 Then outDist = 32767 : Exit Sub
    MutexLock(HW.mutex)
    If (Not HW.sprites(sp1).active) Or (Not HW.sprites(sp2).active) Then
        outDist = 32767
    Else
        Dim As Double dx = HW.sprites(sp1).x - HW.sprites(sp2).x
        Dim As Double dy = HW.sprites(sp1).y - HW.sprites(sp2).y
        outDist = Int(dx * dx + dy * dy)
    End If
    MutexUnlock(HW.mutex)
End Sub

' --- COINC: Checks distance tolerance between two sprites (-1 if hit, 0 if not) ---
Sub XB_CallCoinc overload (sp1 As Integer, sp2 As Integer, tol As Double, ByRef hit As Double)
    If sp1 < 1 Or sp1 > 32 Or sp2 < 1 Or sp2 > 32 Then hit = 0 : Exit Sub
    MutexLock(HW.mutex)
    If (Not HW.sprites(sp1).active) Or (Not HW.sprites(sp2).active) Then
        hit = 0
    Else
        Dim As Double dy = Abs(HW.sprites(sp1).y - HW.sprites(sp2).y)
        Dim As Double dx = Abs(HW.sprites(sp1).x - HW.sprites(sp2).x)
        hit = IIf(dx <= tol And dy <= tol, -1, 0)
    End If
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallCoinc Overload (spAll As Integer, ByRef hit As Double)
    MutexLock(HW.mutex)
    hit = IIf(HW.coincAllFlag, -1, 0)
    HW.coincAllFlag = False
    MutexUnlock(HW.mutex)
End Sub

' --- KEY: TI-99/4A Accurate Latched + Held Key Scanner ---
' Status: 1 = new keypress, -1 = same key held down, 0 = no key pressed

Declare Function XB_ReadChannelByte(ByVal ch As Integer, ByRef outByte As UByte) As Integer
Declare Function XB_IsChannelOpen(ByVal ch As Integer) As Boolean

' --- KEY: TI-99/4A Latched + Held Key Scanner & Non-Blocking Socket/File Byte Reader ---
' Status: 1 = new keypress/byte, -1 = same key held down OR EOF/disconnect, 0 = none
Sub XB_CallKey Overload (ByVal unit As Double, ByRef keyCode As Double, ByRef status As Double)
    Dim As Integer ch = Int(unit)
    Dim As UByte b = 0

    Static As Integer lastKey(0 To 5)   = {-1, -1, -1, -1, -1, -1}
    Static As Integer unitLatch(0 To 5) = {-1, -1, -1, -1, -1, -1}
    Static As Double  latchExpire       = 0.0

    '    If channel 1..5 is NOT open, fall through cleanly to Joystick (1..2) & Keyboard (3..5) units!
    ' 1. If channel (1..255) is open as a socket or file, read byte or report disconnect (-1)
    
    If cbool(ch >= 1 AndAlso ch <= 255) AndAlso XB_IsChannelOpen(ch) Then
        Dim As Integer rStat = XB_ReadChannelByte(ch, b)
        If rStat = 1 Then
            keyCode = CDbl(b)
            status = 1
        ElseIf rStat = 0 Then
            keyCode = 0
            status = 0
        Else
            keyCode = 0
            status = -1
        End If
        Exit Sub
    End If

    Dim As Integer u = IIf(unit >= 0 And unit <= 5, Int(unit), 0)

    ' 2. Drain any buffered InKey event from HW mailbox and broadcast to all 6 unit slots
    Dim As String k = XB_GetKey()
    Dim As Integer newCode = -1
    If Len(k) = 2 AndAlso Asc(k) = 255 Then
        Dim As Integer sc = Asc(Mid(k, 2, 1))
        Select Case sc
            Case 59 To 68 : newCode = sc + 70
            Case 75       : newCode = 8
            Case 77       : newCode = 9
            Case 80       : newCode = 10
            Case 72       : newCode = 11
            Case 83       : newCode = 3
            Case 82       : newCode = 4
            Case 71       : newCode = 14
            Case 79       : newCode = 7
            Case 73       : newCode = 12
            Case 81       : newCode = 2
            Case Else     : newCode = sc + 128
        End Select
    ElseIf Len(k) >= 1 Then
        newCode = Asc(k)
        If newCode = 127 Then newCode = 8
        If (Not HW.headless) AndAlso CBool(MultiKey(FB.SC_CONTROL)) Then
            If newCode >= 48 AndAlso newCode <= 57 Then newCode += 128
            If newCode = 61 OrElse newCode = 43 Then newCode = 189
        End If
    ElseIf (Not HW.headless) AndAlso CBool(MultiKey(FB.SC_CONTROL)) Then
        If MultiKey(FB.SC_0) Then newCode = 176
        If MultiKey(FB.SC_1) Then newCode = 177
        If MultiKey(FB.SC_2) Then newCode = 178
        If MultiKey(FB.SC_3) Then newCode = 179
        If MultiKey(FB.SC_4) Then newCode = 180
        If MultiKey(FB.SC_5) Then newCode = 181
        If MultiKey(FB.SC_6) Then newCode = 182
        If MultiKey(FB.SC_7) Then newCode = 183
        If MultiKey(FB.SC_8) Then newCode = 184
        If MultiKey(FB.SC_9) Then newCode = 185
        If MultiKey(FB.SC_EQUALS) Then newCode = 189
    End If

    If newCode <> -1 Then
        For idx As Integer = 0 To 5
            unitLatch(idx) = newCode
        Next idx
        #IfDef __FB_VERSION__
        latchExpire = Timer + 0.250
        #Else
        latchExpire = Timer + 0.032
        #EndIf
    ElseIf Timer > latchExpire Then
        For idx As Integer = 0 To 5
            unitLatch(idx) = -1
        Next idx
    End If

    Dim As Integer code = -1

        ' 3. Joystick 1 (Unit 1) & Joystick 2 (Unit 2) read from main-thread HW.joy*
    If u = 1 Or u = 2 Then
        unitLatch(u) = -1
        MutexLock(HW.mutex)
        Dim As Boolean fire = HW.joyFire(u)
        Dim As Integer jx   = HW.joyX(u)
        Dim As Integer jy   = HW.joyY(u)
        MutexUnlock(HW.mutex)

		    If fire Then
		        code = 18
		    ElseIf jx < 0 Then
		        code = 2
		    ElseIf jx > 0 Then
		        code = 3
		    ElseIf jy < 0 Then
		        code = 0          ' TI-99/4A Unit 1/2 Down is 0 (2=Left, 3=Right, 0=Down, 5=Up)
		    ElseIf jy > 0 Then
		        code = 5
		    End If
         Else
        ' 4. Standard Keyboard Scan (Units 0, 3, 4, 5): consume unitLatch(u) once
        If unitLatch(u) <> -1 Then
            code = unitLatch(u)
            unitLatch(u) = -1
        Else
            ' Only read HW.joyX(1)/joyY(1) as arrow keys when Scroll Lock is ON
            MutexLock(HW.mutex)
            Dim As Boolean jsArrows = HW.scrollLock
            Dim As Integer jx = HW.joyX(1)
            Dim As Integer jy = HW.joyY(1)
            MutexUnlock(HW.mutex)

            If jsArrows Then
                If jx < 0 Then
                    code = 8      ' Left
                ElseIf jx > 0 Then
                    code = 9      ' Right
                ElseIf jy < 0 Then
                    code = 10     ' Down
                ElseIf jy > 0 Then
                    code = 11     ' Up
                End If
            End If
        End If

        ' Unit 3 disables FCTN/CTRL: arrow keys (8,9,10,11) map to S, D, X, E
        If u = 3 Then
            Select Case code
                Case 8  : code = 83
                Case 9  : code = 68
                Case 10 : code = 88
                Case 11 : code = 69
            End Select
        End If

        ' Unit 0 & Unit 3 force a-z -> A-Z (Use Unit 5 for full lowercase ASCII!)
        If (u = 0 Or u = 3) And (code >= 97 And code <= 122) Then
            code -= 32
        End If
    End If

    ' 5. Compute TI-99/4A Status: 1 = new key, -1 = same key held, 0 = none
    If code = -1 Then
        keyCode = -1
        status = 0
        lastKey(u) = -1
    ElseIf code = lastKey(u) Then
        keyCode = code
        status = -1
    Else
        keyCode = code
        status = 1
        lastKey(u) = code
    End If

    Sleep 2, 1
End Sub

' --- Integer (%) Overload so CALL KEY(#1, B%, BS%) compiles cleanly ---
Sub XB_CallKey Overload (ByVal unit As Double, ByRef keyCode As Integer, ByRef status As Integer)
    Dim As Double dKey = 0, dStat = 0
    XB_CallKey(unit, dKey, dStat)
    keyCode = Int(dKey)
    status = Int(dStat)
End Sub

' --- JOYST: Reads Joystick 1 & 2 polled by main window thread ---
Sub XB_CallJoyst(unit As Integer, ByRef jx As double, ByRef jy As double)
    If unit < 1 Or unit > 2 Then jx = 0 : jy = 0 : Exit Sub
    MutexLock(HW.mutex)
    jx = HW.joyX(unit)
    jy = HW.joyY(unit)
    MutexUnlock(HW.mutex)
    sleep 16,1
End Sub

' --- MOUSE: Reads mouse position (scaled to active graphics/text grid) & buttons ---
' Geneve ABASIC syntax: CALL MOUSE(row, col, buttons)
' buttons bitmask: 1 = Left, 2 = Right, 4 = Middle (0 if outside window or unclicked)
Sub XB_CallMouse Overload (ByRef row As Double, ByRef col As Double, ByRef buttons As Double)

	if HW.headless then exit sub
	
    Dim As Integer mx = -1, my = -1, mwheel = 0, mbtn = 0, mclip = 0
    If GetMouse(mx, my, mwheel, mbtn, mclip) <> 0 OrElse mx < 0 OrElse my < 0 OrElse my >= WIN_H Then
        buttons = 0
        Exit Sub
    End If

    MutexLock(HW.mutex)
    Dim As Integer curMode = HW.gfxMode
    Dim As Integer bufW = IIf(curMode > 0 AndAlso vdpHiResBuffer <> 0, vdpHiResBuffer->width, TI_WIDTH)
    Dim As Integer bufH = IIf(curMode > 0 AndAlso vdpHiResBuffer <> 0, vdpHiResBuffer->height, TI_HEIGHT)
    MutexUnlock(HW.mutex)

    ' Check 4:3 pillarbox bounds (Modes 0..10) vs fullscreen (Modes 11..12)
    Dim As Boolean isWide = (curMode = 11 OrElse curMode = 12)
    Dim As Integer viewX0 = IIf(isWide, 0, VIEW43_X0)
    Dim As Integer viewW  = IIf(isWide, WIN_W, VIEW43_W)

    ' Ignore mouse movement and clicks inside the black pillarbox borders
    If mx < viewX0 OrElse mx >= (viewX0 + viewW) Then
        buttons = 0
        Exit Sub
    End If

    Dim As Integer relX = mx - viewX0

    ' Map active viewport pixel -> buffer pixel -> logical coordinate space (1-based)
    Dim As Double px = (relX * bufW) / CDbl(viewW)
    Dim As Double py = (my * bufH) / CDbl(WIN_H)

    Select Case curMode
        Case 0, 4, 7
            row = Int((py * 192.0) / bufH) + 1
            col = Int((px * 256.0) / bufW) + 1
        Case 5, 6
            row = Int((py * 192.0) / bufH) + 1
            col = Int((px * 512.0) / bufW) + 1
        Case 1, 2, 3
            row = Int(py / 16.0) + 1
            col = Int(px / 8.0) + 1
        Case Else
            row = Int(py) + 1
            col = Int(px) + 1
    End Select

    buttons = mbtn
End Sub

Sub XB_CallMouse Overload (ByRef row As Double, ByRef col As Double, ByRef buttons As Double, ByRef wheel As Double)
    Dim As Integer mx = -1, my = -1, mwheel = 0, mbtn = 0, mclip = 0
    GetMouse(mx, my, mwheel, mbtn, mclip)
    wheel = mwheel
    XB_CallMouse(row, col, buttons)
End Sub

' --- TI Extended BASIC String Intrinsics (SEG$ and RPT$) ---
Function SEG(ByRef s As Const String, ByVal startPos As Integer, ByVal length As Integer) As String
    If startPos < 1 Then startPos = 1
    If length <= 0 Then Return ""
    Return Mid(s, startPos, length)
End Function

Function RPT(ByRef s As Const String, ByVal count As Integer) As String
    If count <= 0 Then Return ""
    Dim As String res = ""
    For i As Integer = 1 To count
        res += s
    Next i
    Return res
End Function

' --- VERSION: Returns Extended BASIC / ABASIC version number ---
Sub XB_CallVersion(ByRef ver As Double)
    ver = const_version
End Sub

' --- Compatibility Stubs for TI XB / Geneve Memory & Disk Calls ---
Sub XB_CallFiles(ByVal n As Integer)
End Sub

Sub XB_CallInit()
End Sub

Sub XB_CallPoke(ByVal addr As Integer, ByVal v1 As Integer, ByVal v2 As Integer = -1, ByVal v3 As Integer = -1)
End Sub

Sub XB_CallPeek Overload (ByVal addr As Integer, ByRef outVal As Double)
    outVal = 0
End Sub

Sub XB_CallPeek Overload (ByVal addr As Integer, ByRef v1 As Double, ByRef v2 As Double)
    v1 = 0 : v2 = 0
End Sub

Sub XB_CallPeek Overload (ByVal addr As Integer, ByRef v1 As Double, ByRef v2 As Double, ByRef v3 As Double)
    v1 = 0 : v2 = 0 : v3 = 0
End Sub

Sub XB_CallPeek Overload (ByVal addr As Integer, ByRef v1 As Double, ByRef v2 As Double, ByRef v3 As Double, ByRef v4 As Double)
    v1 = 0 : v2 = 0 : v3 = 0 : v4 = 0
End Sub

Function XB_Tab(ByVal targetCol As Integer) As String
    If HW.headless Then
        Dim As Integer n = Int(targetCol + 0.5)
        If n < 1 Then n = 1
        If n > XB_HEADLESS_MARGIN Then
            n = n - XB_HEADLESS_MARGIN * Int((n - 1) / XB_HEADLESS_MARGIN)
        End If
        If n < xbHeadlessCol Then
            XB_HeadlessEmitChar(10)
        End If
        Dim As Integer pad = n - xbHeadlessCol
        If pad <= 0 Then Return ""
        Return Space(pad)
    End If
    Dim As Integer curCol = xbCursorCol
    Dim As Integer effTarget = IIf(HW.gfxMode = 0, targetCol + 2, targetCol)
    Dim As Integer pad = effTarget - curCol
    If pad <= 0 Then Return ""
    Return Space(pad)
End Function

' ============================================================================
' 1964 Dartmouth BASIC Matrix Multiplication: MAT C = A * B
' ============================================================================
Sub XB_MatMul(A() As Double, B() As Double, C() As Double)
    Dim As Long r1 = UBound(A, 1)
    Dim As Long c1 = UBound(A, 2)
    Dim As Long r2 = UBound(B, 1)
    Dim As Long c2 = UBound(B, 2)

    If c1 <> r2 Then
        Print "MAT DIMENSION ERROR IN MULTIPLY"
        Exit Sub
    End If

    Dim temp(1 To r1, 1 To c2) As Double
    Dim As Long i, j, k
    Dim As Double sum

    For i = 1 To r1
        For j = 1 To c2
            sum = 0.0
            For k = 1 To c1
                sum += A(i, k) * B(k, j)
            Next k
            temp(i, j) = sum
        Next j
    Next i

    For i = 1 To r1
        For j = 1 To c2
            C(i, j) = temp(i, j)
        Next j
    Next i
End Sub

' ============================================================================
' 1964 Dartmouth BASIC Matrix Inversion: MAT B = INV(A)
' Uses Gauss-Jordan elimination with partial pivoting
' ============================================================================
Sub XB_MatInv(A() As Double, B() As Double)
    Dim As Long n = UBound(A, 1)
    If n <> UBound(A, 2) Then
        Print "MAT NON-SQUARE ERROR IN INV"
        Exit Sub
    End If

    Dim aug(1 To n, 1 To 2 * n) As Double
    Dim As Long i, j, k, pivot_row
    Dim As Double max_val, tmp, factor, pivot_val

    ' Build augmented matrix [A | I]
    For i = 1 To n
        For j = 1 To n
            aug(i, j) = A(i, j)
            aug(i, j + n) = IIf(i = j, 1.0, 0.0)
        Next j
    Next i

    ' Forward & backward elimination
    For i = 1 To n
        pivot_row = i
        max_val = Abs(aug(i, i))
        For k = i + 1 To n
            If Abs(aug(k, i)) > max_val Then
                max_val = Abs(aug(k, i))
                pivot_row = k
            End If
        Next k

        If max_val < 1E-12 Then
            Print "MAT SINGULAR MATRIX ERROR IN INV"
            Exit Sub
        End If

        ' Swap rows if needed
        If pivot_row <> i Then
            For j = 1 To 2 * n
                tmp = aug(i, j)
                aug(i, j) = aug(pivot_row, j)
                aug(pivot_row, j) = tmp
            Next j
        End If

        ' Normalize pivot row
        pivot_val = aug(i, i)
        For j = 1 To 2 * n
            aug(i, j) /= pivot_val
        Next j

        ' Eliminate column in all other rows
        For k = 1 To n
            If k <> i Then
                factor = aug(k, i)
                For j = 1 To 2 * n
                    aug(k, j) -= factor * aug(i, j)
                Next j
            End If
        Next k
    Next i

    ' Copy inverted right half into destination B
    For i = 1 To n
        For j = 1 To n
            B(i, j) = aug(i, j + n)
        Next j
    Next i
End Sub

SUB XB_CallForecolor(BYVAL col AS DOUBLE)
    DIM AS INTEGER c = INT(col)
    IF c >= 1 ANDALSO c <= 16 THEN
        MutexLock(HW.mutex)
        HW.fgColor80 = c
        hiResFg = CByte(c)
        MutexUnlock(HW.mutex)
    END IF
END SUB

SUB XB_CallBackcolor(BYVAL col AS DOUBLE)
    DIM AS INTEGER c = INT(col)
    IF c >= 1 ANDALSO c <= 16 THEN
        MutexLock(HW.mutex)
        HW.bgColor80 = c
        hiResBg = CByte(c)
        MutexUnlock(HW.mutex)
    END IF
END SUB

