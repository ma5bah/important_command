#!/data/data/com.termux/files/usr/bin/bash
# Safe to re-run: every step below is idempotent.
set -e
REPO="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"

pkg update && pkg upgrade -y;

# Termux host packages: keep these limited to Android/Termux integration.
pkg install -y proot-distro termux-api which git python clang;

# initialize keyboard
mkdir -p ~/.termux
grep -qx "enforce-char-based-input = true" ~/.termux/termux.properties 2>/dev/null ||
  echo "enforce-char-based-input = true" >> ~/.termux/termux.properties;
termux-reload-settings

[ -d ~/storage ] || termux-setup-storage  # re-running it re-prompts

# Share a link to Termux from any app (YouTube, browser...) -> it gets downloaded.
# Copied, not symlinked: the repo may live on shared storage, which is noexec.
mkdir -p ~/bin
sed "s|@REPO@|$REPO|" "$REPO/android/termux/termux-url-opener" > ~/bin/termux-url-opener
chmod 755 ~/bin/termux-url-opener

# install proot-distro and debian
proot-distro login debian -- true 2>/dev/null || proot-distro install debian;
# Debian 12+ blocks `pip install --user` (PEP 668), so yt-dlp goes through pipx.
proot-distro login debian -- bash -lc '
  apt update &&
  apt upgrade -y &&
  apt install -y git python3 python3-pip python3-venv pipx clang golang ffmpeg &&
  { pipx upgrade yt-dlp 2>/dev/null || pipx install yt-dlp; } &&
  { grep -q "go/bin" ~/.bashrc || echo "export PATH=\$PATH:\$HOME/go/bin:\$HOME/.local/bin" >> ~/.bashrc; } &&
  go install -v github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest
';
