#!/usr/bin/env bash
set -Eeuo pipefail
# shellcheck source=lib/common.sh
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/lib/common.sh"
usage() { echo '用法: ./analyze.sh --log FILE[.gz] --top N --out DIR [--help]'; }
input='' top='' out=''
while (( $# )); do
    case $1 in
        --help) usage; exit 0 ;;
        --log|--top|--out)
            (( $# >= 2 )) && [[ $2 != --* && -n $2 ]] || usage_error "$1 缺少值"
            case $1 in --log) input=$2;; --top) top=$2;; --out) out=$2;; esac
            shift 2 ;;
        *) usage_error "未知参数: $1" ;;
    esac
done
[[ -n $input && -n $top && -n $out ]] || usage_error '必须提供 --log、--top、--out'
if ! positive "$top" || (( top > 1000 )); then usage_error '--top 必须为 1..1000'; fi
[[ -f $input && -r $input ]] || die "日志不存在或不可读: $input"
for cmd in awk sort sed mktemp; do need "$cmd"; done
mkdir -p -- "$out"
out=$(cd -- "$out" && pwd)
input=$(cd -- "$(dirname -- "$input")" && printf '%s/%s' "$PWD" "$(basename -- "$input")")
mkdir "$out/.analyze.lock" 2>/dev/null || die '已有分析任务运行；若进程已退出，确认后删除输出目录中的 .analyze.lock'
stage=
cleanup() { [[ -z $stage ]] || rm -rf -- "$stage"; rmdir "$out/.analyze.lock"; }
trap cleanup EXIT
trap 'log "日志分析失败（行 $LINENO）；旧报告保留"' ERR
stage=$(mktemp -d "$out/.stage.XXXXXX")
read_log() { if [[ $input == *.gz ]]; then need gzip; gzip -cd -- "$input"; else cat -- "$input"; fi; }
read_log | awk -v dir="$stage" -f "$ROOT/lib/analyze.awk"
sort -t $'\t' -k1,1nr -k2,2 "$stage/urls.tsv" | sed -n "1,${top}p" > "$stage/top.tsv"
sort -t $'\t' -k1,1 "$stage/status.tsv" -o "$stage/status.tsv"
sort -t $'\t' -k1,1 "$stage/hours.tsv" -o "$stage/hours.tsv"
awk -v dir="$stage" -v top="$top" -v created="$(date -u '+%FT%TZ')" -f "$ROOT/lib/render.awk"
chmod 644 "$stage/report.md" "$stage/summary.csv" "$stage/index.html" "$stage/errors.tsv"
for file in report.md summary.csv index.html errors.tsv; do mv -f -- "$stage/$file" "$out/$file"; done
log "分析完成: $out/report.md、summary.csv、index.html；原始日志未改动"
