#!/bin/bash

# System Monitoring Script for Conky
# Provides comprehensive system information in a parseable format

# CPU Information
cpu_usage() {
    # Overall CPU usage
    echo "CPU_OVERALL=$(grep 'cpu ' /proc/stat | awk '{usage=($2+$4)*100/($2+$4+$5)} END {printf "%.1f", usage}')"
    
    # Per-core usage
    i=0
    grep 'cpu[0-9]' /proc/stat | while read -r line; do
        usage=$(echo $line | awk '{usage=($2+$4)*100/($2+$4+$5)} END {printf "%.1f", usage}')
        echo "CPU_CORE_${i}=${usage}%"
        i=$((i+1))
    done
    
    # CPU temperature if available
    if [ -f "/sys/class/thermal/thermal_zone0/temp" ]; then
        temp=$(cat /sys/class/thermal/thermal_zone0/temp)
        echo "CPU_TEMP=$(echo "scale=1; $temp/1000" | bc)°C"
    fi
}

# Memory Information
memory_usage() {
    free -m | awk '
    /^Mem:/ {
        total=$2
        used=$3
        free=$4
        buff_cache=$6
        available=$7
        
        printf "MEM_TOTAL=%dMB\n", total
        printf "MEM_USED=%dMB\n", used
        printf "MEM_FREE=%dMB\n", free
        printf "MEM_AVAILABLE=%dMB\n", available
        printf "MEM_PERCENT=%.1f\n", (used/total)*100
    }'
}

# Disk Information
disk_usage() {
    df -h | awk '
    /\/$/ { 
        printf "DISK_ROOT_USED=%s\n", $3
        printf "DISK_ROOT_TOTAL=%s\n", $2
        printf "DISK_ROOT_PERCENT=%s\n", $5
    }
    /home/ { 
        printf "DISK_HOME_USED=%s\n", $3
        printf "DISK_HOME_TOTAL=%s\n", $2
        printf "DISK_HOME_PERCENT=%s\n", $5
    }'
}

# Network Information
network_usage() {
    # Get active interface
    interface=$(ip route get 1.1.1.1 2>/dev/null | awk '{print $5; exit}')
    [ -z "$interface" ] && return
    
    # Get IP addresses
    ip_addr=$(ip -4 addr show $interface | grep -oP '(?<=inet\s)\d+(\.\d+){3}')
    ext_ip=$(curl -s ifconfig.me || echo "N/A")
    
    # Get RX/TX
    rx1=$(cat /sys/class/net/$interface/statistics/rx_bytes)
    tx1=$(cat /sys/class/net/$interface/statistics/tx_bytes)
    sleep 1
    rx2=$(cat /sys/class/net/$interface/statistics/rx_bytes)
    tx2=$(cat /sys/class/net/$interface/statistics/tx_bytes)
    
    rx_rate=$(( (rx2 - rx1) / 1024 ))
    tx_rate=$(( (tx2 - tx1) / 1024 ))
    
    echo "NET_IF=$interface"
    echo "NET_IP=$ip_addr"
    echo "NET_EXT_IP=$ext_ip"
    echo "NET_RX=${rx_rate}KB/s"
    echo "NET_TX=${tx_rate}KB/s"
}

# GPU Information (NVIDIA or AMD)
gpu_info() {
    # Check for NVIDIA
    if command -v nvidia-smi &> /dev/null; then
        nvidia-smi --query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu --format=csv,noheader,nounits | 
        while IFS=', ' read -r gpu_usage gpu_mem_used gpu_mem_total gpu_temp; do
            echo "GPU_USAGE=${gpu_usage}%"
            echo "GPU_MEM_USED=${gpu_mem_used}MB"
            echo "GPU_MEM_TOTAL=${gpu_mem_total}MB"
            echo "GPU_TEMP=${gpu_temp}°C"
        done
    # Check for AMD
    elif command -v rocm-smi &> /dev/null; then
        rocm-smi --showuse --showmemuse --showtemp | grep -E 'GPU|Memory' | 
        awk '{
            if ($0 ~ /GPU/) {
                printf "GPU_USAGE=%s%%\n", $3
                printf "GPU_TEMP=%s°C\n", $5
            }
            if ($0 ~ /Memory/) {
                printf "GPU_MEM_USED=%.0fMB\n", $3
                printf "GPU_MEM_TOTAL=%.0fMB\n", $6
            }
        }'
    fi
}

# System Information
system_info() {
    # Uptime
    uptime=$(uptime -p | sed 's/up //')
    
    # Load average
    load=$(cat /proc/loadavg | awk '{print $1, $2, $3}')
    
    # Processes
    processes=$(ps -e --no-headers | wc -l)
    
    # Hostname
    hostname=$(hostname)
    
    # OS info
    if [ -f /etc/os-release ]; then
        . /etc/os-release
        os="$PRETTY_NAME"
    else
        os=$(uname -s)
    fi
    
    # Kernel version
    kernel=$(uname -r)
    
    echo "SYS_UPTIME=$uptime"
    echo "SYS_LOAD=$load"
    echo "SYS_PROCESSES=$processes"
    echo "SYS_HOSTNAME=$hostname"
    echo "SYS_OS=$os"
    echo "SYS_KERNEL=$kernel"
}

# Main execution
{
    echo "# System Information"
    system_info
    echo ""
    
    echo "# CPU Information"
    cpu_usage
    echo ""
    
    echo "# Memory Information"
    memory_usage
    echo ""
    
    echo "# Disk Information"
    disk_usage
    echo ""
    
    echo "# Network Information"
    network_usage
    echo ""
    
    echo "# GPU Information"
    gpu_info
} | grep -v '^$'

exit 0
