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
  File /r "Release/*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\twin_keys.lnk" "$INSTDIR\twin_keys.exe"
SectionEnd

Section "Uninstall"
  Delete "$SMPROGRAMS\twin_keys.lnk"
  Delete "$INSTDIR\twin_keys.exe"
  Delete "$INSTDIR\*.dll"
  RMDir /r "$INSTDIR\data"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd
