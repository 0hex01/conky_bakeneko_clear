#!/bin/bash

# Get all mounted filesystems, excluding special filesystems
df -h | grep -E '^/dev/(sd|nvme|mapper)' | grep -v '/boot/efi' | grep -v ' /$' | while read -r fs size used avail use_percent mount_point; do
    # Skip if mount point is empty
    [ -z "$mount_point" ] && continue
    
    # Get used and total in a consistent format
    used=$(echo "$used" | sed 's/,/./')
    size=$(echo "$size" | sed 's/,/./')
    
    # Print the information in Conky format
    echo "${mount_point}: ${used}/${size} (${use_percent})"
    echo "${fs_bar 4,100 ${mount_point}}"
done
