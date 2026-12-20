Unicode true
Name "Twin Keys ${VERSION}"
Icon "twin.ico"
UninstallIcon "twin.ico"
OutFile "package.exe"
RequestExecutionLevel user
InstallDir "$LOCALAPPDATA\Programs\twin_keys"
Page instfiles

Section
  SetOutPath "$INSTDIR"
  File /r "Release\*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\twin_keys.lnk" "$INSTDIR\twin_keys.exe"
SectionEnd

Section "Uninstall"
  ReadRegStr $0 HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "TwinKeys"
  StrCmp $0 '"$INSTDIR\twin_keys.exe"' +2 0
  StrCmp $0 '"$INSTDIR\twin_keys.exe" --tray' 0 +2
  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "TwinKeys"
  Delete "$SMPROGRAMS\twin_keys.lnk"
  Delete "$INSTDIR\twin_keys.exe"
  Delete "$INSTDIR\LICENSE"
  Delete "$INSTDIR\*.dll"
  RMDir /r "$INSTDIR\data"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd
