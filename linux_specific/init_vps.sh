#!/bin/bash

# Intalling golang
# Instructions:
echo "Installing Golang"
GO_TARBALL="go1.22.5.linux-$(dpkg --print-architecture).tar.gz"  # amd64 / arm64
# Official install method; a plain `mv go /usr/local` nests into /usr/local/go/go on re-run
wget "https://dl.google.com/go/$GO_TARBALL" && sudo rm -rf /usr/local/go && sudo tar -C /usr/local -xzf "$GO_TARBALL" && rm "$GO_TARBALL"
export GOROOT=/usr/local/go
export GOPATH=$HOME/go
export PATH=$GOPATH/bin:$GOROOT/bin:$PATH
# ~/.profile, not ~/.bash_profile: creating .bash_profile makes bash skip .profile (and .bashrc) at login
if ! grep -q 'GOROOT=/usr/local/go' ~/.profile 2>/dev/null; then
echo 'export GOROOT=/usr/local/go' >>~/.profile
echo 'export GOPATH=$HOME/go' >>~/.profile
echo 'export PATH=$GOPATH/bin:$GOROOT/bin:$PATH' >>~/.profile
fi

# Installing Python3 and pip3
# Instructions:
sudo apt-get update
sudo apt-get install -y python3 python3-pip

# Installing Node JS with Necessary Packages
# Instrucitons:
curl -fsSL https://deb.nodesource.com/setup_20.x | sudo bash -
sudo apt-get install -y nodejs

# Installing pnpm package manager
# Instructions:
sudo npm install -g pnpm
pnpm setup

# Installing Web essentials, such as nginx, pm2, certbot, postgresql-client
# Instructions:
sudo apt-get install -y nginx certbot python3-certbot-nginx postgresql-client
sudo pnpm install -g pm2

# Installing openvpn server with configuration
# https://github.com/angristan/openvpn-install/raw/master/openvpn-install.sh
