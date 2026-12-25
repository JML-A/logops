#!/usr/bin/env bash
# Run on Ubuntu 22.04 with Docker, Compose v2, cron and the base image prepared.
set -Eeuo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
usage() { echo '用法: bash tests/integration.sh [--help]（独立临时项目，需真实 Docker）'; }
[[ ${1:-} == --help ]] && { usage; exit 0; }
(( $# == 0 )) || { usage >&2; exit 2; }
for tool in docker curl crontab ss; do command -v "$tool" >/dev/null || { echo "缺少 $tool" >&2; exit 1; }; done
tmp=$(mktemp -d)
mkdir "$tmp/project"
tar -C "$ROOT" --exclude=.git --exclude=.env --exclude=.state --exclude=out -cf - . | tar -C "$tmp/project" -xf -
project="$tmp/project"
cleanup() {
    if [[ -f $project/.env ]]; then
        (cd "$project" && bash schedule.sh --remove && docker compose down) || true
    fi
    # Leave files for inspection; no volumes or other projects are deleted.
    echo "测试文件保留: $tmp"
}
trap cleanup EXIT
cd "$project"
bash init.sh
project_name="logops-test-$$"
port=18080
while ss -H -ltn | awk -v port="$port" '$4 ~ (":" port "$"){found=1} END{exit !found}'; do port=$((port+1)); done
sed -i "s/^COMPOSE_PROJECT_NAME=.*/COMPOSE_PROJECT_NAME=$project_name/;s/^WEB_IMAGE=.*/WEB_IMAGE=$project_name-web:local/;s/^WEB_PORT=.*/WEB_PORT=$port/" .env
docker compose config --quiet
before=$(sha256sum .env)
bash init.sh
[[ $(sha256sum .env) == "$before" ]]
bash deploy.sh
cid=$(docker compose ps -q web)
[[ $(docker exec "$cid" id -u) != 0 ]]
curl --noproxy '*' -fsS "http://127.0.0.1:$port/healthz"
curl --noproxy '*' -fsS "http://127.0.0.1:$port/" > "$tmp/page.html"
[[ $(docker inspect --format '{{.State.Health.Status}}' "$cid") == healthy ]]
sha256sum data/logs/access.log out/report.md out/summary.csv > "$tmp/before.sha256"
docker compose restart web
# shellcheck source=lib/common.sh
source "$project/lib/common.sh"
wait_healthy "$cid" 120
sha256sum --check "$tmp/before.sha256"
docker stop "$cid"
rc=0
bash check.sh || rc=$?
[[ $rc == 1 && -s .state/alert.log ]]
docker start "$cid"
wait_healthy "$cid" 120
# Deliberately break Nginx config, then verify actual rollback.
printf '\ninvalid_directive_for_rollback;\n' >> conf/nginx.conf.template
rc=0
bash deploy.sh || rc=$?
[[ $rc != 0 ]]
cid=$(docker compose ps -q web)
wait_healthy "$cid" 120
curl --noproxy '*' -fsS "http://127.0.0.1:$port/" >/dev/null
docker inspect --format '{{json .Mounts}}' "$cid"
echo 'PASS LIVE: deployment, non-root, health, persistence, stopped-container alert, rollback'
