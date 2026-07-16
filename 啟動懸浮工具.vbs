Option Explicit

Dim shell, fso, folderPath, file, scriptPath, command

Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
folderPath = fso.GetParentFolderName(WScript.ScriptFullName)
scriptPath = ""

For Each file In fso.GetFolder(folderPath).Files
    If LCase(fso.GetExtensionName(file.Name)) = "ps1" Then
        scriptPath = file.Path
        Exit For
    End If
Next

If scriptPath = "" Then
    MsgBox "PowerShell script not found.", vbCritical, "Clipboard Tool"
    WScript.Quit 1
End If

command = "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & scriptPath & """"
shell.Run command, 0, False
