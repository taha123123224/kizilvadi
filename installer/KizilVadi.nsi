Unicode true
!include "MUI2.nsh"
!include "FileFunc.nsh"

!define APPNAME "Kızıl Vadi"
!define APPID "KizilVadi"
!define VERSION "1.0.0"
!define PUBLISHER "Kızıl Vadi"
!define SRC "..\build\paket\KizilVadi"  ; launcher + data klasörü
!define UNINSTKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\${APPID}"

Name "${APPNAME}"
OutFile "..\build\KizilVadi_Kurulum.exe"
InstallDir "$LOCALAPPDATA\Programs\KizilVadi"
InstallDirRegKey HKCU "Software\${APPID}" "InstallDir"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 64
BrandingText "${APPNAME} ${VERSION}"
VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=1055 "ProductName" "${APPNAME}"
VIAddVersionKey /LANG=1055 "FileDescription" "${APPNAME} Kurulum"
VIAddVersionKey /LANG=1055 "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=1055 "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=1055 "CompanyName" "${PUBLISHER}"
VIAddVersionKey /LANG=1055 "LegalCopyright" "Kızıl Vadi"

!define MUI_ICON "icon.ico"
!define MUI_UNICON "icon.ico"
!define MUI_WELCOMEFINISHPAGE_BITMAP "wizard.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "wizard.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "header.bmp"
!define MUI_ABORTWARNING

!define MUI_WELCOMEPAGE_TITLE "Kızıl Vadi Kurulumuna Hoş Geldin"
!define MUI_WELCOMEPAGE_TEXT "1899. Vahşi Batı'da hayatta kalma ve onur hikâyesi.$\r$\n$\r$\nBu sihirbaz Kızıl Vadi'yi bilgisayarına kuracak. Kurulumdan sonra launcher açılır; güncellemeleri ve gerçekçi grafik dosyalarını (Poly Haven) otomatik indirir, ardından OYNA'ya basman yeterli.$\r$\n$\r$\nDevam etmek için İleri'ye tıkla."
!define MUI_FINISHPAGE_TITLE "Kurulum Tamamlandı"
!define MUI_FINISHPAGE_TEXT "Kızıl Vadi bilgisayarına kuruldu. Masaüstündeki ve Başlat menüsündeki kısayoldan açabilirsin.$\r$\n$\r$\nİlk açılışta launcher grafik dosyalarını indirecek (bir kerelik, internet gerekir)."
!define MUI_FINISHPAGE_RUN "$INSTDIR\KizilVadi.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Kızıl Vadi'yi şimdi başlat"
!define MUI_FINISHPAGE_SHOWREADME "$INSTDIR\OKU_BENI.txt"
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Kontrolleri göster (OKU_BENI)"
!define MUI_FINISHPAGE_SHOWREADME_NOTCHECKED

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Turkish"

Section "Kızıl Vadi" SecMain
  SectionIn RO
  ; açıksa kapat
  nsExec::Exec 'taskkill /F /IM KizilVadiOyun.exe'
  nsExec::Exec 'taskkill /F /IM KizilVadi.exe'
  SetOutPath "$INSTDIR"
  File "${SRC}/KizilVadi.exe"
  File "${SRC}/OKU_BENI.txt"
  File "${SRC}/CREDITS.md"
  File "icon.ico"
  SetOutPath "$INSTDIR\data"
  File "${SRC}/data/KizilVadiOyun.exe"
  File "${SRC}/data/KizilVadiOyun.pck"
  File "${SRC}/data/version.txt"
  CreateDirectory "$INSTDIR\assets\polyhaven\textures"
  CreateDirectory "$INSTDIR\assets\polyhaven\models"
  SetOutPath "$INSTDIR"

  WriteUninstaller "$INSTDIR\Kaldir.exe"
  CreateShortCut "$DESKTOP\Kızıl Vadi.lnk" "$INSTDIR\KizilVadi.exe" "" "$INSTDIR\icon.ico" 0
  CreateDirectory "$SMPROGRAMS\Kızıl Vadi"
  CreateShortCut "$SMPROGRAMS\Kızıl Vadi\Kızıl Vadi.lnk" "$INSTDIR\KizilVadi.exe" "" "$INSTDIR\icon.ico" 0
  CreateShortCut "$SMPROGRAMS\Kızıl Vadi\Kızıl Vadi'yi Kaldır.lnk" "$INSTDIR\Kaldir.exe" "" "$INSTDIR\icon.ico" 0

  WriteRegStr HKCU "Software\${APPID}" "InstallDir" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTKEY}" "DisplayName" "${APPNAME}"
  WriteRegStr HKCU "${UNINSTKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNINSTKEY}" "Publisher" "${PUBLISHER}"
  WriteRegStr HKCU "${UNINSTKEY}" "DisplayIcon" "$INSTDIR\icon.ico"
  WriteRegStr HKCU "${UNINSTKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${UNINSTKEY}" "UninstallString" '"$INSTDIR\Kaldir.exe"'
  WriteRegStr HKCU "${UNINSTKEY}" "URLInfoAbout" "https://github.com/taha123123224/kizilvadi"
  WriteRegDWORD HKCU "${UNINSTKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNINSTKEY}" "NoRepair" 1
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKCU "${UNINSTKEY}" "EstimatedSize" "$0"
SectionEnd

Section "Uninstall"
  nsExec::Exec 'taskkill /F /IM KizilVadiOyun.exe'
  nsExec::Exec 'taskkill /F /IM KizilVadi.exe'
  Delete "$DESKTOP\Kızıl Vadi.lnk"
  RMDir /r "$SMPROGRAMS\Kızıl Vadi"
  RMDir /r "$INSTDIR\data"
  RMDir /r "$INSTDIR\assets"
  Delete "$INSTDIR\KizilVadi.exe"
  Delete "$INSTDIR\OKU_BENI.txt"
  Delete "$INSTDIR\CREDITS.md"
  Delete "$INSTDIR\icon.ico"
  Delete "$INSTDIR\Kaldir.exe"
  RMDir "$INSTDIR"
  DeleteRegKey HKCU "${UNINSTKEY}"
  DeleteRegKey HKCU "Software\${APPID}"
SectionEnd
