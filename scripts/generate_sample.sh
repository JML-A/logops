#!/usr/bin/env bash
set -Eeuo pipefail
usage() { echo '用法: generate_sample.sh --out PATH --lines N [--help]（不覆盖已有日志）'; }
dest='' count=''
while (( $# )); do
    case $1 in
        --help) usage; exit 0 ;;
        --out|--lines) (( $# >= 2 )) || { usage >&2; exit 2; }; if [[ $1 == --out ]]; then dest=$2; else count=$2; fi; shift 2 ;;
        *) usage >&2; exit 2 ;;
    esac
done
[[ -n $dest && $count =~ ^[1-9][0-9]{0,6}$ ]] || { usage >&2; exit 2; }
[[ ! -e $dest ]] || { echo "已存在，跳过: $dest" >&2; exit 0; }
mkdir -p -- "$(dirname -- "$dest")"
tmp=$(mktemp "${dest}.XXXXXX")
trap 'rm -f -- "$tmp"' EXIT
awk -v n="$count" 'BEGIN {
  for (i=0;i<n;i++) {
    ip=i%1000; status=(i%100<5 ? 500+(i%3) : (i%100<15 ? 404 : 200));
    printf "10.0.%d.%d - - [01/Nov/2026:%02d:%02d:%02d +0800] \"GET /page/%02d HTTP/1.1\" %d 512 \"-\" \"logops-synthetic/1.0\"\n", int(ip/250),ip%250+1,i%24,int(i/24)%60,int(i/1440)%60,i%20,status;
  }
}' > "$tmp"
chmod 644 "$tmp"
ln "$tmp" "$dest" || { echo "无法创建日志: $dest" >&2; exit 1; }
printf '已生成 %s 行教学样例: %s\n' "$count" "$dest" >&2
