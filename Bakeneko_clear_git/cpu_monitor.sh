#!/bin/bash

# Get the directory where this script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Function to calculate CPU usage
calculate_cpu_usage() {
    local core=$1
    local prev_idle prev_total
    local curr_idle curr_total
    
    # Read previous values if they exist
    if [ -f "${SCRIPT_DIR}/cpu_stats_${core}" ]; then
        read -r prev_idle prev_total < "${SCRIPT_DIR}/cpu_stats_${core}"
    else
        prev_idle=0
        prev_total=0
    fi
    
    # Get current CPU stats
    read -r cpu user nice system idle iowait irq softirq steal guest guest_nice < \
        <(grep "^cpu${core} " /proc/stat)
    
    # Calculate total time
    curr_idle=$((idle + iowait))
    curr_total=$((user + nice + system + irq + softirq + steal + idle + iowait))
    
    # Save current values for next run
    echo "${curr_idle} ${curr_total}" > "${SCRIPT_DIR}/cpu_stats_${core}"
    
    # Calculate CPU usage percentage
    if [ $prev_total -ne 0 ]; then
        diff_idle=$((curr_idle - prev_idle))
        diff_total=$((curr_total - prev_total))
        usage=$((100 * (diff_total - diff_idle) / diff_total))
    else
        usage=0
    fi
    
    echo $usage
}

# Main script
num_cores=$(nproc)

# Process each core
for ((i=0; i<num_cores; i++)); do
    # Get CPU usage
    cpu_usage=$(calculate_cpu_usage $i)
    
    # Get current frequency in GHz
    freq_mhz=$(cat /sys/devices/system/cpu/cpu${i}/cpufreq/scaling_cur_freq 2>/dev/null)
    freq_ghz=$(echo "scale=2; ${freq_mhz:-0}/1000000" | bc -l)
    
    # Output formatted line
    printf "CPU_CORE_%d=%d%% (%.2fGHz)\n" $i $cpu_usage $freq_ghz
done
