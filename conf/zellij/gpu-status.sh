#!/bin/sh
# Show GPU utilization for zjstatus: Intel i915 on Linux, Apple Silicon on macOS.

if [ "$(uname -s)" = "Darwin" ]; then
    if command -v macmon >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
        macmon pipe -s 1 2>/dev/null |
            jq -r 'if .gpu_usage and (.gpu_usage | length) > 1 then (((.gpu_usage[1] * 100) | round) | tostring) else empty end' 2>/dev/null |
            head -n 1
    fi
    exit 0
fi

snapshot() {
    grep -H -s -E '^(drm-client-id|drm-engine-render):' /proc/[0-9]*/fdinfo/* 2>/dev/null |
        awk -F ':[ \t]*' '
            $1 != path { path = $1; client = "" }
            $2 == "drm-client-id" { client = $3 }
            $2 == "drm-engine-render" {
                key = (client != "") ? client : path
                val = $3 + 0
                if (!(key in max) || val > max[key]) max[key] = val
            }
            END { for (c in max) print c, max[c] }'
}

first=$(snapshot)
t0=$(date +%s%N)
sleep 0.5
t1=$(date +%s%N)
second=$(snapshot)
elapsed=$((t1 - t0))

awk -v a="$first" -v b="$second" -v e="$elapsed" '
    BEGIN {
        n = split(a, la, "\n")
        for (i = 1; i <= n; i++) {
            split(la[i], p, " ")
            if (p[1] != "") first[p[1]] = p[2]
        }
        n = split(b, lb, "\n")
        found = 0
        for (i = 1; i <= n; i++) {
            split(lb[i], p, " ")
            if (p[1] == "") continue
            found = 1
            prev = (p[1] in first) ? first[p[1]] : p[2]
            delta = p[2] - prev
            if (delta > 0) total += delta
        }
        if (!found || e <= 0) exit 0
        usage = int(total / e * 100 + 0.5)
        if (usage < 0) usage = 0
        if (usage > 100) usage = 100
        print usage
    }'
