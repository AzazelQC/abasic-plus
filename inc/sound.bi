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
#inclib "pulse-simple"

Type pa_sample_spec
	As Long format
	As ULong rate
	As UByte channels
End Type

Extern "C"
	Declare Function pa_simple_new(ByVal server As Const ZString Ptr, ByVal name As Const ZString Ptr, ByVal dir As Long, ByVal dev As Const ZString Ptr, ByVal stream_name As Const ZString Ptr, ByVal ss As Const pa_sample_spec Ptr, ByVal map As Any Ptr, ByVal attr As Any Ptr, ByVal error_code As Long Ptr) As Any Ptr
	Declare Function pa_simple_write(ByVal s As Any Ptr, ByVal data As Const Any Ptr, ByVal bytes As UInteger, ByVal error_code As Long Ptr) As Long
	Declare Function pa_simple_drain(ByVal s As Any Ptr, ByVal error_code As Long Ptr) As Long
	Declare Sub pa_simple_free(ByVal s As Any Ptr)
End Extern

Const PA_STREAM_PLAYBACK = 1
Const PA_SAMPLE_S16LE = 3

Type SoundVoice
	As Double freq
	As Double phase
	As Double amp
End Type

Type SoundChipState
	As Any Ptr pa
	As Any Ptr mutex
	As Any Ptr thread
	As Boolean running
	As Double remainingMs
	As SoundVoice voices(0 To 3)
	As UShort lfsr = &H4000
End Type

Dim Shared SND As SoundChipState

Private Function DbToAmp(ByVal vol As Double) As Double
	If vol >= 30.0 Then Return 0.0
	If vol <= 0.0 Then Return 0.25
	Return 0.25 * (10.0 ^ (-vol / 20.0))
End Function

Private Sub SoundMixerThread(ByVal param As Any Ptr)
	Const SAMPLE_RATE = 22050
	Const CHUNK_SAMPLES = 1102

	Dim As Short buf(0 To CHUNK_SAMPLES - 1)
	Dim As Long errCode = 0

	While SND.running
		MutexLock(SND.mutex)
		If SND.remainingMs > 0.0 Then
			For i As Integer = 0 To CHUNK_SAMPLES - 1
				Dim As Double mix = 0.0
				For v As Integer = 0 To 2
					If SND.voices(v).amp > 0.0 And SND.voices(v).freq > 0.0 Then
						SND.voices(v).phase += SND.voices(v).freq / SAMPLE_RATE
						If SND.voices(v).phase >= 1.0 Then SND.voices(v).phase -= 1.0
						mix += IIf(SND.voices(v).phase < 0.5, SND.voices(v).amp, -SND.voices(v).amp)
					End If
				Next
				If SND.voices(3).amp > 0.0 And SND.voices(3).freq > 0.0 Then
					SND.voices(3).phase += SND.voices(3).freq / SAMPLE_RATE
					If SND.voices(3).phase >= 1.0 Then
						SND.voices(3).phase -= 1.0
						Dim As UShort feedback = ((SND.lfsr And 1) Xor ((SND.lfsr Shr 1) And 1))
						SND.lfsr = (SND.lfsr Shr 1) Or (feedback Shl 14)
					End If
					mix += IIf((SND.lfsr And 1) <> 0, SND.voices(3).amp, -SND.voices(3).amp)
				End If
				buf(i) = Cast(Short, mix * 32000.0)
			Next
			
			SND.remainingMs -= (CHUNK_SAMPLES * 1000.0) / SAMPLE_RATE
		Else
			For i As Integer = 0 To CHUNK_SAMPLES - 1
				buf(i) = 0
			Next
		End If
		MutexUnlock(SND.mutex)

		pa_simple_write(SND.pa, @buf(0), CHUNK_SAMPLES * SizeOf(Short), @errCode)
	Wend

	pa_simple_drain(SND.pa, @errCode)
	pa_simple_free(SND.pa)

End Sub

Sub XB_InitSound()
	if HW.headless then exit sub
	Dim As pa_sample_spec ss
	ss.format = PA_SAMPLE_S16LE
	ss.rate = 22050
	ss.channels = 1

	Dim As Long errCode = 0
	SND.pa = pa_simple_new(0, "TI99-XB", PA_STREAM_PLAYBACK, 0, "TMS9919", @ss, 0, 0, @errCode)
	If SND.pa = 0 Then Exit Sub

	SND.mutex = MutexCreate()
	SND.running = True
	SND.thread = ThreadCreate(@SoundMixerThread)
End Sub

Sub XB_CallSound(ByVal duration As Double, _
	ByVal f1 As Double = 110, ByVal v1 As Double = 30, _
	ByVal f2 As Double = 110, ByVal v2 As Double = 30, _
	ByVal f3 As Double = 110, ByVal v3 As Double = 30, _
	ByVal nf As Double = -1, ByVal nv As Double = 30)
	
	if HW.headless then exit sub
		
	If duration > 0 Then
		While HW.systemRunning
			MutexLock(SND.mutex)
			Dim As Double remTime = SND.remainingMs
			MutexUnlock(SND.mutex)
			If remTime <= 0 Then Exit While
			Sleep 5, 1
		Wend
	End If

	MutexLock(SND.mutex)
	SND.voices(0).freq = Abs(f1) : SND.voices(0).amp = DbToAmp(v1)
	SND.voices(1).freq = Abs(f2) : SND.voices(1).amp = DbToAmp(v2)
	SND.voices(2).freq = Abs(f3) : SND.voices(2).amp = DbToAmp(v3)

	Dim As Integer nCode = Abs(Int(nf))
	
	Select Case nCode
		Case 1, 5: SND.voices(3).freq = 6991.0
		Case 2, 6: SND.voices(3).freq = 3495.0
		Case 3, 7: SND.voices(3).freq = 1747.0
		Case Else: SND.voices(3).freq = f3
	End Select

	SND.voices(3).amp = DbToAmp(nv)
	SND.remainingMs = Abs(duration)
	MutexUnlock(SND.mutex)
End Sub


