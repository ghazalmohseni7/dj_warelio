
#!/usr/bin/env bash

set -u

# -----------------------------
# Configuration
# -----------------------------

DB_CONTAINER="warelio-db"
SAMPLE_INTERVAL="${SAMPLE_INTERVAL:-5}"

if ! [[ "$SAMPLE_INTERVAL" =~ ^[0-9]+$ ]] || (( SAMPLE_INTERVAL < 1 )); then
    echo "Error: SAMPLE_INTERVAL must be a positive integer."
    exit 1
fi

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

TIMESTAMP="$(date '+%Y%m%d_%H%M%S')"
OUTPUT_FILE="$SCRIPT_DIR/postgres_connections_$TIMESTAMP.csv"

# -----------------------------
# Check Docker container
# -----------------------------

if ! docker inspect "$DB_CONTAINER" >/dev/null 2>&1; then
    echo "Error: Container '$DB_CONTAINER' not found."
    exit 1
fi

if [[ "$(docker inspect -f '{{.State.Running}}' "$DB_CONTAINER")" != "true" ]]; then
    echo "Error: Container '$DB_CONTAINER' is not running."
    exit 1
fi

# Read PostgreSQL environment variables
DB_USER=$(docker exec "$DB_CONTAINER" sh -c 'echo "${POSTGRES_USER:-postgres}"')
DB_NAME=$(docker exec "$DB_CONTAINER" sh -c 'echo "${POSTGRES_DB:-${POSTGRES_USER:-postgres}}"')

if [[ -z "$DB_USER" || -z "$DB_NAME" ]]; then
    echo "Error: Could not determine PostgreSQL user or database."
    exit 1
fi

# -----------------------------
# SQL Query
# -----------------------------

QUERY=$(cat <<'SQL'
SELECT
    to_char(
        clock_timestamp(),
        'YYYY-MM-DD"T"HH24:MI:SS.MS TZH:TZM'
    ) AS sampled_at,
    pid,
    COALESCE(NULLIF(application_name, ''), '(no application_name)') AS application_name,
    COALESCE(state, '(unknown)') AS state,
    COALESCE(wait_event_type, '') AS wait_event_type,
    COALESCE(wait_event, '') AS wait_event,
    backend_start,
    state_change,
    query_start,
    replace(left(query, 100), E'\n', ' ') AS query
FROM pg_stat_activity
WHERE backend_type = 'client backend'
ORDER BY backend_start, pid;
SQL
)

# -----------------------------
# CSV Header
# -----------------------------

echo 'sampled_at,pid,application_name,state,wait_event_type,wait_event,backend_start,state_change,query_start,query' > "$OUTPUT_FILE"

# -----------------------------
# Monitoring
# -----------------------------

echo "PostgreSQL connection monitoring started."
echo "Container: $DB_CONTAINER"
echo "Database: $DB_NAME"
echo "Interval: ${SAMPLE_INTERVAL}s"
echo "Output: $OUTPUT_FILE"
echo "Press Ctrl+C to stop."

while true; do

    if ! docker exec -e PGAPPNAME=pg_connection_monitor "$DB_CONTAINER" \
        psql -X -q -U "$DB_USER" -d "$DB_NAME" \
        --csv -t -c "$QUERY" >> "$OUTPUT_FILE" 2>/dev/null; then

        echo "Warning: Failed to collect PostgreSQL statistics at $(date)"
    fi

    sleep "$SAMPLE_INTERVAL"

done
