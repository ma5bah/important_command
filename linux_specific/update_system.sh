#!/bin/bash
# System update: apt, rust, pip/uv, go + pdtm, node, shell/editors
set -e

export PATH="$HOME/.local/bin:$HOME/.cargo/bin:$HOME/go/bin:$HOME/.pdtm/go/bin:/usr/local/go/bin:/usr/local/bin:$PATH"
[ "$(uname -m)" = "aarch64" ] && A=arm64 || A=amd64
V="${LIBCAP_VER:-2.75-10+deb13u1+b3}"
M="${LIBCAP_MIRROR:-http://ftp.jp.debian.org/debian}"
for P in libcap2 libcap-dev; do
  dpkg -s $P 2>/dev/null | grep -q "$V" || { D="${P}_${V}_${A}.deb"; curl -fSL -o /tmp/$D $M/pool/main/libc/libcap2/$D && sudo dpkg -i /tmp/$D || true; rm -f /tmp/$D; }
done
sudo apt --fix-broken install -y 2>/dev/null || true
sudo dpkg --configure -a 2>/dev/null || true

# --- 1. Fix stuck apt locks ---
sudo killall apt apt-get dpkg unattended-upgr 2>/dev/null || true
sudo rm -f /var/lib/dpkg/lock* /var/cache/apt/archives/lock /var/lib/apt/lists/lock
sudo dpkg --configure -a 2>/dev/null || true

# --- 2. Full upgrade + cleanup + base packages ---
sudo apt update
sudo apt full-upgrade -y 2>/dev/null || echo "[warn] full-upgrade failed, repairing"
sudo apt --fix-broken install -y 2>/dev/null || true
sudo apt autoremove -y 2>/dev/null || true
sudo apt autoclean 2>/dev/null || true
ALL_PKGS=(
  git make gcc build-essential python3 python3-pip psmisc
  libldns-dev libpcap-dev ca-certificates wget curl unzip tmux pipx parallel
  jq virtualenv exiftool dnsutils whois cmake libssl-dev libreadline-dev zlib1g-dev
  subversion net-tools iputils-ping nano neovim inetutils-traceroute traceroute
  locate plocate man-db btop ftp openssh-server
  sqlmap nikto hydra gobuster hashcat rarcrack rar unrar
)
TO_INSTALL=()
for pkg in "${ALL_PKGS[@]}"; do
  if apt-cache show "$pkg" >/dev/null 2>&1; then
    TO_INSTALL+=("$pkg")
  else
    echo "[skip] not in repos: $pkg"
  fi
done
if [ "${#TO_INSTALL[@]}" -gt 0 ]; then
  sudo apt install -y "${TO_INSTALL[@]}" || echo "[warn] some packages failed to install"
fi

# --- 3. Rust ---
rustup self update 2>/dev/null || true
rustup update

tmpdir=$(mktemp -d) && trap 'rm -rf "$tmpdir"' EXIT && git clone --depth 1 https://github.com/blechschmidt/massdns.git "$tmpdir/massdns" && make -C "$tmpdir/massdns" && sudo install -m 0755 "$tmpdir/massdns/bin/massdns" /usr/bin/massdns && echo "massdns -> $(/usr/bin/massdns -h 2>&1 | head -n1)"


# --- 4. uv / pipx ---
command -v uv >/dev/null || curl -LsSf https://astral.sh/uv/install.sh | sh
uv self update 2>/dev/null || true
command -v pipx >/dev/null && pipx ensurepath 2>/dev/null || true
command -v pipx >/dev/null && pipx upgrade-all 2>/dev/null || true

# --- 5. Go + pdtm ---
case "$(uname -m)" in
  aarch64|arm64) GO_ARCH="arm64" ;;
  *)             GO_ARCH="amd64" ;;
esac
GO_VERSION="${GO_VERSION:-$(curl -fsSL https://go.dev/VERSION?m=text 2>/dev/null | head -n1 | sed 's/^go//')}"
GO_VERSION="${GO_VERSION:-1.25.4}"
if [ "$(go version 2>/dev/null | awk '{print $3}')" != "go${GO_VERSION}" ]; then
  curl -fSL --retry 3 -o "/tmp/go${GO_VERSION}.tar.gz" "https://go.dev/dl/go${GO_VERSION}.linux-${GO_ARCH}.tar.gz"
  sudo rm -rf /usr/local/go
  sudo tar -C /usr/local -xzf "/tmp/go${GO_VERSION}.tar.gz"
  sudo rm -f "/tmp/go${GO_VERSION}.tar.gz"
fi
go version

go install github.com/projectdiscovery/pdtm/cmd/pdtm@latest
pdtm -ua 2>/dev/null || true
go install github.com/ffuf/ffuf/v2@latest
pdtm -install nuclei,shuffledns,alterx,dnsx,naabu,httpx,katana,subfinder,tlsx,mapcidr,interactsh-client

# --- 6. Node ---
npm install -g npm@latest 2>/dev/null || true
npm update -g 2>/dev/null || true
command -v npm >/dev/null && npm install -g pnpm 2>/dev/null || true

# --- 7. Shell + editors ---
omz update 2>/dev/null || true
nvim --headless "+Lazy! sync" +qa 2>/dev/null || true
lvim +LvimUpdate +q 2>/dev/null || true

# Persist tool PATHs in the real user's bashrc (not root's when run via sudo)
USER_HOME="$HOME"
if [ -n "${SUDO_USER:-}" ]; then
  RESOLVED_HOME="$(getent passwd "$SUDO_USER" | cut -d: -f6)"
  [ -n "$RESOLVED_HOME" ] && USER_HOME="$RESOLVED_HOME"
fi
BASHRC="$USER_HOME/.bashrc"
ZSHRC="$USER_HOME/.zshrc"
[ -f "$BASHRC" ] || touch "$BASHRC"
[ -f "$ZSHRC" ] || touch "$ZSHRC"
# dir|export-line : skip entry if dir already referenced anywhere in rc file
WANT_PATHS=(
  "/usr/local/go/bin|export PATH=\"/usr/local/go/bin:\$PATH\""
  "\$HOME/go/bin|export PATH=\"\$HOME/go/bin:\$PATH\""
  ".pdtm/go/bin|export PATH=\"\$HOME/.pdtm/go/bin:\$PATH\""
  ".local/bin|export PATH=\"\$HOME/.local/bin:\$PATH\""
  "/opt/nvim|export PATH=\"/opt/nvim:\$PATH\""
)
for rc in "$BASHRC" "$ZSHRC"; do
  for entry in "${WANT_PATHS[@]}"; do
    dir="${entry%%|*}"
    line="${entry#*|}"
    expanded_dir="${dir//\$HOME/$USER_HOME}"
    if grep -qF "$dir" "$rc" || grep -qF "$expanded_dir" "$rc"; then
      echo "[skip] $(basename "$rc"): PATH already has $dir"
    else
      printf '%s\n' "$line" >> "$rc"
      echo "[add] $(basename "$rc"): $line"
    fi
  done
done

echo "Done."
