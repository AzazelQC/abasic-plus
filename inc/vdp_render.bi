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
#include once "fbgfx.bi"
#include once "crt.bi"

using FB

Dim Shared As Integer xbCursorRow = 24
Dim Shared As Integer xbCursorCol = 3

Const DEFAULT_HIRES_W = 800
Const DEFAULT_HIRES_H = 600
Const VIEW43_W        = 1024 ' Exact 4:3 width at 768 height
Const VIEW43_X0       = (WIN_W - VIEW43_W) \ 2 ' 148 px left/right pillarbox

Dim Shared vdpBgBuffer     As FB.Image Ptr
Dim Shared vdpSpriteBuffer As FB.Image Ptr
Dim Shared vdpComposite    As FB.Image Ptr
Dim Shared vdpHiResBuffer  As FB.Image Ptr
Dim Shared coincGrid(0 To TI_WIDTH - 1, 0 To TI_HEIGHT - 1) As UByte
Dim Shared As Integer lastGfxRow = 1, lastGfxCol = 1

' Helper: Converts v9938 8-bit G3R3B2 color (0-255) to 32-bit RGBA
Function V9938_Color256(ByVal c As UByte) As UInteger
    Dim As UByte g = ((c Shr 5) And &H07) * 255 \ 7
    Dim As UByte r = ((c Shr 2) And &H07) * 255 \ 7
    Dim As UByte b = (c And &H03) * 255 \ 3
    Return RGBA(r, g, b, 255)
End Function

Function VDP_ResolveDrawColor(ByVal lineType As Integer, ByVal overrideCol As UInteger = &HFFFFFFFF) As UInteger
    Dim As UInteger cIdx = IIf(overrideCol <> &HFFFFFFFF, overrideCol, IIf(lineType = 0, HW.bgColor80, HW.fgColor80))

    ' If a 24/32-bit RGB() value was passed in ANY HiRes mode (Modes 7..12), honor it directly!
    If HW.gfxMode >= 7 AndAlso ((cIdx And &HFF000000) <> 0 OrElse cIdx > 255) Then
        Return cIdx Or &HFF000000
    End If

    Select Case HW.gfxMode
        Case 7, 8
            ' 256-color direct G3R3B2 (0..255)
            If lineType <> 0 And cIdx = 0 Then cIdx = 255
            Return V9938_Color256(CByte(cIdx And &HFF))

        Case 9 To 12
            ' 24/32-bit RGB modes (default to white if fg is unset)
            If lineType <> 0 And cIdx = 0 Then Return RGBA(255, 255, 255, 255)
            Return V9938_Color256(CByte(cIdx And &HFF))

        Case Else
            ' Modes 1..6: Standard 1-based 16-color palette
            If cIdx < 1 Or cIdx > 16 Then cIdx = IIf(lineType = 0, 2, 16)
            Return TI_Palette(cIdx)
    End Select
End Function

' Helper: Maps logical (row, col) to scaled buffer (x, y) and returns (scaleX, scaleY)
Sub VDP_MapCoords(ByVal row As Integer, ByVal col As Integer, ByRef outX As Integer, ByRef outY As Integer, ByRef scaleX As Double, ByRef scaleY As Double)
    Dim As Double bufW = CDbl(vdpHiResBuffer->width)
    Dim As Double bufH = CDbl(vdpHiResBuffer->height)
    Dim As Double logW, logH

    Select Case HW.gfxMode
        Case 4, 7
            logW = 256.0 : logH = 192.0
        Case 5, 6
            logW = 512.0 : logH = 192.0
        Case Else
            ' Modes 8..12: 1:1 native pixel coordinates
            logW = bufW  : logH = bufH
    End Select

    scaleX = bufW / logW
    scaleY = bufH / logH
    outX   = Int((col - 1) * scaleX + 0.5)
    outY   = Int((row - 1) * scaleY + 0.5)
End Sub

Sub VDP_InitCanvases()
	If HW.headless Then
        ScreenRes WIN_W, WIN_H, 32, 2, FB.GFX_NULL
    Else
        ScreenRes WIN_W, WIN_H, 32, 2
        Width WIN_W \ 8, WIN_H \ 16
        WindowTitle "TI-99/4A & ABASIC 64-Bit VDP"
    End If
    vdpBgBuffer     = ImageCreate(TI_WIDTH, TI_HEIGHT, RGBA(0, 0, 0, 255))
    vdpSpriteBuffer = ImageCreate(TI_WIDTH, TI_HEIGHT, RGBA(0, 0, 0, 0))
    vdpComposite    = ImageCreate(TI_WIDTH, TI_HEIGHT, RGBA(0, 0, 0, 255))
    vdpHiResBuffer  = ImageCreate(DEFAULT_HIRES_W, DEFAULT_HIRES_H, RGBA(0, 0, 0, 255))
End Sub

Sub VDP_DestroyCanvases()
    ImageDestroy(vdpBgBuffer)
    ImageDestroy(vdpSpriteBuffer)
    ImageDestroy(vdpComposite)
    If vdpHiResBuffer <> 0 Then ImageDestroy(vdpHiResBuffer)
End Sub

Sub VDP_PresentToWindow()
    Static As Integer lutX0(0 To VIEW43_W - 1), lutY0(0 To WIN_H - 1)
    Static As Integer lutXHi(0 To WIN_W - 1),   lutYHi(0 To WIN_H - 1)
    Static As Integer lutXSpr(0 To WIN_W - 1),  lutYSpr(0 To WIN_H - 1)
    Static As Integer lastSrcW = -1, lastSrcH = -1, lastViewW = -1
    Static As Boolean lut0Ready = False
    
	if HW.headless then exit sub
	
    If Not lut0Ready Then
        For x As Integer = 0 To VIEW43_W - 1
            lutX0(x) = (x * TI_WIDTH) \ VIEW43_W
        Next x
        For y As Integer = 0 To WIN_H - 1
            lutY0(y) = (y * TI_HEIGHT) \ WIN_H
        Next y
        lut0Ready = True
    End If

    MutexLock(HW.mutex)
    Dim As Integer curMode = HW.gfxMode
    Dim As FB.Image Ptr activeImg
    If curMode = 0 Then
        Put vdpComposite, (0, 0), vdpBgBuffer, PSet
        Put vdpComposite, (0, 0), vdpSpriteBuffer, Alpha
        activeImg = vdpComposite
    Else
        activeImg = vdpHiResBuffer
    End If

    Dim As Integer srcW = activeImg->width
    Dim As Integer srcH = activeImg->height
    ' Modes 11 (1320x768) & 12 (1920x1024) fill the entire widescreen window; Modes <= 10 use 4:3 pillarbox
    Dim As Boolean isWide = (curMode = 11 Or curMode = 12)
    Dim As Integer viewW  = IIf(isWide, WIN_W, VIEW43_W)
    Dim As Integer viewX0 = IIf(isWide, 0, VIEW43_X0)

    If curMode > 0 And (srcW <> lastSrcW Or srcH <> lastSrcH Or viewW <> lastViewW) Then
        For x As Integer = 0 To viewW - 1
            lutXHi(x)  = (x * srcW) \ viewW
            lutXSpr(x) = (x * TI_WIDTH) \ viewW
        Next x
        For y As Integer = 0 To WIN_H - 1
            lutYHi(y)  = (y * srcH) \ WIN_H
            lutYSpr(y) = (y * TI_HEIGHT) \ WIN_H
        Next y
        lastSrcW  = srcW
        lastSrcH  = srcH
        lastViewW = viewW
    End If

    Dim As Long srcPitch, sprPitch
    Dim As Integer dstPitch = WIN_W * SizeOf(ULong)
    Dim As Any Ptr rawSrcPtr, rawSprPtr
    ImageInfo(activeImg, , , , srcPitch, rawSrcPtr)
    ImageInfo(vdpSpriteBuffer, , , , sprPitch, rawSprPtr)

    ' V9938 enables sprites in Mode 0 and all Graphics Modes (>= 4), disabling them in Text Modes (1..3)
    Dim As Boolean showHiResSprites = (curMode >= 4)

    Dim As ULong borderCol = RGBA(0, 0, 0, 255)
   
    If curMode = 0 Then
        If HW.backdrop >= 2 AndAlso HW.backdrop <= 16 Then
            borderCol = TI_Palette(HW.backdrop)
        End If
    ElseIf curMode >= 1 AndAlso curMode <= 10 Then
        borderCol = VDP_ResolveDrawColor(0)
    End If
    
    ScreenLock()
    Dim As ULong Ptr dstPtr = Cast(ULong Ptr, ScreenPtr())
    For y As Integer = 0 To WIN_H - 1
        Dim As Integer sy = IIf(curMode = 0, lutY0(y), lutYHi(y))
        Dim As ULong Ptr sRow = Cast(ULong Ptr, Cast(UByte Ptr, rawSrcPtr) + sy * srcPitch)
        Dim As ULong Ptr dRow = Cast(ULong Ptr, Cast(UByte Ptr, dstPtr) + y * dstPitch)

        For x As Integer = 0 To viewX0 - 1
            dRow[x] = borderCol
        Next x
        If curMode = 0 Then
            For x As Integer = 0 To viewW - 1
                dRow[viewX0 + x] = sRow[lutX0(x)]
            Next x
        ElseIf showHiResSprites Then
            Dim As ULong Ptr sprRow = Cast(ULong Ptr, Cast(UByte Ptr, rawSprPtr) + lutYSpr(y) * sprPitch)
            For x As Integer = 0 To viewW - 1
                Dim As ULong spPx = sprRow[lutXSpr(x)]
                If (spPx And &HFF000000UL) <> 0 Then
                    dRow[viewX0 + x] = spPx
                Else
                    dRow[viewX0 + x] = sRow[lutXHi(x)]
                End If
            Next x
        Else
            For x As Integer = 0 To viewW - 1
                dRow[viewX0 + x] = sRow[lutXHi(x)]
            Next x
        End If
        For x As Integer = viewX0 + viewW To WIN_W - 1
            dRow[x] = borderCol
        Next x
    Next y
       
    ScreenUnlock()
    MutexUnlock(HW.mutex)
End Sub

Sub VDP_RenderTile(col As Integer, row As Integer, ch As UByte, colorByte As UByte, pat() As UByte)
    Dim As Integer fg = (colorByte Shr 4) + 1
    Dim As Integer bg = (colorByte And &H0F) + 1
    For py As Integer = 0 To 7
        Dim As UByte bits = pat(ch, py)
        For px As Integer = 0 To 7
            Dim As Integer clr = IIf((bits And (1 Shl (7 - px))) <> 0, fg, bg)
            If clr > 1 Then PSet vdpBgBuffer, (col * 8 + px, row * 8 + py), TI_Palette(clr)
        Next px
    Next py
End Sub

Sub VDP_RenderBackground(backdrop As UByte, scr() As UByte, pat() As UByte, clrTbl() As UByte)
    Line vdpBgBuffer, (0, 0)-(TI_WIDTH - 1, TI_HEIGHT - 1), TI_Palette(backdrop), BF
    For row As Integer = 0 To 23
        For col As Integer = 0 To 31
            Dim As UByte ch = scr(row * 32 + col)
            VDP_RenderTile(col, row, ch, clrTbl(ch \ 8), pat())
        Next col
    Next row
End Sub

Dim Shared sprColorGrid(0 To TI_WIDTH - 1, 0 To TI_HEIGHT - 1) As UByte

Function VDP_DrawSingleSprite(spIdx As Integer, sp As SpriteObj, pat() As UByte, ByVal mag As Integer = 1) As Boolean
    Dim As Boolean hit = False
    Dim As Integer sx = Int(sp.x), sy = Int(sp.y) + 1
    Dim As Integer magscale = IIf(mag = 2 Or mag = 4, 2, 1)
    Dim As Integer tileSpan = IIf(mag >= 3, 16, 8)

    For ty As Integer = 0 To tileSpan - 1
        Dim As Integer rowIdx = ty And 15
        Dim As UByte rowCol = sp.lineColor(rowIdx)
        Dim As Boolean doOr = sp.ccFlag(rowIdx)

        For tx As Integer = 0 To tileSpan - 1
            ' TI-99/4A 16x16 quad layout: Top-Left (+0), Bottom-Left (+1), Top-Right (+2), Bottom-Right (+3)
            Dim As Integer chOffset = ((tx \ 8) * 2) + (ty \ 8)
            Dim As UByte bits = pat((sp.charCode + chOffset) And &HFF, ty And 7)
            If (bits And (1 Shl (7 - (tx And 7)))) = 0 Then Continue For

            For syOff As Integer = 0 To magscale - 1
                For sxOff As Integer = 0 To magscale - 1
                    Dim As Integer dx = (sx + tx * magscale + sxOff) And &HFF
                    Dim As Integer dy = sy + ty * magscale + syOff
                    If dy >= 0 And dy < TI_HEIGHT Then
                        If coincGrid(dx, dy) <> 0 Then hit = True
                        coincGrid(dx, dy) = spIdx

                        Dim As UByte vdpTop = IIf(rowCol >= 1 And rowCol <= 16, rowCol - 1, 0)
                        Dim As UByte vdpBot = sprColorGrid(dx, dy)
                        Dim As UByte finalVdp = IIf(doOr, vdpTop Or vdpBot, vdpTop)

                        If finalVdp > 0 Then
                            sprColorGrid(dx, dy) = finalVdp
                            PSet vdpSpriteBuffer, (dx, dy), TI_Palette(finalVdp + 1)
                        End If
                    End If
                Next sxOff
            Next syOff
        Next tx
    Next ty
    Return hit
End Function

Function VDP_RenderSprites(sprites() As SpriteObj, pat() As UByte, ByVal mag As Integer = 1) As Boolean
    Line vdpSpriteBuffer, (0, 0)-(TI_WIDTH - 1, TI_HEIGHT - 1), RGBA(0, 0, 0, 0), BF
    memset(@coincGrid(0, 0), 0, TI_WIDTH * TI_HEIGHT)
    memset(@sprColorGrid(0, 0), 0, TI_WIDTH * TI_HEIGHT)
    Dim As Boolean anyHit = False
    For i As Integer = 32 To 1 Step -1
        If sprites(i).active Then
            If VDP_DrawSingleSprite(i, sprites(i), pat(), mag) Then anyHit = True
        End If
    Next i
    Return anyHit
End Function

Sub VDP_TickAndRender()
    Static As UByte localScreen(0 To 767), localColor(0 To 31)
    Static As UByte localPattern(0 To 255, 0 To 7)
    Static As SpriteObj localSprites(1 To 32)
    
    MutexLock(HW.mutex)
    Dim As Boolean needBg = HW.bgDirty
    Dim As UByte backdrop = HW.backdrop
    Dim As Integer curMag = IIf(HW.magnify >= 1 And HW.magnify <= 4, HW.magnify, 1)
    If needBg Then
        memcpy(@localScreen(0), @HW.screenTable(0), 768)
        memcpy(@localPattern(0, 0), @HW.patternTable(0, 0), 2048)
        memcpy(@localColor(0), @HW.colorTable(0), 32)
        HW.bgDirty = False
    End If
    For i As Integer = 1 To 32
        With HW.sprites(i)
            If .active Then
                .x += (.vx / 16.0)
                .y += (.vy / 16.0)
                If .x >= 256 Then .x -= 256
                If .x < 0    Then .x += 256
                If .y >= 256 Then .y -= 256
                If .y < 0    Then .y += 256
            End If
            localSprites(i) = HW.sprites(i)
        End With
    Next i
    MutexUnlock(HW.mutex)
    
    If needBg Then VDP_RenderBackground(backdrop, localScreen(), localPattern(), localColor())
    If VDP_RenderSprites(localSprites(), localPattern(), curMag) Then
        MutexLock(HW.mutex)
        HW.coincAllFlag = True
        MutexUnlock(HW.mutex)
    End If
    VDP_PresentToWindow()
End Sub

' ============================================================================
' ABASIC High-Res & Expanded RGB Graphics Primitives (Modes 1..12)
' ============================================================================

Sub XB_CallGraphics(ByVal mode As Integer)
    Dim As Integer newW = DEFAULT_HIRES_W
    Dim As Integer newH = DEFAULT_HIRES_H

        Select Case mode
        Case 1  : newW = 320  : newH = 384   ' 40x24 Text Mode (8x16 font -> 40 cols x 24 rows)
        Case 2  : newW = 640  : newH = 384   ' 80x24 Text Mode (8x16 font -> 80 cols x 24 rows)
        Case 3  : newW = 640  : newH = 432   ' 80x27 Text Mode (8x16 font -> 80 cols x 27 rows)
        Case 4  : newW = 256  : newH = 192   ' 32x24 Graphics Mode (256x192, 8x8 chars, Sprite Mode 2)
        Case 5  : newW = 512  : newH = 192   ' 64x24 Graphics Mode (512x192, 8x8 chars, Sprite Mode 2)
        Case 6  : newW = 512  : newH = 212   ' 64x26.5 Graphics Mode (512x212, 8x8 chars, Sprite Mode 2)
        Case 7  : newW = 256  : newH = 192   ' 32x24 256-Color Graphics Mode (256x192, 8x8 chars)
        Case 8  : newW = 640  : newH = 480   ' 640x480 x 256 (80x30 text)
        Case 9  : newW = 800  : newH = 600   ' 800x600 x RGB (100x37 text)
        Case 10 : newW = 1024 : newH = 768   ' 1024x768 x RGB (128x48 text)
        Case 11 : newW = 1320 : newH = 768   ' 1320x768 x RGB (165x48 text)
        Case 12 : newW = 1920 : newH = 1024  ' 1920x1024 x RGB (240x64 text)
        Case Else
            newW = DEFAULT_HIRES_W
            newH = DEFAULT_HIRES_H
    End Select

    MutexLock(HW.mutex)
    HW.gfxMode = mode
    If mode = 0 Then
        HW.textCols = 32 : HW.textRows = 24
        memset(@HW.screenTable(0), 32, 768)
        HW.bgDirty = True
    Else
        Dim As Integer charH = IIf(mode >= 4 AndAlso mode <= 7, 8, 16)
        HW.textCols = newW \ 8
        HW.textRows = newH \ charH

        If mode = 7 Or mode = 8 Then
            HW.fgColor80 = 255
            HW.bgColor80 = 0
        ElseIf mode >= 9 And mode <= 12 Then
            HW.fgColor80 = RGBA(255, 255, 255, 255)
            HW.bgColor80 = RGBA(0, 0, 0, 255)
        Else
            ' Modes 1..6 (including 40x24 & 80x24 text): White (16) on Black (2)
            HW.fgColor80 = 16
            HW.bgColor80 = 2
        End If

        If vdpHiResBuffer = 0 OrElse vdpHiResBuffer->width <> newW OrElse vdpHiResBuffer->height <> newH Then
            If vdpHiResBuffer <> 0 Then ImageDestroy(vdpHiResBuffer)
            vdpHiResBuffer = ImageCreate(newW, newH, RGBA(0, 0, 0, 255))
        End If

        Dim As UInteger clearCol = VDP_ResolveDrawColor(0)
        Line vdpHiResBuffer, (0, 0)-(newW - 1, newH - 1), clearCol, BF
    End If
    xbCursorRow = 1
    xbCursorCol = 1
    MutexUnlock(HW.mutex)
End Sub

' ABASIC Syntax: CALL DCOLOR(fg) -> sets foreground color only
Sub XB_CallDColor Overload (ByVal fg As UInteger)
    MutexLock(HW.mutex)
    HW.fgColor80 = fg
    MutexUnlock(HW.mutex)
End Sub

' ABASIC Syntax: CALL DCOLOR(fg, bg) -> sets both foreground and background colors
Sub XB_CallDColor Overload (ByVal fg As UInteger, ByVal bg As UInteger)
    MutexLock(HW.mutex)
    HW.fgColor80 = fg
    HW.bgColor80 = bg
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallPlot(ByVal row As Integer, ByVal col As Integer, ByVal colr As UInteger = &HFFFFFFFF)
    MutexLock(HW.mutex)
    Dim As Integer x, y
    Dim As Double sx, sy
    VDP_MapCoords(row, col, x, y, sx, sy)
    PSet vdpHiResBuffer, (x, y), VDP_ResolveDrawColor(1, colr)
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallLine(ByVal r1 As Integer, ByVal c1 As Integer, ByVal r2 As Integer, ByVal c2 As Integer, ByVal colr As UInteger = &HFFFFFFFF)
    MutexLock(HW.mutex)
    Dim As Integer x1, y1, x2, y2
    Dim As Double sx, sy
    VDP_MapCoords(r1, c1, x1, y1, sx, sy)
    VDP_MapCoords(r2, c2, x2, y2, sx, sy)
    Line vdpHiResBuffer, (x1, y1)-(x2, y2), VDP_ResolveDrawColor(1, colr)
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallBox(ByVal r1 As Integer, ByVal c1 As Integer, ByVal r2 As Integer, ByVal c2 As Integer, ByVal colr As UInteger = &HFFFFFFFF, ByVal filled As Integer = 0)
    MutexLock(HW.mutex)
    Dim As Integer x1, y1, x2, y2
    Dim As Double sx, sy
    VDP_MapCoords(r1, c1, x1, y1, sx, sy)
    VDP_MapCoords(r2, c2, x2, y2, sx, sy)
    Dim As UInteger drawCol = VDP_ResolveDrawColor(1, colr)
    If filled <> 0 Then
        Line vdpHiResBuffer, (x1, y1)-(x2, y2), drawCol, BF
    Else
        Line vdpHiResBuffer, (x1, y1)-(x2, y2), drawCol, B
    End If
    MutexUnlock(HW.mutex)
End Sub

' ABASIC Syntax: CALL CIRCLE(line-type, pixel-row, pixel-column, radius [, rgbColor])
Sub XB_CallCircle(ByVal lineType As Integer, ByVal row As Integer, ByVal col As Integer, ByVal radius As Integer, ByVal rgbColor As UInteger = &HFFFFFFFF)
    MutexLock(HW.mutex)
    If vdpHiResBuffer = 0 Then
        MutexUnlock(HW.mutex)
        Exit Sub
    End If

    Dim As Integer x, y
    Dim As Double sx, sy
    VDP_MapCoords(row, col, x, y, sx, sy)

    Dim As Integer r = Int(radius * sx + 0.5)
    Dim As Single aspect = CSng(sy / sx)

    If lineType = 2 Then
        ' line-type 2: XOR / Invert mode against existing pixels
        Dim As Integer bufW = vdpHiResBuffer->width
        Dim As Integer bufH = vdpHiResBuffer->height
        Dim As Double angle, stepRad = 1.0 / IIf(r > 0, r, 1)
        Dim As Integer px, py, lastX = -9999, lastY = -9999
        For angle = 0 To 6.28318530718 Step stepRad
            px = x + Int(Cos(angle) * r + 0.5)
            py = y + Int(Sin(angle) * r * aspect + 0.5)
            If px >= 0 And px < bufW And py >= 0 And py < bufH Then
                If px <> lastX Or py <> lastY Then
                    PSet vdpHiResBuffer, (px, py), Point(px, py, vdpHiResBuffer) Xor &H00FFFFFF
                    lastX = px
                    lastY = py
                End If
            End If
        Next
    Else
        Dim As UInteger drawCol = VDP_ResolveDrawColor(lineType, rgbColor)
        Circle vdpHiResBuffer, (x, y), r, drawCol, , , aspect
    End If
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallDraw(ByVal r1 As Integer, ByVal c1 As Integer, ByVal r2 As Integer, ByVal c2 As Integer, ByVal colr As UInteger = &HFFFFFFFF)
    XB_CallLine(r1, c1, r2, c2, colr)
    lastGfxRow = r2 : lastGfxCol = c2
End Sub

Sub XB_CallDrawTo(ByVal r2 As Integer, ByVal c2 As Integer, ByVal colr As UInteger = &HFFFFFFFF)
    XB_CallLine(lastGfxRow, lastGfxCol, r2, c2, colr)
    lastGfxRow = r2 : lastGfxCol = c2
End Sub

Sub XB_CallFill(ByVal row As Integer, ByVal col As Integer, ByVal fillColr As UInteger = &HFFFFFFFF, ByVal borderColr As UInteger = &HFFFFFFFF)
    MutexLock(HW.mutex)
    If vdpHiResBuffer <> 0 Then
        Dim As Integer x, y
        Dim As Double sx, sy
        VDP_MapCoords(row, col, x, y, sx, sy)
        Dim As UInteger fCol = VDP_ResolveDrawColor(1, fillColr)
        If borderColr = &HFFFFFFFF Then
            Paint vdpHiResBuffer, (x, y), fCol
        Else
            Paint vdpHiResBuffer, (x, y), fCol, VDP_ResolveDrawColor(1, borderColr)
        End If
    End If
    MutexUnlock(HW.mutex)
End Sub

Sub XB_CallPoint(ByVal row As Integer, ByVal col As Integer, ByRef outColor As Double)
    MutexLock(HW.mutex)
    If vdpHiResBuffer = 0 Then
        outColor = 0
    Else
        Dim As Integer x, y
        Dim As Double sx, sy
        VDP_MapCoords(row, col, x, y, sx, sy)
        outColor = Point(x, y, vdpHiResBuffer)
    End If
    MutexUnlock(HW.mutex)
End Sub
