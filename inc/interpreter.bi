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

Sub XB_ShowSplashScreen( _
	ByVal titleLine1 As String, _
	ByVal titleLine2 As String, _
	ByVal subTitle   As String, _
	ByVal copyLine   As String, _
	ByVal promptText As String, _
	ByVal waitForKey As Boolean = False, _
	ByVal holdMs     As Integer = 1500)

	XB_CallClear()
	XB_CallScreen(8) ' Classic TI-99/4A Cyan (8) backdrop
		
	' Define 2x2 Texas Instruments logo characters in Set 9 (ASCII 96-99)
	XB_CallChar(96, "0F3040408C8C8080") ' Top-Left of Smiley
	XB_CallChar(97, "8090884740300F00") ' Bottom-Left of Smiley
	XB_CallChar(98, "F00C020231310101") ' Top-Right of Smiley
	XB_CallChar(99, "010911E2020CF000") ' Bottom-Right of Smiley
	
	XB_CallChar(55, "3C4299A1A199423C")	' Copyright Symbol
	XB_CallColor(9, 2, 8)               ' Black (2) on Cyan (8)

	' Use Sets 10-16 + Set 2 (avoids Set 1 [Space], Sets 3-8 [Digits & Letters], Set 9 [Logo])
	Dim As Integer barSets(0 To 7)  = {10, 11, 12, 13, 14, 15, 16, 2}
	Dim As Integer barChars(0 To 15) = { _
		104, 105, _ ' Set 10
		112, 113, _ ' Set 11
		120, 121, _ ' Set 12
		128, 129, _ ' Set 13
		136, 137, _ ' Set 14
		144, 145, _ ' Set 15
		152, 153, _ ' Set 16
		40,  41   _ ' Set 2 (ASCII 40-47, safe from digits/letters)
	}

	' Authentic 16-step rainbow starting on Red (no Transparent=1 gap)
	' 7=Dark Red, 9=Med Red, 10=Light Red, 11=Dark Yellow, 12=Light Yellow,
	' 4=Light Green, 3=Med Green, 13=Dark Green, 8=Cyan, 6=Light Blue,
	' 5=Dark Blue, 14=Magenta, 16=White, 15=Gray, 2=Black, 7=Dark Red
	Dim As Integer barColors(0 To 15) = { _
		7, 4, 2, 12, 13, 14, 16, 5, 3, 14, 9, 15, 6, 10, 11, 7 _
	}

	Dim As Integer idx, col, botIdx
	For idx = 0 To 7
		XB_CallColor(barSets(idx), barColors(idx * 2), barColors(idx * 2 + 1))
		XB_CallChar(barChars(idx * 2),     "FFFFFFFFFFFFFFFF") ' Solid FG color
		XB_CallChar(barChars(idx * 2 + 1), "0000000000000000") ' Solid BG color
	Next

	' Draw Top Bar (Rows 2-3) and Bottom Bar (Rows 21-22) across all 32 columns (Cols 1..32)
	For idx = 0 To 15
		col = 1 + (idx * 2) ' Columns 1, 3, 5, ..., 31 (each 2 wide -> ends cleanly at Col 32)

		' Top Horizontal Bar: Starts on Dark Red (7) at Col 1
		XB_CallHChar(2, col, barChars(idx), 2)
		XB_CallHChar(3, col, barChars(idx), 2)

		' Bottom Horizontal Bar: Shifted by 8 blocks (starts on Cyan/Blue at Col 1)
		XB_CallHChar(19, col, barChars(idx), 2)
		XB_CallHChar(20, col, barChars(idx), 2)
	Next

	' Draw the 2x2 emblem centered at Rows 4-5, Columns 16-17
	XB_CallHChar(5, 16, 96, 1) : XB_CallHChar(5, 17, 98, 1)
	XB_CallHChar(6, 16, 97, 1) : XB_CallHChar(6, 17, 99, 1)

	' Center each text string within TI's 32-column active display field (cols 3..30)
	Dim As Integer c1 = IIf(Len(titleLine1) >= 32, 3, (32 - Len(titleLine1)) \ 2 - 1)
	Dim As Integer c2 = IIf(Len(titleLine2) >= 32, 3, (32 - Len(titleLine2)) \ 2 - 1)
	Dim As Integer c3 = IIf(Len(subTitle)   >= 32, 3, (32 - Len(subTitle))   \ 2 - 1)
	Dim As Integer c4 = IIf(Len(promptText) >= 32, 3, (32 - Len(promptText)) \ 2 - 1)
	Dim As Integer c5 = IIf(Len(copyLine)   >= 32, 3, (32 - Len(copyLine))   \ 2 - 1 )

	' Authentic TI-99/4A row spacing
	If Len(titleLine1) > 0 Then XB_DisplayAt(9,  c1, titleLine1)
	If Len(titleLine2) > 0 Then XB_DisplayAt(11, c2, titleLine2)
	If Len(subTitle)   > 0 Then XB_DisplayAt(13, c3, subTitle)
	If Len(promptText) > 0 Then XB_DisplayAt(17, c4, promptText)
	If Len(copyLine)   > 0 Then XB_DisplayAt(22, c5, copyLine)

	' Play the authentic TI-99/4A boot-up GROM ready beep (~1397 Hz, 166 ms)
	XB_CallSound(166, 1397, 2)

	If waitForKey Then
		While Len(XB_GetKey()) > 0 : Wend
		While HW.systemRunning
		    If Len(XB_GetKey()) > 0 Then Exit While
		    Sleep 15, 1
		Wend
	ElseIf holdMs > 0 Then
		Sleep holdMs, 1
	End If
End Sub

#include once ".trans_code/xb_converted_declare_subs.bi"
#include once ".trans_code/xb_converted_variables.bi"
#include once ".trans_code/xb_converted_subs.bi"
#include once ".trans_code/xb_converted_data.bi"

Sub InterpreterThread(ByVal param As Any Ptr)
	dim as string my_input(20)
	dim as integer my_counter = 0, feedback_counter = 0, xb_program_counter
	Dim As String allArgs = UCase(Command())
    Dim As Boolean isHeadless = HW.headless OrElse (InStr(allArgs, "--HEADLESS") > 0)
    Dim As Boolean Splash   = NOT isHeadless OrElse (InStr(allArgs, "--SPLASH") > 0)
    Dim As Boolean silentExit = isHeadless OrElse (InStr(allArgs, "--SILENT-EXIT") > 0)
    Dim As Boolean isANSI = (InStr(allArgs, "--ANSI-BASIC") > 0)
    Dim As Boolean ADVStart = (InStr(allArgs, "--ABASIC") > 0)
    Dim As Boolean TIStart = (InStr(allArgs, "--TI-BASIC") > 0)

    HW.ansi_basic = isANSI
    	
	XB_InitText() 
	If TIStart Then
        If Splash Then
            XB_ShowSplashScreen( _
                "GNU LINUX", _
                "PERSONAL COMPUTER", _
                "ABASIC PLUS 64 BIT COMPILER", _
                Chr(55) + "2026  ABASIC PLUS PROJECT", _
                "READY PRESS ANY KEY TO BEGIN", _
                True, _
                1500 _
            )
        End If
        XB_CallGraphics(0)
        XB_CallCharSet()
        For c As Integer = 0 To 14
            XB_CallColor(c, 2, 1)   ' Black text (2) on transparent background (1)
        Next
        XB_CallDelSprite(-1)
        XB_CallScreen(4)
        XB_CallClear()
    ElseIf ADVStart Then
        XB_CallGraphics(2)          ' Switch to 80x24 AFTER CharSet so mode isn't reset
        XB_CallDColor(3)   	     ' White text on dark blue background
        XB_CallClear()
   	elseif NOT isHeadless then
		open Cons for output as #50
		print #50, "Error:  Please enter "; command(0); " [--SPLASH] [--HEADLESS|--SILENT-EXIT] [--ANSI-COMPLIANT] [--TI-BASIC|--ABASIC]"
		print #50, ""
		print #50, "  Display a Retro Start Screen"
		print #50, "    [--SPLASH]      .....  Display a classic-style system power-on splash screen (requires --TI-BASIC)"
		print #50, ""
		print #50, "  Prompting Controls"
		print #50, "    [--HEADLESS]    .....  Use standard I/O instead of the VDP interface"
		print #50, "    [--SILENT-EXIT] .....  Do not show 'Press Any Key to Exit' at end of program (not required with --HEADLESS)"
		print #50, ""
		print #50, "  Compatibility Controls"
		print #50, "    [--ANSI-BASIC]  .....  Ensure full Minimal BASIC ANSI suite compliance"
		print #50, ""
		print #50, "  Select Which BASIC Standard to Run Program Under"
		print #50, ""
		print #50, "    [--TI-BASIC]    .....  Start with standard running green screen in 32x24 Extended BASIC Graphics Mode"
		print #50, "    [--ABASIC]      .....  Start program in Text Mode 2 (80x24 text)"
		print #50, ""
		close #50
		HW.systemRunning = false
	end if
    
#include once ".trans_code/xb_converted_program.bi"

L_PROGRAM_EXIT:

	If not silentExit and HW.systemRunning Then
        XB_Print("")
        XB_Print("PRESS ANY KEY TO EXIT")
        While Len(XB_GetKey()) > 0 : Wend
        While HW.systemRunning
            If Len(XB_GetKey()) > 0 Then Exit While
            Sleep 15, 1
        Wend
	End IF

    MutexLock(HW.mutex)
    HW.systemRunning = False
    MutexUnlock(HW.mutex)
End Sub

