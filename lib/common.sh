#!/usr/bin/env bash
# Shared helpers. .env is parsed as data, never executed as shell code.
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
export LC_ALL=C
export PATH="${PATH:-/usr/bin:/bin}:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin"
log() { printf '[%s] %s\n' "$(date '+%F %T%z')" "$*" >&2; }
die() { log "ERROR: $*"; exit 1; }
need() { command -v "$1" >/dev/null 2>&1 || die "缺少依赖: $1"; }
usage_error() { printf '参数错误: %s\n' "$*" >&2; usage >&2; exit 2; }
positive() { [[ $1 =~ ^[1-9][0-9]{0,8}$ ]]; }
load_env() {
    [[ -f $ROOT/.env ]] || die '缺少 .env，请先执行 ./init.sh'
    local line key value
    while IFS= read -r line || [[ -n $line ]]; do
        line=${line%$'\r'}
        [[ -z $line || $line == \#* ]] && continue
        [[ $line == *=* ]] || die '.env 必须使用 KEY=value 格式'
        key=${line%%=*}; value=${line#*=}
        case "$key" in
            COMPOSE_PROJECT_NAME|BASE_IMAGE|WEB_IMAGE|WEB_PORT|HTTP_PORT|BIND_ADDRESS|DISK_THRESHOLD|MEM_THRESHOLD|HEALTH_TIMEOUT|TOP_N|LOG_FILE|REPORT_PASSWORD)
                [[ $value != *'$'* && $value != *'`'* && $value != *'"'* && $value != *"'"* ]] || die ".env 的 $key 不支持引号或变量展开"
                printf -v "$key" '%s' "$value"; export "${key?}" ;;
            *) die ".env 未知字段: $key" ;;
        esac
    done < "$ROOT/.env"
    local name
    for name in COMPOSE_PROJECT_NAME BASE_IMAGE WEB_IMAGE WEB_PORT HTTP_PORT BIND_ADDRESS DISK_THRESHOLD MEM_THRESHOLD HEALTH_TIMEOUT TOP_N LOG_FILE REPORT_PASSWORD; do
        [[ -n ${!name:-} ]] || die ".env 缺少 $name"
    done
    [[ $COMPOSE_PROJECT_NAME =~ ^[a-z0-9][a-z0-9_-]*$ ]] || die '项目名格式错误'
    for name in WEB_PORT HTTP_PORT; do
        if ! positive "${!name}" || (( ${!name} > 65535 )); then die "$name 端口无效"; fi
    done
    (( HTTP_PORT >= 1024 )) || die '非 root 服务使用 HTTP_PORT >= 1024'
    for name in DISK_THRESHOLD MEM_THRESHOLD; do
        if [[ ! ${!name} =~ ^[0-9]{1,3}$ ]] || (( 10#${!name} > 100 )); then die "$name 必须为 0..100"; fi
    done
    if ! positive "$HEALTH_TIMEOUT" || ! positive "$TOP_N"; then die '超时与 TOP_N 必须是正整数'; fi
    [[ $BIND_ADDRESS =~ ^[0-9.]+$ ]] || die 'BIND_ADDRESS 必须为 IPv4 地址'
    [[ $REPORT_PASSWORD =~ ^[a-f0-9]{32}$ ]] || die 'REPORT_PASSWORD 应为 init.sh 生成的 32 位随机十六进制字符串'
    [[ $LOG_FILE = /* ]] || LOG_FILE="$ROOT/$LOG_FILE"
}
compose() { docker compose --project-directory "$ROOT" --env-file "$ROOT/.env" -p "$COMPOSE_PROJECT_NAME" -f "$ROOT/compose.yml" "$@"; }
wait_healthy() {
    local cid=$1 limit=$2 started=$SECONDS status
    while (( SECONDS - started < limit )); do
        status=$(docker inspect --format '{{.State.Status}} {{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$cid") || return 1
        [[ $status == 'running healthy' ]] && return 0
        [[ $status == exited* || $status == dead* ]] && return 1
        sleep 2
    done
    return 1
}
