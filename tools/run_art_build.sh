#!/bin/bash
set -euo pipefail

phase=${1:?Missing build phase}
# graph 阶段主要是 Soong 建图，单线程足够；
# native 阶段是真正编译：venice 首次构建 ccache 是冷的，-j1 在 155 分钟内跑不完，
# 给 3 路并发（runner 4 vCPU + 12G swap，再多容易 OOM 被杀）。
case "$phase" in
    graph) duration=45m; jobs=1; targets=(--skip-ninja adbd curl bootctl vendorbootimage) ;;
    native) duration=150m; jobs=${AERA_BUILD_JOBS:-3}; targets=(adbd curl bootctl vendorbootimage) ;;
    *) exit 2 ;;
esac
diagnostics="$RUNNER_TEMP/aera-build-diagnostics"
mkdir -p "$diagnostics"
export OUT_DIR="$AERA_OUT"
printf 'Phase=%s source=%s GOGC=%s GOMEMLIMIT=%s GOMAXPROCS=%s\n' \
    "$phase" "$GITHUB_SHA" "${GOGC:-default}" "${GOMEMLIMIT:-default}" "${GOMAXPROCS:-default}"

snapshot() {
    date -u +%FT%TZ
    free -h
    df -h "$AERA_ROOT"
    ps -eo pid,ppid,stat,etime,time,%cpu,%mem,rss,comm --sort=-rss | head -n 16 || true
    for metric in /proc/pressure/cpu /proc/pressure/memory /proc/pressure/io \
        /sys/fs/cgroup/memory.events /sys/fs/cgroup/memory.current /sys/fs/cgroup/memory.max; do
        if [ -r "$metric" ]; then
            printf '%s\n' "$metric"
            cat "$metric"
        fi
    done
    vmstat 1 2 | tail -n 2 || true
}

snapshot | tee -a "$diagnostics/$phase-resources.log"
export jobs
timeout --signal=TERM --kill-after=30s "$duration" bash -c '
    set -eo pipefail
    cd "$AERA_ROOT"
    source build/envsetup.sh
    lunch twrp_venice-bp2a-eng
    m -j"$jobs" "$@"
' aera-build "${targets[@]}" > >(tee "$diagnostics/$phase.log") 2>&1 &
build_pid=$!
while kill -0 "$build_pid" 2>/dev/null; do
    sleep 45
    if kill -0 "$build_pid" 2>/dev/null; then
        snapshot | tee -a "$diagnostics/$phase-resources.log"
    fi
done
result=0
wait "$build_pid" || result=$?
snapshot | tee -a "$diagnostics/$phase-resources.log"
if [ "$result" -ne 0 ]; then
    printf 'Build phase %s failed: exit=%s\n' "$phase" "$result"
    sudo dmesg | tail -n 120 > "$diagnostics/$phase-kernel.log" || true
    exit "$result"
fi
if [ "$phase" = graph ]; then
    test -s "$AERA_OUT/soong/build.twrp_venice.ninja"
fi
printf '%s passed at %s (%s)\n' "$phase" "$(date -u +%FT%TZ)" "$GITHUB_SHA" \
    | tee "$diagnostics/$phase-ok.txt"
