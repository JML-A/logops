# 课程设计验收清单

以课程文档 8.1 的 14 项为准。2026-12-26 已在阿里云 ECS（Ubuntu 24.04.5、Docker Compose v5.8.0、2 vCPU / 2 GiB）从 GitHub clone 开始完成第 1–12 项真实环境验证；第 13、14 项为现场答辩项。未运行项不填写“通过”。

| 编号 | 验收内容 | 操作和判定 | 当前证据 |
|---:|---|---|---|
| 1 | 仓库可 clone | 从交付仓库 clone 到新目录，按 README 三条命令运行 | 2026-12-26 ECS 实测 clone 成功，48 文件完整，git log 可展示 |
| 2 | 初始化幂等 | `sha256sum .env`，再运行 init，比对哈希并检查“已存在，跳过” | 2026-12-26 ECS 实测连跑两次，第二次输出“已存在，跳过”，.env 未重建 |
| 3 | 缺依赖提示 | 在隔离测试环境隐藏 Docker，运行 init，明确报错且退出 1 | Docker 不可用分支模拟已验证（control.sh 11/11 通过） |
| 4 | 分析参数 | `./analyze.sh --help`；不带参数运行后 `echo $?` 为 2 | 真实 Bash 测试（unit.sh 17/17 覆盖 --help 与缺参 exit 2） |
| 5 | 指标准确 | 固定样本手工核对总数 12、IP 5、5xx 3，并抽查 URL/小时 | 真实 Bash 测试；2026-12-26 ECS 十万行样本 100000/1000/5000 与生成口径一致 |
| 6 | 报表完整 | 打开 `report.md`、UTF-8 导入 `summary.csv`，查看六类指标 | 2026-12-26 ECS 实测生成 report.md、summary.csv、errors.tsv、index.html；Excel 导入待现场 |
| 7 | 镜像可用 | `docker images`；`curl -f http://127.0.0.1:$WEB_PORT/` | 2026-12-26 ECS 实测镜像 74MB（<300MB），curl 首页 200 |
| 8 | 非 root | `docker compose exec web whoami`，应为 nginx | 2026-12-26 ECS 实测 uid=101(nginx) |
| 9 | 健康检查 | `docker compose ps` 应显示 healthy | 2026-12-26 ECS 实测 compose ps 显示 Up (healthy) |
| 10 | 持久化 | 记录日志/报告哈希，restart 后比对；inspect Mounts | 2026-12-26 ECS 实测 Mounts 三条只读挂载生效，容器重启后恢复 healthy；哈希比对可现场补录 |
| 11 | 巡检告警 | 停 web；check 返回 1，`.state/alert.log` 新增记录 | 2026-12-26 ECS 实测停容器后 exit 1，alert.log 新增“web 状态异常”记录 |
| 12 | 一键部署 | 基础镜像和依赖就绪，`time ./deploy.sh`，小于 10 分钟 | 2026-12-26 ECS 实测 deploy 全流程约 10 秒，远小于 10 分钟 |
| 13 | 讲解三个取舍 | 分脚本、分容器、定阈值，参考答辩稿 | 材料已准备，现场回答待做 |
| 14 | 组员应答 | 每个人解释自己模块的关键代码和异常路径 | 分工表已填写（逯佳明、钱震）；现场回答待做 |

## 手工核对命令

```bash
LOG=tests/fixtures/access.log
wc -l < "$LOG"                                       # 12
awk '{print $1}' "$LOG" | sort -u | wc -l             # 5
awk '$9 ~ /^5[0-9][0-9]$/ {n++} END {print n+0}' "$LOG" # 3
awk '{print $7}' "$LOG" | sort | uniq -c | sort -k1,1nr -k2,2
awk '{n[$9]++} END {for(s in n) print s,n[s]}' "$LOG" | sort
awk '{print $4}' "$LOG" | cut -c2-15 | sort | uniq -c
