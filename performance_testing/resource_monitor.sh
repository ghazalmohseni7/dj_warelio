
#!/bin/bash

OUTPUT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
mkdir -p "$OUTPUT_DIR"

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
LOG_FILE="$OUTPUT_DIR/resource_monitor_$TIMESTAMP.log"

INTERVAL=2

echo "Resource monitoring started..."
echo "Log file: $LOG_FILE"
echo "Interval: ${INTERVAL}s"
echo "Press Ctrl+C to stop."

cleanup() {
    echo ""
    echo "========================================"
    echo "Monitoring stopped."
    echo "Log saved to: $LOG_FILE"
    echo "========================================"
    exit 0
}

trap cleanup SIGINT SIGTERM

while true; do

    {
        echo ""
        echo "=================================================="
        echo "TIMESTAMP: $(date '+%Y-%m-%d %H:%M:%S')"
        echo "=================================================="

        echo ""
        echo "----- SYSTEM MEMORY -----"
        free -h

        echo ""
        echo "----- CPU LOAD -----"
        uptime

        echo ""
        echo "----- VMSTAT -----"
        vmstat 1 2 | tail -1

        echo ""
        echo "----- DOCKER CONTAINERS -----"

        if docker info >/dev/null 2>&1; then

            if [ "$(docker ps -q | wc -l)" -gt 0 ]; then
                docker stats --no-stream \
                    --format "table {{.Name}}\t{{.CPUPerc}}\t{{.MemUsage}}\t{{.MemPerc}}\t{{.NetIO}}\t{{.BlockIO}}\t{{.PIDs}}"
            else
                echo "No running containers."
            fi

        else
            echo "Docker is not available."
        fi

        echo ""
        echo "----- END OF SAMPLE -----"

    } >> "$LOG_FILE" 2>&1

    sleep "$INTERVAL"

done
