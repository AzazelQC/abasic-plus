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

#Pragma once
#Include Once "crt/unistd.bi"
#include once "crt/stdio.bi"
#inclib "espeak-ng"

Extern "C"
	Declare Function espeak_Initialize(ByVal output As Long, ByVal buflength As Long, ByVal path As Const ZString Ptr, ByVal options As Long) As Long
	Declare Function espeak_SetVoiceByName(ByVal name As Const ZString Ptr) As Long
	Declare Function espeak_SetParameter(ByVal parameter As Long, ByVal value As Long, ByVal relative As Long) As Long
	Declare Function espeak_Synth(ByVal text As Const Any Ptr, ByVal size As UInteger, ByVal position As ULong, ByVal position_type As Long, ByVal end_position As ULong, ByVal flags As ULong, ByVal unique_identifier As ULong Ptr, ByVal user_data As Any Ptr) As Long
	Declare Function espeak_IsPlaying() As Long
	Declare Function espeak_Cancel() As Long
	Declare Function espeak_Terminate() As Long
End Extern

' Constants from espeak-ng/speak_lib.h
Const AUDIO_OUTPUT_PLAYBACK = 0
Const espeakRATE = 1
Const espeakPITCH = 3
Const espeakCAPITALS = 5
Const espeakCHARS_UTF8 = 1

Dim Shared As Boolean speechReady = False

Sub XB_InitSpeech()
	if HW.headless then exit sub
	
	If speechReady Then Exit Sub
	
	' Initialize asynchronous background playback
	If espeak_Initialize(AUDIO_OUTPUT_PLAYBACK, 500, 0, 0) > 0 Then
		espeak_SetVoiceByName("en-us+m3")
		espeak_SetParameter(espeakPITCH, 32, 0)
		espeak_SetParameter(espeakRATE, 140, 0)
		espeak_SetParameter(espeakCAPITALS, 5, 0)
		speechReady = True
	End If
End Sub

' Update XB_CallSpeech in speech.bi:
Sub XB_CallSpeech(ByVal sayit As String)
	if HW.headless then exit sub
    Static As String lastPhrase 
    Static As Double lastTime   = 0.0

    If Not speechReady Then XB_InitSpeech()
    If Not speechReady Then Exit Sub

    Dim As String clean = ""
    For i As Integer = 1 To Len(sayit)
        Dim As String ch = Mid(sayit, i, 1)
        If ch <> "#" And ch <> ";" And ch <> "`" Then clean += ch
    Next
    If Len(clean) = 0 Then Exit Sub

    ' Prevent tight native-speed BASIC loops from queuing hundreds of duplicate utterances
    If espeak_IsPlaying() <> 0 AndAlso clean = lastPhrase AndAlso (Timer - lastTime) < 1.5 Then
        Exit Sub
    End If

    lastPhrase = clean
    lastTime   = Timer

    ' Non-blocking call: queues speech into espeak-ng's internal audio thread and returns immediately
    espeak_Synth(StrPtr(clean), Len(clean) + 1, 0, 0, 0, espeakCHARS_UTF8, 0, 0)
End Sub

Sub XB_CallSay(ByRef phrase As String)
	if HW.headless then exit sub
    XB_CallSpeech(phrase)
End Sub


