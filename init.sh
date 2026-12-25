#!/usr/bin/env bash
set -Eeuo pipefail
# shellcheck source=lib/common.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"
usage() { echo '用法: ./init.sh [--help]  初始化配置和 100000 行样例日志'; }
[[ ${1:-} == --help && $# == 1 ]] && { usage; exit 0; }
(( $# == 0 )) || usage_error '不接受额外参数'
trap 'log "初始化失败（行 $LINENO）"' ERR
for cmd in bash docker awk sed grep sort uniq cut wc od tr; do need "$cmd"; done
docker compose version >/dev/null || die '缺少 Docker Compose v2'
docker info >/dev/null 2>&1 || die 'Docker daemon 不可用或当前用户没有访问权限'
mkdir -p "$ROOT/data/logs" "$ROOT/out" "$ROOT/conf" "$ROOT/.state"
chmod 700 "$ROOT/.state"
chmod 755 "$ROOT/out"
if [[ -f $ROOT/.env ]]; then
    log '.env 已存在，跳过'
else
    tmp=$(mktemp "$ROOT/.state/env.XXXXXX")
    trap 'rm -f -- "${tmp:-}"' EXIT
    secret=$(od -An -N16 -tx1 /dev/urandom | tr -d ' \n')
    sed "s/__GENERATE__/$secret/" "$ROOT/.env.example" > "$tmp"
    chmod 600 "$tmp"
    if ln "$tmp" "$ROOT/.env" 2>/dev/null; then log '.env 已生成'; else [[ -f $ROOT/.env ]] || die '无法创建 .env'; log '.env 已存在，跳过'; fi
    rm -f -- "$tmp"
fi
load_env
if [[ -f $LOG_FILE ]]; then
    log '日志已存在，跳过'
elif [[ $LOG_FILE == "$ROOT/data/logs/access.log" ]]; then
    bash "$ROOT/scripts/generate_sample.sh" --out "$LOG_FILE" --lines 100000
else
    die "配置的日志不存在: $LOG_FILE；请放入真实日志或修改 LOG_FILE"
fi
log '初始化完成；样例数据仅用于教学，替换日志后请重新分析'
