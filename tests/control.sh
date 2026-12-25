#!/usr/bin/env bash
# Control-flow simulation. These tests DO NOT establish Docker runtime success.
set -Eeuo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
[[ $# == 0 ]] || { echo '用法: bash tests/control.sh（模拟外部命令）'; [[ ${1:-} == --help ]] && exit 0; exit 2; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
project="$tmp/project with 'quotes'"
mkdir -p "$project" "$tmp/bin" "$tmp/mock"
tar -C "$ROOT" --exclude=.git --exclude=.env --exclude=.state --exclude=out -cf - . | tar -C "$project" -xf -
export MOCK_DIR="$tmp/mock"
export PATH="$tmp/bin:$PATH"
cat > "$tmp/bin/docker" <<'STUB'
#!/usr/bin/env bash
set -eu
[[ ${MOCK_DOCKER_UNAVAILABLE:-0} == 0 ]] || exit 1
case "$1" in
    info|tag) exit 0;;
    image) if [[ $* == *--format* ]]; then echo 42000000; fi; exit 0;;
    inspect) cat "$MOCK_DIR/state"; exit 0;;
esac
[[ $1 == compose ]] || exit 1
shift; file=''
while (( $# )); do
    case $1 in --project-directory|--env-file|-p) shift 2;; -f) file=$2; shift 2;; *) break;; esac
done
case $1 in
    version) echo 'SIMULATED Compose v2';;
    config) [[ ${2:-} == --quiet ]] || printf 'services:\n  web:\n    image: simulation-only\n';;
    build) [[ ${MOCK_FAIL:-} != build ]];;
    ps) [[ ! -f $MOCK_DIR/state ]] || echo mock-web;;
    up)
        if [[ $file == */current.yml ]]; then echo 'running healthy' > "$MOCK_DIR/state"
        elif [[ ${MOCK_FAIL:-} == up ]]; then echo 'exited unhealthy' > "$MOCK_DIR/state"; exit 1
        else echo 'running healthy' > "$MOCK_DIR/state"; fi;;
    down) rm -f "$MOCK_DIR/state";;
    logs) echo 'SIMULATED container logs';;
    *) exit 1;;
esac
STUB
cat > "$tmp/bin/crontab" <<'STUB'
#!/usr/bin/env bash
set -eu
if [[ $1 == -l ]]; then
    if [[ -f $MOCK_DIR/cron ]]; then cat "$MOCK_DIR/cron"; else echo 'no crontab for test' >&2; exit 1; fi
else cp "$1" "$MOCK_DIR/cron"; fi
STUB
cat > "$tmp/bin/curl" <<'STUB'
#!/usr/bin/env bash
[[ ${MOCK_HTTP_FAIL:-0} == 0 ]]
STUB
cat > "$tmp/bin/df" <<'STUB'
#!/usr/bin/env bash
printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/test 100 80 20 %s%% /\n' "${MOCK_DISK:-80}"
STUB
cat > "$tmp/bin/free" <<'STUB'
#!/usr/bin/env bash
printf ' total used free shared buff/cache available\nMem: 100 90 1 0 9 %s\n' "${MOCK_AVAILABLE:-10}"
STUB
chmod +x "$tmp/bin/"*
passed=0
ok() { passed=$((passed+1)); echo "PASS simulation $passed: $1"; }
fail_expected() { local code=0; "$@" > "$tmp/fail.log" 2>&1 || code=$?; [[ $code == 1 ]] || { cat "$tmp/fail.log"; echo "expected 1 got $code"; exit 1; }; }
bash "$project/init.sh" >/dev/null
cp "$project/.env" "$tmp/env.before"
bash "$project/init.sh" > "$tmp/init.log" 2>&1
cmp "$project/.env" "$tmp/env.before"
grep -q '已存在，跳过' "$tmp/init.log"
ok '初始化两次不覆盖配置与日志（Docker 命令模拟）'
printf '0 1 * * * echo user-job\n' > "$MOCK_DIR/cron"
bash "$project/schedule.sh" --install
bash "$project/schedule.sh" --install
[[ $(grep -c '^# BEGIN LOGOPS' "$MOCK_DIR/cron") == 1 ]]
grep -q 'echo user-job' "$MOCK_DIR/cron"
ok 'cron 重复安装不重复，保留用户任务及带引号路径'
export MOCK_DOCKER_UNAVAILABLE=1
fail_expected bash "$project/init.sh"
unset MOCK_DOCKER_UNAVAILABLE
ok 'Docker 不可用时明确退出 1'
export MOCK_FAIL=up
fail_expected bash "$project/deploy.sh"
[[ ! -f $MOCK_DIR/state && ! -f $project/.state/current.yml ]]
unset MOCK_FAIL
ok '首次部署失败清理新容器，不生成成功快照'
bash "$project/deploy.sh" > "$tmp/deploy.log" 2>&1
[[ -f $project/.state/current.yml && -s $project/out/summary.csv ]]
cp "$project/.state/current.yml" "$tmp/current.before"
cp "$project/out/summary.csv" "$tmp/report.before"
ok '成功部署保存配置快照与报告（外部服务模拟）'
export MOCK_FAIL=build
fail_expected bash "$project/deploy.sh"
cmp "$project/.state/current.yml" "$tmp/current.before"
[[ $(cat "$MOCK_DIR/state") == 'running healthy' ]]
ok '构建失败不替换已运行服务'
export MOCK_FAIL=up
fail_expected bash "$project/deploy.sh"
[[ $(cat "$MOCK_DIR/state") == 'running healthy' ]]
grep -q '回滚完成' "$tmp/fail.log"
unset MOCK_FAIL
ok '新服务启动失败恢复上次成功快照'
printf 'broken\n' > "$project/data/logs/access.log"
fail_expected bash "$project/deploy.sh"
cmp "$project/out/summary.csv" "$tmp/report.before"
grep -q '回滚完成' "$tmp/fail.log"
ok '部署后分析失败恢复服务并保留原报告'
bash "$project/check.sh"
ok '磁盘恰好 80%、内存恰好 90% 不告警'
export MOCK_DISK=81 MOCK_AVAILABLE=9
fail_expected bash "$project/check.sh"
grep -q 'ALERT' "$tmp/fail.log"
unset MOCK_DISK MOCK_AVAILABLE
echo 'exited healthy' > "$MOCK_DIR/state"
fail_expected bash "$project/check.sh"
grep -q 'web 状态异常' "$project/.state/alert.log"
ok '阈值超限及停止容器均 exit 1 并留告警'
bash "$project/schedule.sh" --remove
[[ $(cat "$MOCK_DIR/cron") == '0 1 * * * echo user-job' ]]
ok '卸载仅移除本项目定时任务'
printf 'RESULT: %s simulated control checks passed; live Docker still required\n' "$passed"
