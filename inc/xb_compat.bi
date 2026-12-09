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

Const PI As Double = 3.14159265358979323846264338327950288

' ============================================================================
' Non-String XBasic Compatibility Wrappers for FreeBASIC
' ============================================================================

' --- Case-Insensitive & Reverse String Search ---
' INSTRI(src, match) and INSTRI(src, match, start_pos)
function INSTRI overload (byref src as const string, byref match as const string) as integer
    return instr(lcase(src), lcase(match))
end function

function INSTRI overload (byref src as const string, byref match as const string, byval start_pos as integer) as integer
    if start_pos < 1 then start_pos = 1
    return instr(start_pos, lcase(src), lcase(match))
end function

' RINSTR(src, match) and RINSTR(src, match, start_pos)
' Note: FreeBASIC's InStrRev has parameter order (src, match, [start])
function RINSTR overload (byref src as const string, byref match as const string) as integer
    return instrrev(src, match)
end function

function RINSTR overload (byref src as const string, byref match as const string, byval start_pos as integer) as integer
    return instrrev(src, match, start_pos)
end function

' RINSTRI(src, match) and RINSTRI(src, match, start_pos)
function RINSTRI overload (byref src as const string, byref match as const string) as integer
    return instrrev(lcase(src), lcase(match))
end function

function RINSTRI overload (byref src as const string, byref match as const string, byval start_pos as integer) as integer
    return instrrev(lcase(src), lcase(match), start_pos)
end function

' --- XBasic Type-Conversion & Casting Intrinsics ---
' FreeBASIC uses CBYTE, CUBYTE, CSHORT, CUSHORT, CLNG, CULNG, CLNGINT, CULNGINT, CSNG, CDBL
'#define SBYTE(x)   cbyte(x)
'#define UBYTE(x)   cubyte(x)
'#define SSHORT(x)  cshort(x)
'#define USHORT(x)  cushort(x)
'#define SLONG(x)   clng(x)
'#define ULONG(x)   culng(x)
'#define XLONG(x)   clng(x)      ' 32-bit signed integer on 32-bit XB targets
'#define GIANT(x)   clngint(x)   ' 64-bit signed integer in XBasic
'#define SINGLE(x)  csng(x)
'#define DOUBLE(x)  cdbl(x)

' --- XBasic Bitwise & Utility Intrinsics ---
' ROTL / ROTR (32-bit bitwise rotation)
function ROTL(byval value as ulong, byval shift as integer) as ulong
    shift = shift and 31
    return (value shl shift) or (value shr (32 - shift))
end function

function ROTR(byval value as ulong, byval shift as integer) as ulong
    shift = shift and 31
    return (value shr shift) or (value shl (32 - shift))
end function

' xb_compat.bi - XBasic String & Intrinsic Compatibility Wrappers for FreeBASIC

' --- Whitespace / Trimming Differences ---
' XBasic TRIM$, LTRIM$, RTRIM$ strip both spaces (32) and tabs (9)
function xb_trim(byref s as const string) as string
    return trim(s, any !" \t")
end function

function xb_ltrim(byref s as const string) as string
    return ltrim(s, any !" \t")
end function

function xb_rtrim(byref s as const string) as string
    return rtrim(s, any !" \t")
end function

' --- Clipping Functions ---
' LCLIP$(s, n): Removes n characters from the left end of s
function LCLIP(byref s as const string, byval n as integer) as string
    if n <= 0 then return s
    if n >= len(s) then return ""
    return mid(s, n + 1)
end function

' RCLIP$(s, n): Removes n characters from the right end of s
function RCLIP(byref s as const string, byval n as integer) as string
    if n <= 0 then return s
    if n >= len(s) then return ""
    return left(s, len(s) - n)
end function

' --- Justification & Padding ---
' LJUST$(s, width): Left-justifies string in a field of spaces of given width
function LJUST(byref s as const string, byval width_len as integer) as string
    if width_len <= 0 then return ""
    if len(s) >= width_len then return left(s, width_len)
    return s + space(width_len - len(s))
end function

' RJUST$(s, width): Right-justifies string in a field of spaces of given width
function RJUST(byref s as const string, byval width_len as integer) as string
    if width_len <= 0 then return ""
    if len(s) >= width_len then return right(s, width_len)
    return space(width_len - len(s)) + s
end function

' --- String Creation & Manipulation ---

' STUFF$(s, pos, len, insert_str): Replaces len chars at pos in s with insert_str
function STUFF(byref s as const string, byval start_pos as integer, byval del_len as integer, byref ins as const string) as string
    if start_pos < 1 then start_pos = 1
    if del_len < 0 then del_len = 0
    return left(s, start_pos - 1) + ins + mid(s, start_pos + del_len)
end function

' INC$(s) / DEC$(s): Increments or decrements the ASCII value of the last character
function INC(byref s as const string) as string
    if len(s) = 0 then return ""
    dim as string res = s
    res[len(res) - 1] = res[len(res) - 1] + 1
    return res
end function

function DEC(byref s as const string) as string
    if len(s) = 0 then return ""
    dim as string res = s
    res[len(res) - 1] = res[len(res) - 1] - 1
    return res
end function

' --- Formatting & I/O ---
' OCTO$(n): Returns octal string prefixed with "0o" (XBasic specific)
function OCTO(byval n as ulongint) as string
    return "0o" + oct(n)
end function

' INLINE$(prompt): Prints prompt without newline and reads a line from stdin
function INLINE(byref prompt as const string = "") as string
    dim as string res
    print prompt;
    line input "", res
    return res
end function

' VERSION$(): Placeholder returning version string (override if VERSION statement is parsed)
function VERSION() as string
    return "0.0000"
end function

Function MAX(ByVal a As Double, ByVal b As Double) As Double
    Return IIf(a > b, a, b)
End Function

Function MIN(ByVal a As Double, ByVal b As Double) As Double
    Return IIf(a < b, a, b)
End Function

'Operator + (ByRef lhs As Const String, ByVal rhs As Double) As String
'    Return lhs + Str(rhs)
'End Operator

'Operator + (ByVal lhs As Double, ByRef rhs As Const String) As String
'    Return Str(lhs) + rhs
'End Operator

Function XB_Str Overload (ByRef s As Const String) As String
    Return s
End Function

Function XB_Str Overload (ByVal n As Double) As String
    If n >= 0 Then Return " " + Trim(Str(n)) + " "
    Return Trim(Str(n)) + " "
End Function

Function XB_Str Overload (ByVal n As Integer) As String
    If n >= 0 Then Return " " + Trim(Str(n)) + " "
    Return Trim(Str(n)) + " "
End Function






