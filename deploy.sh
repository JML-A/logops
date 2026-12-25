#!/usr/bin/env bash
set -Eeuo pipefail
# shellcheck source=lib/common.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"
usage() { echo '用法: ./deploy.sh [--help]  构建→启动→健康检查→报表→cron；失败恢复上次部署'; }
[[ ${1:-} == --help && $# == 1 ]] && { usage; exit 0; }
(( $# == 0 )) || usage_error '不接受额外参数'
bash "$ROOT/init.sh"
load_env
for cmd in curl crontab; do need "$cmd"; done
mkdir "$ROOT/.state/deploy.lock" 2>/dev/null || die '已有部署运行；确认进程退出后才可删除 .state/deploy.lock'
trap 'rmdir "$ROOT/.state/deploy.lock"' EXIT
release="$ROOT/.state/releases/$(date -u '+%Y%m%dT%H%M%S')-$$"
mkdir -p "$release/conf"
cp "$ROOT/conf/nginx.conf.template" "$release/conf/"
export CONF_DIR="$release/conf"
LOGOPS_IMAGE="$COMPOSE_PROJECT_NAME-web:build-$(date -u '+%Y%m%d%H%M%S')-$$"
export LOGOPS_IMAGE
changed=0
reports_changed=0
mkdir "$release/reports-before"
for file in report.md summary.csv index.html errors.tsv; do
    if [[ -f $ROOT/out/$file ]]; then cp "$ROOT/out/$file" "$release/reports-before/$file"; fi
done
dc() { docker compose --project-directory "$ROOT" -p "$COMPOSE_PROJECT_NAME" -f "$release/compose.yml" "$@"; }
rollback() {
    local code=$1 oldcid file
    trap - ERR INT TERM
    set +e
    log "部署失败，退出码 $code；详细日志: $ROOT/.state/deploy.log"
    if (( reports_changed )); then
        for file in report.md summary.csv index.html errors.tsv; do
            if [[ -f $release/reports-before/$file ]]; then cp "$release/reports-before/$file" "$ROOT/out/$file"; else rm -f "$ROOT/out/$file"; fi
        done
    fi
    if (( changed )); then
        if [[ -f $ROOT/.state/current.yml ]]; then
            if [[ -f $ROOT/.state/current.env ]]; then cp "$ROOT/.state/current.env" "$ROOT/.env"; fi
            log '恢复上一次成功部署的镜像和配置'
            if docker compose --project-directory "$ROOT" -p "$COMPOSE_PROJECT_NAME" -f "$ROOT/.state/current.yml" up -d --no-build --pull never --force-recreate; then
                oldcid=$(docker compose -p "$COMPOSE_PROJECT_NAME" -f "$ROOT/.state/current.yml" ps -a -q web)
                if [[ -n $oldcid ]] && wait_healthy "$oldcid" "$HEALTH_TIMEOUT"; then log '回滚完成，旧版本 healthy'; else log 'ERROR: 回滚后服务未恢复健康，需人工排查'; fi
            else log 'ERROR: 回滚命令失败，需人工排查'; fi
        else
            log '首次部署失败，清理本次容器及网络，保留日志和报告'
            dc down || log 'ERROR: 首次部署清理失败'
        fi
    else log '尚未替换容器，现有服务保持原状态'; fi
    printf '[%s] deploy failed code=%s\n' "$(date '+%FT%T%z')" "$code" >> "$ROOT/.state/alert.log"
    exit "$code"
}
trap 'rollback $?' ERR
trap 'rollback 130' INT
trap 'rollback 143' TERM
exec > >(tee -a "$ROOT/.state/deploy.log") 2>&1
docker image inspect "$BASE_IMAGE" >/dev/null 2>&1 || { log "缺少离线基础镜像 $BASE_IMAGE；请先 docker load 或在联网准备阶段 pull"; false; }
compose config > "$release/compose.yml"
dc config --quiet
dc build
size=$(docker image inspect --format '{{.Size}}' "$LOGOPS_IMAGE")
if [[ ! $size =~ ^[0-9]+$ ]] || (( size >= 300000000 )); then log "镜像大小不满足 <300MB: $size bytes"; false; fi
changed=1
dc up -d --no-build --pull never
cid=$(dc ps -a -q web)
if [[ -z $cid ]] || ! wait_healthy "$cid" "$HEALTH_TIMEOUT"; then dc logs --tail 80 web; log '等待 healthy 超时或容器已退出'; false; fi
reports_changed=1
bash "$ROOT/analyze.sh" --log "$LOG_FILE" --top "$TOP_N" --out "$ROOT/out"
host=$BIND_ADDRESS; [[ $host != 0.0.0.0 ]] || host=127.0.0.1
curl --noproxy '*' -fsS --max-time 5 "http://$host:$WEB_PORT/" >/dev/null
bash "$ROOT/schedule.sh" --install
docker tag "$LOGOPS_IMAGE" "$WEB_IMAGE"
cp "$release/compose.yml" "$ROOT/.state/current.next.yml"
cp "$ROOT/.env" "$ROOT/.state/current.env"
chmod 600 "$ROOT/.state/current.env"
mv -f "$ROOT/.state/current.next.yml" "$ROOT/.state/current.yml"
trap - ERR INT TERM
log "部署成功；镜像 $size bytes；访问 http://$host:$WEB_PORT/"
log "其他电脑访问时将 $host 替换为服务器地址；仅一个端口 $WEB_PORT"
