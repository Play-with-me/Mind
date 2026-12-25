Set fso = CreateObject("Scripting.FileSystemObject")
Set shell = CreateObject("WScript.Shell")

projectDir = fso.GetParentFolderName(WScript.ScriptFullName)
godotExe = shell.ExpandEnvironmentStrings("%LOCALAPPDATA%\Programs\Godot\Godot_v4.8-stable_win64.exe")

If fso.FileExists(godotExe) Then
    shell.Run """" & godotExe & """ --path """ & projectDir & """", 1, False
Else
    shell.Run "cmd /c """"" & projectDir & "\PlayMInd.bat""""", 1, False
End If
