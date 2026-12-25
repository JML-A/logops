#!/usr/bin/env bash
set -Eeuo pipefail
ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
[[ $# == 0 ]] || { echo '用法: bash tests/unit.sh'; [[ ${1:-} == --help ]] && exit 0; exit 2; }
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
passed=0
ok() { passed=$((passed+1)); printf 'PASS %02d %s\n' "$passed" "$1"; }
expect_code() { local expected=$1; shift; local code=0; "$@" > "$tmp/stdout" 2> "$tmp/stderr" || code=$?; [[ $code == "$expected" ]] || { cat "$tmp/stderr" >&2; echo "expected exit=$expected actual=$code" >&2; exit 1; }; }
analyze=(bash "$ROOT/analyze.sh")
for script in init analyze check deploy schedule; do expect_code 0 bash "$ROOT/$script.sh" --help; done
ok '五个入口 --help'
expect_code 2 "${analyze[@]}"; ok '缺参退出 2'
expect_code 2 "${analyze[@]}" --log file --top 0 --out "$tmp/out"; ok '非法 top 退出 2'
expect_code 1 "${analyze[@]}" --log "$tmp/missing" --top 3 --out "$tmp/out"; ok '缺失文件退出 1'
"${analyze[@]}" --log "$ROOT/tests/fixtures/access.log" --top 3 --out "$tmp/report with spaces"
csv="$tmp/report with spaces/summary.csv"
grep -qx '"metric","total_requests","12"' "$csv"
grep -qx '"metric","unique_ips","5"' "$csv"
grep -qx '"metric","errors_5xx","3"' "$csv"
ok '固定样本总数 12 / IP 5 / 5xx 3'
grep -qx '"top_url","/","4"' "$csv"
grep -qx '"top_url","/course","4"' "$csv"
grep -qx '"top_url","/api","2"' "$csv"
[[ $(grep -c '^"top_url"' "$csv") == 3 ]]
ok 'TOP N 与并列排序'
grep -qx '"status","200","7"' "$csv"
grep -qx '"hour","2026-11-01T08:00+0800","3"' "$csv"
grep -qx '"hour","2026-11-02T00:00+0800","2"' "$csv"
[[ $(grep -c '^"hour"' "$csv") == 48 ]]
ok '状态码及跨日期小时趋势（补零）'
[[ $(wc -l < "$tmp/report with spaces/errors.tsv") == 3 ]]
ok '完整 5xx 明细'
: > "$tmp/empty.log"
"${analyze[@]}" --log "$tmp/empty.log" --top 10 --out "$tmp/empty"
grep -qx '"metric","total_requests","0"' "$tmp/empty/summary.csv"
ok '空日志输出零指标'
cp "$csv" "$tmp/before.csv"
printf 'malformed line\n' > "$tmp/bad.log"
expect_code 1 "${analyze[@]}" --log "$tmp/bad.log" --top 3 --out "$tmp/report with spaces"
cmp "$csv" "$tmp/before.csv"
ok '坏行明确失败且旧报表不变'
gzip -c "$ROOT/tests/fixtures/access.log" > "$tmp/input.gz"
"${analyze[@]}" --log "$tmp/input.gz" --top 3 --out "$tmp/gz"
cmp "$csv" "$tmp/gz/summary.csv"
ok 'gzip 输入与普通日志一致'
printf '192.0.2.1 - - [01/Nov/2026:01:00:00 +0800] "GET / HTTP/1.1" 200 0' > "$tmp/no-newline.log"
"${analyze[@]}" --log "$tmp/no-newline.log" --top 3 --out "$tmp/no-newline"
grep -qx '"metric","total_requests","1"' "$tmp/no-newline/summary.csv"
ok '无结尾换行的最后一条记录仍计数'
printf 'not gzip\n' > "$tmp/broken.gz"
expect_code 1 "${analyze[@]}" --log "$tmp/broken.gz" --top 3 --out "$tmp/report with spaces"
cmp "$csv" "$tmp/before.csv"
ok '压缩输入损坏时不发布报告'
cat "$ROOT/tests/fixtures/access.log" > "$tmp/mixed.log"
printf '192.0.2.1 - - [01/Nov/2026:01:00:00 +0000] "GET / HTTP/1.1" 200 0\n' >> "$tmp/mixed.log"
expect_code 1 "${analyze[@]}" --log "$tmp/mixed.log" --top 3 --out "$tmp/report with spaces"
ok '混合时区明确拒绝，避免合并错误'
printf '192.0.2.1 - - [01/Nov/2026:01:00:00 +0800] "GET /<script>alert(1)</script> HTTP/1.1" 500 0\n' > "$tmp/html.log"
"${analyze[@]}" --log "$tmp/html.log" --top 3 --out "$tmp/html"
if grep -q '<script>alert' "$tmp/html/index.html"; then echo 'unsafe HTML' >&2; exit 1; fi
grep -q '&lt;script&gt;' "$tmp/html/index.html"
ok '恶意 URL 转义，页面不执行日志内容'
mkdir "$tmp/empty/.analyze.lock"
expect_code 1 "${analyze[@]}" --log "$tmp/empty.log" --top 3 --out "$tmp/empty"
rmdir "$tmp/empty/.analyze.lock"
ok '并发锁拒绝第二个写入者'
bash "$ROOT/scripts/generate_sample.sh" --out "$tmp/sample.log" --lines 100000
"${analyze[@]}" --log "$tmp/sample.log" --top 10 --out "$tmp/large"
grep -qx '"metric","total_requests","100000"' "$tmp/large/summary.csv"
grep -qx '"metric","unique_ips","1000"' "$tmp/large/summary.csv"
grep -qx '"metric","errors_5xx","5000"' "$tmp/large/summary.csv"
ok '十万行样本总数、1000 IP 与 5000 个 5xx'
printf 'RESULT: %s checks passed\n' "$passed"
