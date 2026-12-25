# 课程设计验收清单

以课程文档 8.1 的 14 项为准。执行者、日期、Ubuntu 版本、Docker/Compose 版本、机器配置和测得时间应在现场补录。未运行项不得填写“通过”。

| 编号 | 验收内容 | 操作和判定 | 当前证据 |
|---:|---|---|---|
| 1 | 仓库可 clone | 从交付仓库 clone 到新目录，按 README 三条命令运行 | 本地 Git 与文件完整性检查；Ubuntu 复现待做 |
| 2 | 初始化幂等 | `sha256sum .env`，再运行 init，比对哈希并检查“已存在，跳过” | 控制流模拟已验证；真实依赖环境待做 |
| 3 | 缺依赖提示 | 在隔离测试环境隐藏 Docker，运行 init，明确报错且退出 1 | Docker 不可用分支模拟已验证 |
| 4 | 分析参数 | `./analyze.sh --help`；不带参数运行后 `echo $?` 为 2 | 真实 Bash 测试 |
| 5 | 指标准确 | 固定样本手工核对总数 12、IP 5、5xx 3，并抽查 URL/小时 | 真实 Bash 测试 |
| 6 | 报表完整 | 打开 `report.md`、UTF-8 导入 `summary.csv`，查看六类指标 | 报告实际生成；Excel 操作待现场 |
| 7 | 镜像可用 | `docker images`；`curl -f http://127.0.0.1:$WEB_PORT/` | 真实 Docker 待做 |
| 8 | 非 root | `docker compose exec web whoami`，应为 nginx | 真实 Docker 待做 |
| 9 | 健康检查 | `docker compose ps` 应显示 healthy | 配置校验通过；运行待做 |
| 10 | 持久化 | 记录日志/报告哈希，restart 后比对；inspect Mounts | 真实 Docker 待做 |
| 11 | 巡检告警 | 停 web；check 返回 1，`.state/alert.log` 新增记录 | 控制流模拟已验证；真实故障待做 |
| 12 | 一键部署 | 基础镜像和依赖就绪，`time ./deploy.sh`，小于 10 分钟 | 真实 Docker 计时待做 |
| 13 | 讲解三个取舍 | 分脚本、分容器、定阈值，参考答辩稿 | 材料已准备，现场回答待做 |
| 14 | 组员应答 | 每个人解释自己模块的关键代码和异常路径 | 个人信息与现场回答待补 |

## 手工核对命令

```bash
LOG=tests/fixtures/access.log
wc -l < "$LOG"                                       # 12
awk '{print $1}' "$LOG" | sort -u | wc -l             # 5
awk '$9 ~ /^5[0-9][0-9]$/ {n++} END {print n+0}' "$LOG" # 3
awk '{print $7}' "$LOG" | sort | uniq -c | sort -k1,1nr -k2,2
awk '{n[$9]++} END {for(s in n) print s,n[s]}' "$LOG" | sort
awk '{print $4}' "$LOG" | cut -c2-15 | sort | uniq -c
```

简单取列命令仅用于本项目固定格式样本的手工核对。正式解析器还检查引号分段、状态码和时间字段。不要把简单取列对任意日志格式都适用作为答辩结论。

## 现场截图清单

保留真实终端截图：版本与 git log、init 连跑两次、六类指标、镜像体积、whoami、healthy、浏览器页面、停容器后的退出码和告警、Mounts、重启前后哈希、失败回滚。现有 `docs/evidence/` 中的分析页面截图仅证明本地静态报告展示，不证明 Docker 运行。
