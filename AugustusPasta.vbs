Option Explicit

Dim fso, sh, root, ps1, cmd

Set fso = CreateObject("Scripting.FileSystemObject")
Set sh = CreateObject("WScript.Shell")

root = fso.GetParentFolderName(WScript.ScriptFullName)
ps1 = root & "\AugustusPasta.ps1"

If Not fso.FileExists(ps1) Then
    MsgBox "AugustusPasta.ps1 was not found:" & vbCrLf & ps1, 16, "Augustus Pasta"
    WScript.Quit 1
End If

sh.CurrentDirectory = root
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & ps1 & """"
sh.Run cmd, 0, False
