#!/usr/bin/env bash
set -Eeuo pipefail
# shellcheck source=lib/common.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"
usage() { echo '用法: ./schedule.sh --print|--install|--remove|--run-report|--help'; }
(( $# == 1 )) || usage_error '请选择一个操作'
[[ $1 != --help ]] || { usage; exit 0; }
case $1 in --print|--install|--remove|--run-report) action=$1;; *) usage_error '未知操作';; esac
load_env
mkdir -p "$ROOT/.state"
if [[ $action == --run-report ]]; then
    if bash "$ROOT/analyze.sh" --log "$LOG_FILE" --top "$TOP_N" --out "$ROOT/out"; then exit 0; fi
    log 'ALERT: 定时报告生成失败，旧报告保留'
    printf '[%s] scheduled report failed\n' "$(date '+%FT%T%z')" >> "$ROOT/.state/alert.log"
    exit 1
fi
[[ $ROOT != *$'\n'* && $ROOT != *'%'* ]] || die 'cron 不支持项目路径包含换行或 %'
quote() { local v=${1//\'/\'\\\'\'}; printf "'%s'" "$v"; }
begin="# BEGIN LOGOPS $COMPOSE_PROJECT_NAME"
end="# END LOGOPS $COMPOSE_PROJECT_NAME"
block() {
    printf '%s\n' "$begin"
    printf '5 0 * * * /bin/bash %s --run-report >> %s 2>&1\n' "$(quote "$ROOT/schedule.sh")" "$(quote "$ROOT/.state/cron.log")"
    printf '*/5 * * * * /bin/bash %s >> %s 2>&1\n' "$(quote "$ROOT/check.sh")" "$(quote "$ROOT/.state/cron.log")"
    printf '%s\n' "$end"
}
if [[ $action == --print ]]; then block; exit 0; fi
need crontab
tmp=$(mktemp -d "$ROOT/.state/cron.XXXXXX")
trap 'rm -rf -- "$tmp"' EXIT
if ! crontab -l > "$tmp/old" 2> "$tmp/error"; then
    grep -qi 'no crontab for' "$tmp/error" || { cat "$tmp/error" >&2; die '无法读取当前用户 crontab'; }
    : > "$tmp/old"
fi
awk -v begin="$begin" -v end="$end" '$0==begin{skip=1;next} $0==end{skip=0;next} !skip{print}' "$tmp/old" > "$tmp/new"
if [[ $action == --install ]]; then block >> "$tmp/new"; fi
crontab "$tmp/new"
log "定时任务已更新: $action（仅替换本项目标记区块）；请确保 cron 服务正在运行"
