#cat /sys/class/power_supply/BAT1/capacity;
echo "Laptop Charge : $(cat /sys/class/power_supply/BAT1/capacity)"%;



# List hosts with VNC open (nmap exits 0 even when the port is closed, so filter its output)
nmap -p5900 -Pn --open -oG - 192.168.0.100-255 | awk '/5900\/open/{print $2}'
