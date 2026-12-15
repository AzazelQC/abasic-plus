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
'
' Developed with AI assistance

#include once "fbgfx.bi"
#include once "xb_compat.bi"
#include once "X11/Xlib.bi"
XInitThreads()

using FB

Const SCALE     = 5
Const TI_WIDTH  = 256
Const TI_HEIGHT = 192
Const WIN_W     = 1320
Const WIN_H     = 768
Const const_version = 2.02


Dim Shared TI_Palette(1 To 16) As UInteger = { _
    RGBA(0,   0,   0,   0),   RGBA(0,   0,   0,   255), _
    RGBA(33,  200, 66,  255), RGBA(94,  220, 120, 255), _
    RGBA(84,  85,  237, 255), RGBA(125, 118, 252, 255), _
    RGBA(212, 82,  77,  255), RGBA(66,  235, 245, 255), _
    RGBA(252, 85,  84,  255), RGBA(255, 121, 120, 255), _
    RGBA(212, 193, 84,  255), RGBA(230, 206, 128, 255), _
    RGBA(33,  176, 59,  255), RGBA(201, 91,  186, 255), _
    RGBA(204, 204, 204, 255), RGBA(255, 255, 255, 255)  _
}

Type SpriteObj
    active       As Boolean
    charCode     As UByte
    colorIdx     As UByte
    lineColor(0 To 15) As UByte ' 1..16 palette per scanline
    ccFlag(0 To 15)    As Boolean ' True = bitwise OR with lower-priority sprite
    x            As Single
    y            As Single
    vx           As Single
    vy           As Single
End Type

Type Joystick
    x As Single
    y As Single
    b As Integer
End Type

Type HardwareBus
    mutex           As Any Ptr
    systemRunning   As Boolean
    alphaLock       As Boolean
    scrollLock      As Boolean   ' False = Arrow keys act as TI cursor keys; True = Arrow keys act as Joystick 1
    
    screenTable(0 To 767)          As UByte
    patternTable(0 To 255, 0 To 7) As UByte
    colorTable(0 To 31)            As UByte
    backdrop        As UByte
    bgDirty         As Boolean
    sprites(1 To 32) As SpriteObj
    coincAllFlag    As Boolean
    keyQueue        As String * 64
    keyLen          As Integer
	magnify 		As Integer
	headless        As Boolean
	ansi_basic		As Boolean
	 
    joyX(1 To 2)     As Integer
    joyY(1 To 2)     As Integer
    joyFire(1 To 2)  As Boolean

    gfxMode         As Integer  ' 0=TI 32x24, 2=80x24 Text, 4=256x192 16c, 6=512x192 16c, 7=256x192 256c, 8=640x480x256, 9=800x600 RGB, 10=1024x768 RGB, 11=1320x768 RGB, 12=1920x1024 RGB
    textCols        As Integer  ' 32 (mode 0), 40 (mode 1), 80 (mode 2)
    textRows        As Integer  ' 24 (or 26)
    screen80(0 To 2159) As UByte ' Up to 80x27 text buffer
    fgColor80       As UInteger ' Supports 1..16 palette, 0..255 G3R3B2, and 24/32-bit RGB
    bgColor80       As UInteger ' Supports 1..16 palette, 0..255 G3R3B2, and 24/32-bit RGB

End Type

Dim Shared HW As HardwareBus

#include once "inc/vdp_render.bi"
#include once "inc/xb_api.bi"
#include once "inc/xb_dos.bi"
#include once "inc/interpreter.bi"

Dim As Boolean isHeadless = (InStr(UCase(Command()), "--HEADLESS") > 0)

HW.headless      = isHeadless
HW.mutex         = MutexCreate()
HW.systemRunning = True
HW.alphaLock     = False
HW.scrollLock    = False
HW.backdrop      = 8

If Not isHeadless Then
    XB_InitSpeech()
    XB_InitSound()
End If

VDP_InitCanvases()
XB_InitText()

Dim As Any Ptr interpThread = ThreadCreate(@InterpreterThread, 0, 2 * 1024 * 1024)
Dim As Double nextFrame = Timer
Dim As Joystick my_joystick(0 To 1)

Do
    Dim As Double now = Timer

    If now >= nextFrame Then
        VDP_TickAndRender()
        nextFrame += (1.0 / 60.0)
        If now - nextFrame > 0.1 Then
            nextFrame = now
        End If
    End If

    ' Toggle Alpha Lock on Caps Lock keypress
    Static As Boolean prevCaps = False
    if not HW.headless then
	    Dim As Boolean curCaps = MultiKey(SC_CAPSLOCK)
		If curCaps And (Not prevCaps) Then
        	HW.alphaLock = Not HW.alphaLock
	    End If
    	prevCaps = curCaps
    	
    	Dim As FB.Event ev
        While ScreenEvent(@ev)
            If ev.type = EVENT_WINDOW_CLOSE Then
                MutexLock(HW.mutex)
                HW.systemRunning = False
                MutexUnlock(HW.mutex)
                Exit Do
            End If
        Wend

    end if
    
    ' Toggle Scroll Lock (Arrow Keys: OFF = TI Cursor Keys, ON = Joystick 1)
    Static As Boolean prevScroll = False
    if not HW.headless then
		Dim As Boolean curScroll = MultiKey(SC_SCROLLLOCK)
		If curScroll And (Not prevScroll) Then
		    MutexLock(HW.mutex)
		    HW.scrollLock = Not HW.scrollLock
		    MutexUnlock(HW.mutex)
		End If
		prevScroll = curScroll
	end if


    ' Original InKey keyboard & arrow handler
    Dim As String k = InKey
    if HW.headless then k = ""
    
    If Len(k) > 0 Then
        Dim As Integer tiCode = 0
        If Len(k) = 1 Then
            tiCode = Asc(k)
           	If HW.alphaLock AndAlso CBool(tiCode >= 97 And tiCode <= 122) Then 
            	tiCode -= 32
			ElseIf Len(k) = 2 And Asc(Left(k, 1)) = 255 Then
         		Select Case Right(k, 1)
             		Case "k"
                 		MutexLock(HW.mutex)
                 		HW.systemRunning = False
                 		MutexUnlock(HW.mutex)
                 		Exit Do
					Case "H" : If Not HW.scrollLock Then tiCode = 11 ' Up Arrow    -> TI FCTN+E (11)
					Case "P" : If Not HW.scrollLock Then tiCode = 10 ' Down Arrow  -> TI FCTN+X (10)
					Case "K" : If Not HW.scrollLock Then tiCode = 8  ' Left Arrow  -> TI FCTN+S (8)
					Case "M" : If Not HW.scrollLock Then tiCode = 9  ' Right Arrow -> TI FCTN+D (9)
					Case ";", "S" : tiCode = 3  ' F1 / Del -> TI FCTN+1 (3)
					Case "<", "R" : tiCode = 4  ' F2 / Ins -> TI FCTN+2 (4)
					Case "=" : tiCode = 7  ' F3          -> TI FCTN+3 (7)
					Case ">" : tiCode = 2  ' F4          -> TI FCTN+4 (2)
					Case "?" : tiCode = 14 ' F5          -> TI FCTN+5 (14)
					Case "@" : tiCode = 12 ' F6          -> TI FCTN+6 (12)
					Case "A" : tiCode = 1  ' F7          -> TI FCTN+7 (1)
					Case "B" : tiCode = 6  ' F8          -> TI FCTN+8 (6)
					Case "C" : tiCode = 15 ' F9          -> TI FCTN+9 (15)
		      	End Select
			End If
		End If
		
        If tiCode > 0 Then
            MutexLock(HW.mutex)
            If HW.keyLen < 64 Then
                HW.keyLen += 1
                Mid(HW.keyQueue, HW.keyLen, 1) = Chr(tiCode)
            End If
            MutexUnlock(HW.mutex)
        End If
    End If

	if not HW.headless then
		If MultiKey(SC_ESCAPE) Then HW.systemRunning = False

		' Physical USB Joysticks (reset to 0 when unplugged)
		If GetJoystick(0, my_joystick(0).b, my_joystick(0).x, my_joystick(0).y) <> 0 Then
		    my_joystick(0).b = 0 : my_joystick(0).x = 0 : my_joystick(0).y = 0
		End If
		If GetJoystick(1, my_joystick(1).b, my_joystick(1).x, my_joystick(1).y) <> 0 Then
		    my_joystick(1).b = 0 : my_joystick(1).x = 0 : my_joystick(1).y = 0
		End If
	end if

    
    MutexLock(HW.mutex)
    
	if not HW.headless then	
		Dim As Boolean jsArrowMode = HW.scrollLock
		HW.joyX(1) = 0 : HW.joyY(1) = 0
		If CBool(my_joystick(0).x < -0.5) OrElse (jsArrowMode AndAlso CBool(MultiKey(SC_LEFT)))  Then HW.joyX(1) = -4
		If CBool(my_joystick(0).x >  0.5) OrElse (jsArrowMode AndAlso CBool(MultiKey(SC_RIGHT))) Then HW.joyX(1) =  4
		If CBool(my_joystick(0).y < -0.5) OrElse (jsArrowMode AndAlso CBool(MultiKey(SC_UP)))    Then HW.joyY(1) =  4
		If CBool(my_joystick(0).y >  0.5) OrElse (jsArrowMode AndAlso CBool(MultiKey(SC_DOWN)))  Then HW.joyY(1) = -4
		HW.joyFire(1) = (my_joystick(0).b > 0)

		HW.joyX(2) = 0 : HW.joyY(2) = 0
		If my_joystick(1).x < -0.5 Then HW.joyX(2) = -4
		If my_joystick(1).x >  0.5 Then HW.joyX(2) =  4
		If my_joystick(1).y < -0.5 Then HW.joyY(2) =  4
		If my_joystick(1).y >  0.5 Then HW.joyY(2) = -4
		HW.joyFire(2) = (my_joystick(1).b > 0)
	end if
	
    MutexUnlock(HW.mutex)

    Sleep 1, 1
Loop While HW.systemRunning

posix_signal(SIGALRM, @OnShutdownTimeout)
posix_alarm(1)

For c As Integer = 1 To 255
    XB_Close(c)
Next c
If interpThread <> 0 Then ThreadWait(interpThread)

VDP_DestroyCanvases()
If Not HW.headless Then Screen 0

SND.running = False
If SND.thread <> 0 Then ThreadWait(SND.thread)
If SND.mutex <> 0 Then MutexDestroy(SND.mutex)
If speechReady Then espeak_Terminate()
MutexDestroy(HW.mutex)

posix_alarm(0)
End 0
