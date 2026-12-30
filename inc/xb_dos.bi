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
#include once "dir.bi"
#include once "file.bi"

Const POSIX_F_OK = 0
Const POSIX_X_OK = 1
Const POSIX_W_OK = 2
Const POSIX_R_OK = 4

' ============================================================================
' POSIX TCP Sockets (SKT.host:port and SKT.LISTEN:port)
' ============================================================================
Const AF_INET      = 2
Const SOCK_STREAM  = 1
Const IPPROTO_TCP  = 6
Const SOL_SOCKET   = 1
Const SO_REUSEADDR = 2
'Const F_GETFL      = 3
'Const F_SETFL      = 4
'Const O_NONBLOCK   = &o4000
Const MSG_PEEK     = 2
'Const MSG_DONTWAIT = &H40

Type posix_in_addr
    s_addr As ULong
End Type

Type posix_sockaddr_in
    sin_family As UShort
    sin_port   As UShort
    sin_addr   As posix_in_addr
    sin_zero(0 To 7) As UByte
End Type

Type posix_hostent
    h_name      As ZString Ptr
    h_aliases   As ZString Ptr Ptr
    h_addrtype  As Long
    h_length    As Long
    h_addr_list As ULong Ptr Ptr
End Type

Type XB_FileChannel
    isOpen     As Boolean
    isSocket   As Boolean
    isListener As Boolean
    isFixed    As Boolean
    fbFileNum  As Integer
    recLen     As Integer
    recPos     As Integer
    recBuf     As String
    sockFd     As Long
    mode       As String
End Type

Extern "C"
    Declare Function posix_errno Alias "__errno_location" () As Long Ptr
End Extern

'Const POSIX_F_OK = 0
'Const POSIX_W_OK = 2

Dim Shared As Integer xbLastErr = 0
Dim Shared As Integer xbLPrintChan = 0
Dim Shared As Integer xbErrorTrapActive = 0
Dim Shared As Integer xbLastErrLine = 0
Dim Shared XB_Channels(1 To 255) As XB_FileChannel

Extern "C"
    Declare Function posix_socket Alias "socket" (ByVal domain As Long, ByVal stype As Long, ByVal proto As Long) As Long
    Declare Function posix_connect Alias "connect" (ByVal sockfd As Long, ByVal addr As Any Ptr, ByVal addrlen As ULong) As Long
    Declare Function posix_bind Alias "bind" (ByVal sockfd As Long, ByVal addr As Any Ptr, ByVal addrlen As ULong) As Long
    Declare Function posix_listen Alias "listen" (ByVal sockfd As Long, ByVal backlog As Long) As Long
    Declare Function posix_accept Alias "accept" (ByVal sockfd As Long, ByVal addr As Any Ptr, ByVal addrlen As ULong Ptr) As Long
    Declare Function posix_send Alias "send" (ByVal sockfd As Long, ByVal buf As Const Any Ptr, ByVal length As UInteger, ByVal flags As Long) As Integer
    Declare Function posix_recv Alias "recv" (ByVal sockfd As Long, ByVal buf As Any Ptr, ByVal length As UInteger, ByVal flags As Long) As Integer
    Declare Function posix_setsockopt Alias "setsockopt" (ByVal sockfd As Long, ByVal level As Long, ByVal optname As Long, ByVal optval As Any Ptr, ByVal optlen As ULong) As Long
    Declare Function posix_close Alias "close" (ByVal fd As Long) As Long
    Declare Function posix_htons Alias "htons" (ByVal hostshort As UShort) As UShort
    Declare Function posix_inet_addr Alias "inet_addr" (ByVal cp As Const ZString Ptr) As ULong
    Declare Function posix_gethostbyname Alias "gethostbyname" (ByVal name As Const ZString Ptr) As posix_hostent Ptr
    Declare Function posix_access Alias "access" (ByVal pathname As Const ZString Ptr, ByVal mode As Long) As Long
    Declare Function posix_chmod Alias "chmod" (ByVal pathname As Const ZString Ptr, ByVal mode As ULong) As Long
    Declare Function posix_signal Alias "signal" (ByVal sig As Long, ByVal handler As Sub CDecl (ByVal As Long)) As Any Ptr
    Declare Function posix_alarm Alias "alarm" (ByVal seconds As ULong) As ULong
    Declare Sub posix_exit Alias "_exit" (ByVal status As Long)
    Declare Function posix_fork Alias "fork" () As Long
End Extern

Const SIGINT  = 2
Const SIGALRM = 14
Const SIGTERM = 15

Private Sub OnShutdownTimeout CDecl (ByVal sig As Long)
    exit_(0)
End Sub


Private Function XB_OpenSocket(ByVal spec As String) As Long
    ' Strip "SKT." or "SKT:" prefix
    Dim As String s = Trim(Mid(spec, 5))
    Dim As Integer colonPos = InStr(s, ":")
    If colonPos <= 1 Then Return -1

    Dim As String host = Trim(Left(s, colonPos - 1))
    Dim As UShort port = CUShort(Val(Mid(s, colonPos + 1)))
    If port = 0 Then Return -1

    Dim As Long fd = posix_socket(AF_INET, SOCK_STREAM, IPPROTO_TCP)
    If fd < 0 Then Return -1

    Dim As posix_sockaddr_in sa
    sa.sin_family = AF_INET
    sa.sin_port   = posix_htons(port)

    If UCase(host) = "LISTEN" Or UCase(host) = "SERVER" Then
        posix_close(fd)
        fd = posix_socket(AF_INET, SOCK_STREAM Or 2048, IPPROTO_TCP)
        If fd < 0 Then Return -1
        Dim As Long opt = 1
        posix_setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, @opt, SizeOf(Long))
        sa.sin_addr.s_addr = 0 ' INADDR_ANY
        If posix_bind(fd, @sa, SizeOf(posix_sockaddr_in)) <> 0 Then posix_close(fd) : Return -1
        If posix_listen(fd, 5) <> 0 Then posix_close(fd) : Return -1
        Return fd
    End If

    Dim As ULong ip = posix_inet_addr(StrPtr(host))
    If ip = &HFFFFFFFFUL Then
        Dim As posix_hostent Ptr he = posix_gethostbyname(StrPtr(host))
        If he = 0 OrElse he->h_addr_list = 0 OrElse he->h_addr_list[0] = 0 Then
            posix_close(fd) : Return -1
        End If
        ip = *(he->h_addr_list[0])
    End If
    sa.sin_addr.s_addr = ip

    If posix_connect(fd, @sa, SizeOf(posix_sockaddr_in)) <> 0 Then
        posix_close(fd) : Return -1
    End If
    Return fd
End Function

Dim Shared As Integer xbSockInputMax = 0
Dim Shared As Integer xbSockInputMask = 0

Sub XB_SetSockInput(ByVal maxLen As Integer, ByVal maskAscii As Integer)
    xbSockInputMax = maxLen
    xbSockInputMask = maskAscii
End Sub

Private Function XB_SockReadLine(ByVal fd As Long) As String
    Dim As String res = ""
    Dim As UByte ch = 0, iacCmd = 0, iacOpt = 0
    Dim As String crlf = Chr(13) + Chr(10), bsSeq = Chr(8) + " " + Chr(8)
    While HW.systemRunning
        Dim As Integer n = posix_recv(fd, @ch, 1, 0)
        If n <= 0 Then Exit While
        If ch = 255 Then
            If posix_recv(fd, @iacCmd, 1, 0) <= 0 Then Exit While
            If iacCmd >= 251 AndAlso iacCmd <= 254 Then
                If posix_recv(fd, @iacOpt, 1, 0) <= 0 Then Exit While
            End If
            Continue While
        End If
        If ch = 10 AndAlso Len(res) = 0 Then Continue While
        If ch = 10 Then
            posix_send(fd, StrPtr(crlf), 2, &H4000)
            Exit While
        End If
        If ch = 13 Then
            Dim As UByte peekCh = 0
            If posix_recv(fd, @peekCh, 1, MSG_PEEK Or MSG_DONTWAIT) = 1 Then
                If peekCh = 10 OrElse peekCh = 0 Then posix_recv(fd, @peekCh, 1, 0)
            End If
            posix_send(fd, StrPtr(crlf), 2, &H4000)
            Exit While
        End If
        If ch = 8 OrElse ch = 127 Then
            If Len(res) > 0 Then
                res = Left(res, Len(res) - 1)
                posix_send(fd, StrPtr(bsSeq), 3, &H4000)
            End If
        ElseIf ch >= 32 Then
            If xbSockInputMax <= 0 OrElse Len(res) < xbSockInputMax Then
                res += Chr(ch)
                Dim As String echoCh = Chr(IIf(xbSockInputMask > 0, xbSockInputMask, ch))
                posix_send(fd, StrPtr(echoCh), 1, &H4000)
            End If
        End If
    Wend
    Return res
End Function




' TI Extended BASIC CALL ERR(code, type, severity, line)
Sub XB_CallErr(ByRef errCode As Double, ByRef errType As Double, ByRef errSev As Double, ByRef errLine As Double)
    errCode = xbLastErr
    errType = IIf(xbLastErr > 0, 1, 0)
    errSev  = IIf(xbLastErr > 0, 8, 0)
    errLine = xbLastErrLine
    xbLastErr = 0
End Sub

Function XB_Uname() As String
    Dim As Integer ff = FreeFile
    Dim As String outLine = ""

    If Open Pipe("/usr/bin/uname -a" For Input As #ff) = 0 Then
        If Not Eof(ff) Then
            Line Input #ff, outLine
        End If
        Close #ff
    End If

    Return Trim(outLine)
End Function

Function xb_err() As String
    Return Trim(Str(xbLastErr))
End Function

Function XB_SwapDotsAndSlashes(ByVal s As String) As String
    Dim As String res = s
    For i As Integer = 1 To Len(res)
        Dim As String ch = Mid(res, i, 1)
        If ch = "." Then Mid(res, i, 1) = "/"
        If ch = "/" Then Mid(res, i, 1) = "."
    Next i
    Return res
End Function

Function XB_ResolveLinuxCase(ByVal linuxPath As String) As String
    If posix_access(StrPtr(linuxPath), POSIX_F_OK) = 0 Then Return linuxPath
    If Left(linuxPath, 1) <> "/" Then Return linuxPath

    Dim As String curPath = "/"
    Dim As Integer p = 2, slashPos
    While p <= Len(linuxPath)
        slashPos = InStr(p, linuxPath, "/")
        Dim As String part = IIf(slashPos > 0, Mid(linuxPath, p, slashPos - p), Mid(linuxPath, p))
        If Len(part) > 0 Then
            Dim As String exact = IIf(curPath = "/", "/" + part, curPath + "/" + part)
            If posix_access(StrPtr(exact), POSIX_F_OK) = 0 Then
                curPath = exact
            Else
                Dim As String spec = IIf(curPath = "/", "/*", curPath + "/*")
                Dim As Integer attr = 0
                Dim As String entry = Dir(spec, fbNormal Or fbDirectory Or fbReadOnly, attr)
                Dim As String matched = part
                While Len(entry) > 0
                    If UCase(entry) = UCase(part) Then matched = entry : Exit While
                    entry = Dir(attr)
                Wend
                curPath = IIf(curPath = "/", "/" + matched, curPath + "/" + matched)
            End If
        End If
        If slashPos = 0 Then Exit While
        p = slashPos + 1
    Wend
    Return curPath
End Function

Function XB_ToLinuxPath(ByVal rawPath As String) As String
    Dim As String p = Trim(rawPath)
    If Len(p) = 0 Then Return CurDir
    If p = ".." Or p = "../" Then Return ".."
    If Left(p, 1) = "/" Then Return p

    Dim As String u = UCase(p), baseDir = "", rest = ""
    Dim As Boolean hasDev = True

    If u = "HDS" Or Left(u, 4) = "HDS." Then
        baseDir = CurDir : rest = Mid(p, 5)
    ElseIf u = "HDS1" Or Left(u, 5) = "HDS1." Then
        baseDir = CurDir : rest = Mid(p, 6)
    ElseIf u = "DSK1" Or Left(u, 5) = "DSK1." Then
        baseDir = "/mnt/dsk1" : rest = Mid(p, 6)
    ElseIf u = "DSK2" Or Left(u, 5) = "DSK2." Then
        baseDir = "/mnt/dsk2" : rest = Mid(p, 6)
    Else
        rest = p : hasDev = False
    End If

    If Right(rest, 1) = "." Then rest = Left(rest, Len(rest) - 1)
    Dim As String swapped = XB_SwapDotsAndSlashes(rest)

    Dim As String fullPath
    If Not hasDev Then
        fullPath = IIf(Left(swapped, 1) = "/", swapped, CurDir + "/" + swapped)
    ElseIf Len(swapped) = 0 Then
        fullPath = IIf(baseDir = "", "/", baseDir)
    Else
        fullPath = baseDir + "/" + swapped
    End If

    Return XB_ResolveLinuxCase(fullPath)
End Function

Function XB_IsDirectory(ByVal linuxPath As String) As Boolean
    If linuxPath = "/" Then Return True
    Dim As String p = IIf(Right(linuxPath, 1) = "/", Left(linuxPath, Len(linuxPath) - 1), linuxPath)
    Dim As Integer attr = 0
    Dim As String found = Dir(p, fbDirectory, attr)
    Return (Len(found) > 0 AndAlso ((attr And fbDirectory) <> 0))
End Function

Function XB_IsProtected(ByVal linuxPath As String) As Boolean
    If posix_access(StrPtr(linuxPath), POSIX_F_OK) <> 0 Then Return False
    Return (posix_access(StrPtr(linuxPath), POSIX_W_OK) <> 0)
End Function

Sub XB_CallDir Overload (ByVal tiPath As String = "")
    Dim As String target = XB_ToLinuxPath(tiPath)
    If Not XB_IsDirectory(target) Then
        xbLastErr = 7
        XB_Print("DIR ERROR: NOT FOUND")
        Exit Sub
    End If

    Dim As String spec = IIf(Right(target, 1) = "/", target + "*", target + "/*")
    Dim As Integer outAttr = 0
    Dim As String entry = Dir(spec, fbNormal Or fbDirectory Or fbReadOnly, outAttr)

    XB_Print("DIR: " + XB_SwapDotsAndSlashes(target))
    While Len(entry) > 0
        If entry <> "." And entry <> ".." Then
            Dim As String fullP = IIf(Right(target, 1) = "/", target + entry, target + "/" + entry)
            Dim As String tag = IIf((outAttr And fbDirectory) <> 0, " <DIR>", "")
            If XB_IsProtected(fullP) Then tag += " [P]"
            XB_Print(XB_SwapDotsAndSlashes(entry) + tag)
        End If
        entry = Dir(outAttr)
    Wend
    xbLastErr = 0
End Sub

Sub XB_CallProtect(ByVal tiPath As String, ByVal protFlag As Integer)
    Dim As String target = XB_ToLinuxPath(tiPath)
    Dim As ULong mode = IIf(protFlag <> 0, &o444, &o644)
    xbLastErr = IIf(posix_chmod(StrPtr(target), mode) = 0, 0, 1)
End Sub

Sub XB_CallChdir(ByVal tiPath As String)
    xbLastErr = IIf(ChDir(XB_ToLinuxPath(tiPath)) = 0, 0, 7)
End Sub

Sub XB_CallMkdir(ByVal tiPath As String)
    xbLastErr = IIf(MkDir(XB_ToLinuxPath(tiPath)) = 0, 0, 7)
End Sub

Sub XB_CallRmdir(ByVal tiPath As String)
    Dim As String target = XB_ToLinuxPath(tiPath)
    If XB_IsProtected(target) Then xbLastErr = 1 : Exit Sub
    xbLastErr = IIf(RmDir(target) = 0, 0, 7)
End Sub

Sub XB_CallCopy(ByVal srcTi As String, ByVal dstTi As String)
    Dim As String d = XB_ToLinuxPath(dstTi)
    If XB_IsProtected(d) Then xbLastErr = 1 : Exit Sub
    xbLastErr = IIf(FileCopy(XB_ToLinuxPath(srcTi), d) = 0, 0, 7)
End Sub

Sub XB_CallRename(ByVal oldTi As String, ByVal newTi As String)
    Dim As String o = XB_ToLinuxPath(oldTi), n = XB_ToLinuxPath(newTi)
    If XB_IsProtected(o) Or XB_IsProtected(n) Then xbLastErr = 1 : Exit Sub
    xbLastErr = IIf(Name(o, n) = 0, 0, 7)
End Sub

Sub XB_Delete(ByVal tiPath As String)
    Dim As String target = XB_ToLinuxPath(tiPath)
    If XB_IsProtected(target) Then xbLastErr = 1 : Exit Sub
    xbLastErr = IIf(Kill(target) = 0, 0, 7)
End Sub

Sub XB_Open(ByVal chNum As Integer, ByVal tiSpec As String, ByVal flagsStr As String = "")
    If chNum < 1 Or chNum > 255 Then xbLastErr = 2 : Exit Sub
    If XB_Channels(chNum).isOpen Then xbLastErr = 3 : Exit Sub

    Dim As String cleanSpec = Trim(tiSpec)
    If UCase(Left(cleanSpec, 4)) = "SKT." Or UCase(Left(cleanSpec, 4)) = "SKT:" Then
        Dim As Long sfd = XB_OpenSocket(cleanSpec)
        If sfd < 0 Then xbLastErr = 7 : Exit Sub
        XB_Channels(chNum).isOpen     = True
        XB_Channels(chNum).isSocket   = True
        XB_Channels(chNum).isListener = (UCase(Left(Mid(cleanSpec, 5), 6)) = "LISTEN")
        XB_Channels(chNum).sockFd     = sfd
        XB_Channels(chNum).mode       = "SOCKET"
        xbLastErr = 0
        Exit Sub
    End If

    Dim As String uFlags = UCase(flagsStr), mode = "UPDATE"
    If InStr(uFlags, "INPUT")  > 0 Then mode = "INPUT"
    If InStr(uFlags, "OUTPUT") > 0 Then mode = "OUTPUT"
    If InStr(uFlags, "APPEND") > 0 Then mode = "APPEND"

    Dim As String target = XB_ToLinuxPath(cleanSpec)
    If cbool(mode = "OUTPUT" OrElse mode = "APPEND" OrElse mode = "UPDATE") AndAlso XB_IsProtected(target) Then
        xbLastErr = 1 : Exit Sub
    End If

    Dim As Integer fbNum = FreeFile, res = -1
    Select Case mode
        Case "INPUT"  : res = Open(target For Input As #fbNum)
        Case "OUTPUT" : res = Open(target For Output As #fbNum)
        Case "APPEND" : res = Open(target For Append As #fbNum)
        Case Else     : res = Open(target For Binary As #fbNum)
    End Select


    If res <> 0 Then xbLastErr = 7 : Exit Sub
    XB_Channels(chNum).isOpen     = True
    XB_Channels(chNum).isSocket   = False
    XB_Channels(chNum).isListener = False
    Dim As Integer parsedRecLen = 0
    For fi As Integer = 1 To Len(uFlags)
        Dim As Integer ac = Asc(Mid(uFlags, fi, 1))
        If ac >= 48 AndAlso ac <= 57 Then
            parsedRecLen = Val(Mid(uFlags, fi))
            Exit For
        End If
    Next fi
    XB_Channels(chNum).isFixed    = (InStr(uFlags, "FIXED") > 0 OrElse InStr(uFlags, "RELATIVE") > 0)
    XB_Channels(chNum).recLen     = IIf(parsedRecLen > 0, parsedRecLen, IIf(XB_Channels(chNum).isFixed, 80, 256))
    XB_Channels(chNum).recPos     = 0
    XB_Channels(chNum).recBuf     = ""
    XB_Channels(chNum).fbFileNum  = fbNum
    XB_Channels(chNum).mode       = mode
    xbLastErr = 0
End Sub

Sub XB_LoadFixedRec(ByVal chNum As Integer)
    Dim As Integer rlen = IIf(XB_Channels(chNum).recLen > 0, XB_Channels(chNum).recLen, 80)
    Dim As Integer fbNum = XB_Channels(chNum).fbFileNum
    Dim As LongInt fsize = Lof(fbNum)
    Dim As LongInt curPos = Seek(fbNum) - 1
    If curPos < 0 Then curPos = 0
    Dim As LongInt avail = fsize - curPos
    If avail <= 0 Then
        XB_Channels(chNum).recBuf = ""
        XB_Channels(chNum).recPos = 1
        Exit Sub
    End If
    Dim As Integer toRead = IIf(avail < rlen, CInt(avail), rlen)
    Dim As String buf = Space(toRead)
    Get #fbNum, , buf
    XB_Channels(chNum).recBuf = buf
    XB_Channels(chNum).recPos = 1
End Sub

Function XB_NextFixedField(ByVal chNum As Integer) As String
    If XB_Channels(chNum).recPos <= 0 Then
        XB_LoadFixedRec(chNum)
    End If
    Dim As String buf = XB_Channels(chNum).recBuf
    Dim As Integer p = XB_Channels(chNum).recPos
    Dim As Integer blen = Len(buf)
    If p > blen Then Return ""

    ' Strip CR/LF at end of record buffer if present
    While blen > 0 AndAlso (Asc(buf, blen) = 10 OrElse Asc(buf, blen) = 13)
        blen -= 1
    Wend
    If p > blen Then
        XB_Channels(chNum).recPos = blen + 1
        Return ""
    End If

    ' Check if record uses explicit comma delimiters
    Dim As Integer commaPos = InStr(p, Left(buf, blen), ",")
    If commaPos > 0 Then
        Dim As String fld = Trim(Mid(buf, p, commaPos - p))
        XB_Channels(chNum).recPos = commaPos + 1
        Return fld
    End If

    ' Otherwise parse TI BASIC 14-column print-zone / multi-space padded field
    Dim As Integer startP = p
    While startP <= blen AndAlso Asc(buf, startP) = 32
        startP += 1
    Wend
    If startP > blen Then
        XB_Channels(chNum).recPos = blen + 1
        Return ""
    End If

    ' Advance across single-space words until 2+ consecutive spaces or 14-col zone boundary
    Dim As Integer zoneEnd = (((startP - 1) \ 14) + 1) * 14
    Dim As Integer endP = startP
    While endP <= blen
        If Asc(buf, endP) = 32 Then
            ' Two consecutive spaces always terminate a padded field
            If endP + 1 <= blen AndAlso Asc(buf, endP + 1) = 32 Then Exit While
            ' Reaching or passing the 14-column comma zone with a space terminates the field
            If endP >= zoneEnd Then Exit While
        End If
        endP += 1
    Wend

    Dim As String fld = RTrim(Mid(buf, startP, endP - startP))
    ' Advance recPos past trailing pad spaces to the next field
    While endP <= blen AndAlso Asc(buf, endP) = 32
        endP += 1
    Wend
    XB_Channels(chNum).recPos = endP
    Return fld
End Function

Sub XB_SeekRec(ByVal chNum As Integer, ByVal recNum As Integer)
    If chNum < 1 Or chNum > 255 Then Exit Sub
    If (Not XB_Channels(chNum).isOpen) Or XB_Channels(chNum).isSocket Then Exit Sub
    Dim As Integer rlen = IIf(XB_Channels(chNum).recLen > 0, XB_Channels(chNum).recLen, 256)
    Seek #XB_Channels(chNum).fbFileNum, (CLngInt(recNum) * rlen) + 1
    If XB_Channels(chNum).isFixed Then
        XB_LoadFixedRec(chNum)
    End If
End Sub

Sub XB_Close(ByVal chNum As Integer)
    If cbool(chNum < 1 Or chNum > 255) Or (Not XB_Channels(chNum).isOpen) Then Exit Sub
    If XB_Channels(chNum).isSocket Then
        posix_close(XB_Channels(chNum).sockFd)
        XB_Channels(chNum).isSocket = False
        XB_Channels(chNum).isListener = False
    Else
        Close #XB_Channels(chNum).fbFileNum
    End If
    XB_Channels(chNum).isOpen = False
End Sub

Function XB_Eof(ByVal chNum As Integer) As Double
    If cbool(chNum < 1 Or chNum > 255) Or (Not XB_Channels(chNum).isOpen) Then Return 1
    If XB_Channels(chNum).isSocket Then
        Dim As UByte peekByte = 0
        Dim As Integer r = posix_recv(XB_Channels(chNum).sockFd, @peekByte, 1, MSG_PEEK Or MSG_DONTWAIT)
        If r = 0 Then Return 1 ' Peer closed connection
        Return 0
    End If
    Return IIf(Eof(XB_Channels(chNum).fbFileNum), 1, 0)
End Function

Sub XB_LInputFile(ByVal chNum As Integer, ByRef outStr As String)
    If cbool(chNum < 1 Or chNum > 255) Or (Not XB_Channels(chNum).isOpen) Then xbLastErr = 4 : Exit Sub
    If XB_Channels(chNum).isSocket Then
        outStr = XB_SockReadLine(XB_Channels(chNum).sockFd)
    Else
        Line Input #XB_Channels(chNum).fbFileNum, outStr
    End If
End Sub

Sub XB_InputFileStr(ByVal chNum As Integer, ByRef outStr As String)
    If cbool(chNum < 1 Or chNum > 255) Or (Not XB_Channels(chNum).isOpen) Then xbLastErr = 4 : Exit Sub
    If XB_Channels(chNum).isSocket Then
        outStr = XB_SockReadLine(XB_Channels(chNum).sockFd)
    ElseIf XB_Channels(chNum).isFixed Then
        outStr = XB_NextFixedField(chNum)
    Else
        Input #XB_Channels(chNum).fbFileNum, outStr
    End If
End Sub

Sub XB_InputFileNum(ByVal chNum As Integer, ByRef outNum As Double)
    If cbool(chNum < 1 Or chNum > 255) Or (Not XB_Channels(chNum).isOpen) Then xbLastErr = 4 : Exit Sub
    If XB_Channels(chNum).isSocket Then
        outNum = Val(XB_SockReadLine(XB_Channels(chNum).sockFd))
    ElseIf XB_Channels(chNum).isFixed Then
        outNum = Val(XB_NextFixedField(chNum))
    Else
        Input #XB_Channels(chNum).fbFileNum, outNum
    End If
End Sub

Sub XB_PrintFile(ByVal chNum As Integer, ByVal text As String, ByVal newLine As Boolean = True)
    If cbool(chNum < 1 Or chNum > 255) Or (Not XB_Channels(chNum).isOpen) Then xbLastErr = 4 : Exit Sub
    If XB_Channels(chNum).isSocket Then
#IfDef __FB_VERSION__
        Dim As String raw = text
        Dim As Boolean isTelnetCmd = (Len(raw) >= 3 AndAlso Asc(raw, 1) = 255 AndAlso (Asc(raw, 2) >= 250 AndAlso Asc(raw, 2) <= 254))
        If Not isTelnetCmd AndAlso InStr(raw, Chr(255)) > 0 Then
            Dim As String esc = ""
            For idx As Integer = 1 To Len(raw)
                Dim As UByte b = Asc(raw, idx)
                esc += Chr(b)
                If b = 255 Then esc += Chr(255)
            Next idx
            raw = esc
        End If
        Dim As String payload = IIf(newLine, raw + !"\r\n", raw)
        Dim As Integer total = Len(payload), sent = 0
        While sent < total
            Dim As Integer rc = posix_send(XB_Channels(chNum).sockFd, Cast(Any Ptr, StrPtr(payload)) + sent, total - sent, &H4000)
            If rc <= 0 Then xbLastErr = 7 : Exit While
            sent += rc
        Wend
#Else
        Dim As String payload = IIf(newLine, text + !"\r\n", text)
        If Len(payload) > 0 Then
            If posix_send(XB_Channels(chNum).sockFd, StrPtr(payload), Len(payload), 0) < 0 Then xbLastErr = 7
        End If
#EndIf
    ElseIf XB_Channels(chNum).isFixed Then
        Dim As Integer rlen = IIf(XB_Channels(chNum).recLen > 0, XB_Channels(chNum).recLen, 80)
        Dim As String recOut = Left(text + Space(rlen), rlen)
        Put #XB_Channels(chNum).fbFileNum, , recOut
        XB_Channels(chNum).recBuf = recOut
        XB_Channels(chNum).recPos = 1
    Else
        If newLine Then
            Print #XB_Channels(chNum).fbFileNum, text
        Else
            Print #XB_Channels(chNum).fbFileNum, text;
        End If
    End If
End Sub

#IfDef __FB_VERSION__
Sub XB_SendTextFile(ByVal chNum As Integer, ByVal tiPath As String, ByVal isLocal As Integer)
    Dim As String hostPath = XB_ToLinuxPath(tiPath)
    Dim As FILE Ptr fp = fopen(StrPtr(hostPath), "rb")
    If fp = 0 Then xbLastErr = 7 : Exit Sub
    Dim As String outBuf = ""
    Dim As Integer ch = fgetc(fp)
    While ch <> -1
        If ch = 26 Then Exit While
        If ch = 10 Then
            If isLocal <> 0 Then outBuf += Chr(10) Else outBuf += !"\r\n"
        ElseIf ch <> 13 Then
            outBuf += Chr(ch)
        End If
        If Len(outBuf) >= 1024 Then
            If isLocal <> 0 Then
                XB_Print(outBuf, False)
            Else
                XB_PrintFile(chNum, outBuf, False)
            End If
            outBuf = ""
        End If
        ch = fgetc(fp)
    Wend
    fclose(fp)
    If Len(outBuf) > 0 Then
        If isLocal <> 0 Then
            XB_Print(outBuf, False)
        Else
            XB_PrintFile(chNum, outBuf, False)
        End If
    End If
End Sub
#EndIf


' Accept an incoming TCP connection from listener channel listenCh onto clientCh
Sub XB_CallAccept(ByVal listenCh As Integer, ByVal clientCh As Integer)
    If listenCh < 1 Or listenCh > 255 Or clientCh < 1 Or clientCh > 255 Then xbLastErr = 2 : Exit Sub
    If (Not XB_Channels(listenCh).isOpen) Or (Not XB_Channels(listenCh).isListener) Then xbLastErr = 4 : Exit Sub
    If XB_Channels(clientCh).isOpen Then xbLastErr = 3 : Exit Sub

    Dim As Long cfd = posix_accept(XB_Channels(listenCh).sockFd, 0, 0)
    If cfd < 0 Then
        If *posix_errno() = 11 Then Sleep 20, 1
        xbLastErr = 7
        Exit Sub
    End If

    XB_Channels(clientCh).isOpen     = True
    XB_Channels(clientCh).isSocket   = True
    XB_Channels(clientCh).isListener = False
    XB_Channels(clientCh).sockFd     = cfd
    XB_Channels(clientCh).mode       = "SOCKET"
    xbLastErr = 0
End Sub

Sub XB_LPrint(ByVal text As String, ByVal newLine As Boolean = True)
    If xbLPrintChan = 0 Then
        xbLPrintChan = FreeFile
        If Open("lprint.out" For Append As #xbLPrintChan) <> 0 Then
            xbLPrintChan = 0
            xbLastErr = 7
            Exit Sub
        End If
    End If

    If newLine Then
        Print #xbLPrintChan, text
    Else
        Print #xbLPrintChan, text;
    End If
    xbLastErr = 0
End Sub

' Returns: 1 = byte read into outByte, 0 = non-blocking empty (EAGAIN), -1 = EOF/closed/not open
Function XB_ReadChannelByte(ByVal ch As Integer, ByRef outByte As UByte) As Integer
    If cbool(ch < 1 OrElse ch > 255) OrElse cbool(Not XB_Channels(ch).isOpen) Then Return -1

    ' Case A: TCP/IP Socket (normalize DEL 127 -> BS 8)
    If XB_Channels(ch).isSocket Then
        Dim As Integer n = posix_recv(XB_Channels(ch).sockFd, @outByte, 1, MSG_DONTWAIT)
        If n < 0 AndAlso *posix_errno() = 11 Then
            Sleep 2, 1
            n = posix_recv(XB_Channels(ch).sockFd, @outByte, 1, MSG_DONTWAIT)
        End If
        If n = 1 Then
            #IfDef __FB_VERSION__
            If outByte = 255 Then
                Dim As UByte iacCmd = 0, iacOpt = 0
                If posix_recv(XB_Channels(ch).sockFd, @iacCmd, 1, 0) = 1 Then
                    If iacCmd >= 251 AndAlso iacCmd <= 254 Then
                        posix_recv(XB_Channels(ch).sockFd, @iacOpt, 1, 0)
                    End If
                End If
                Return 0
            End If
            #EndIf
            If outByte = 127 Then outByte = 8
            Return 1
        ElseIf n = 0 Then
            Return -1
        Else
            Dim As Long e = *posix_errno()
            If e = 11 Then Return 0 ' EAGAIN / EWOULDBLOCK on Linux
            Return -1
        End If
    End If


    ' Case B: Disk File (opened For Binary Access Read / Binary -> raw 0..255)
    If Loc(XB_Channels(ch).fbFileNum) >= Lof(XB_Channels(ch).fbFileNum) Then
        Return -1
    End If
    Get #XB_Channels(ch).fbFileNum, , outByte
    Return 1
End Function

Function XB_IsChannelOpen(ByVal ch As Integer) As Boolean
    If ch < 1 OrElse ch > 255 Then Return False
    Return XB_Channels(ch).isOpen
End Function

Function XB_Fork() As Long
    Dim As Long pid = posix_fork()
    If pid = 0 Then
        HW.headless = True
        HW.mutex = MutexCreate()
    End If
    Return pid
End Function
