#!/bin/bash

# Get the directory where this script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# System Monitoring Script for Conky
# Provides comprehensive system information in a parseable format

# CPU Information
cpu_usage() {
    # Overall CPU usage
    echo "CPU_OVERALL=$(grep 'cpu ' /proc/stat | awk '{usage=($2+$4)*100/($2+$4+$5)} END {printf "%.1f", usage}')"
    
    # Get number of CPU cores
    num_cores=$(grep 'cpu[0-9]' /proc/stat | wc -l)
    
    # Get CPU usage per core
    for ((i=0; i<num_cores; i++)); do
        core_usage=$(echo "scale=1; (${core_diff_used[$i]} * 100) / ${core_diff_total[$i]}" | bc)
        # Get core frequency in GHz
        core_freq=$(($(cat /sys/devices/system/cpu/cpu${i}/cpufreq/scaling_cur_freq 2>/dev/null || echo 0) / 1000000))
        echo "CPU_CORE_${i}=${core_usage}% (${core_freq}.0GHz)"
    done
    
    # Get CPU temperature
    cpu_temp=$(sensors | grep 'Tdie\|Package id' | head -1 | awk '{print $2}' | tr -d '+°C')
    echo "CPU_TEMP=${cpu_temp}°C"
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
    # Get all mounted filesystems
    df -h | awk '
    /^\/dev\// {
        # Get the device name without /dev/ prefix
        split($1, parts, "/");
        device = parts[3];
        
        # Create mount point if it doesn't exist
        local mount_dir="'$SCRIPT_DIR'/mnt/$device"
        if [ ! -d "'$mount_dir'" ]; then
            mkdir -p "'$mount_dir'"
            mount "/dev/$device" "'$mount_dir'" 2>/dev/null
        fi
        
        # Get disk usage for this device
        disk_info=$(df -h "/dev/$device" 2>/dev/null | tail -1)
        used=$(echo "$disk_info" | awk '{print $3}')
        total=$(echo "$disk_info" | awk '{print $2}')
        percent=$(echo "$disk_info" | awk '{print $5}' | tr -d '%')
        mount_point="'$mount_dir'"
        
        # Skip special filesystems
        if (mount_point ~ /^\/(sys|proc|dev|run|snap|boot|efi|dev\/shm|dev\/pts|sys\/fs\/cgroup)/) {
            next;
        }
        
        # Output in format: DISK_DEVICE_USED, DISK_DEVICE_TOTAL, DISK_DEVICE_PERCENT, DISK_DEVICE_MOUNT
        printf "DISK_%s_USED=%s\n", device, used;
        printf "DISK_%s_TOTAL=%s\n", device, total;
        printf "DISK_%s_PERCENT=%s\n", device, percent;
        printf "DISK_%s_MOUNT=%s\n", device, mount_point;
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
