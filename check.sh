#!/usr/bin/env bash
set -Eeuo pipefail
# shellcheck source=lib/common.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"
usage() { echo '用法: ./check.sh [--help]  检查磁盘、内存、容器健康及 HTTP 端口'; }
[[ ${1:-} == --help && $# == 1 ]] && { usage; exit 0; }
(( $# == 0 )) || usage_error '不接受额外参数'
load_env
mkdir -p "$ROOT/.state"
rc=0
alert() { log "ALERT: $*"; printf '[%s] %s\n' "$(date '+%FT%T%z')" "$*" >> "$ROOT/.state/alert.log"; rc=1; }
for cmd in docker df free awk curl; do
    command -v "$cmd" >/dev/null 2>&1 || alert "缺少巡检依赖: $cmd"
done
(( rc == 0 )) || exit 1
if disk=$(df -P "$ROOT/data/logs" "$ROOT/out" | awk 'NR>1 {gsub(/%/,"",$5); if($5+0>max) max=$5+0} END{print max+0}'); then
    (( disk <= 10#$DISK_THRESHOLD )) || alert "磁盘 ${disk}% 超过 ${DISK_THRESHOLD}%"
else alert '无法读取磁盘状态'; fi
if memory=$(free -m | awk '/^Mem:/ {if($2<=0) exit 1; printf "%.2f",($2-$7)*100/$2; found=1} END{if(!found)exit 1}'); then
    awk -v used="$memory" -v limit="$MEM_THRESHOLD" 'BEGIN {exit !(used>limit)}' && alert "内存 ${memory}% 超过 ${MEM_THRESHOLD}%" || :
else alert '无法读取内存状态'; fi
if ! docker info >/dev/null 2>&1; then alert 'Docker daemon 不可访问'
elif cid=$(compose ps -a -q web) && [[ -n $cid ]]; then
    if state=$(docker inspect --format '{{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$cid"); then
        [[ $state == 'running healthy' ]] || alert "web 状态异常: $state"
    else alert '无法检查 web 容器'; fi
else alert 'web 容器不存在'; fi
host=$BIND_ADDRESS; [[ $host != 0.0.0.0 ]] || host=127.0.0.1
curl --noproxy '*' -fsS --max-time 5 "http://$host:$WEB_PORT/healthz" >/dev/null 2>&1 || alert "HTTP 端口不可用: $host:$WEB_PORT"
(( rc != 0 )) || log "巡检正常: 磁盘 ${disk}%，内存 ${memory}%"
exit "$rc"
