set windows-shell := ["powershell.exe", "-NoLogo", "-NoProfile", "-Command"]

# List available commands.
default:
    just --list

# Launch the keyboard on Windows.
dev:
    flutter run -d windows

# Check the Dart sources and keyboard behavior.
check:
    flutter analyze
    flutter test

# Build the Windows installer with the local Flutter KVM helper.
[linux]
build-exe:
    ~/.local/share/flutter-kvm/build-exe
    bash windows/package.sh

# Build the Windows x64 release and stage the NSIS installer.
[windows]
build-exe:
    flutter build windows --release
    powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File windows/package.ps1
