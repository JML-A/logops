# 本次验证记录

验证日期：2026-12-16。宿主为 Windows，使用下载到工作目录的 Git for Windows 便携 Bash 运行脚本；该环境不等同于 Ubuntu。当前没有 Docker daemon，也没有可用 WSL 发行版。

| 项目 | 实际结果 | 证据 |
|---|---|---|
| Bash 功能测试 | 17 组通过，退出码 0 | [原始输出](evidence/unit-tests.txt) |
| 控制流程模拟 | 11 组通过，退出码 0；Docker、cron、资源信息均为替身命令 | [原始输出](evidence/control-tests.txt) |
| ShellCheck v0.12.0 | 11 个 Shell 文件，退出码 0 | [检查记录](evidence/shellcheck.txt) |
| Compose v2.24.7 | config --quiet 退出码 0，无 daemon 参与 | [检查记录](evidence/compose-config.txt) |
| 十万行样例分析 | 100000 请求、1000 IP、5000 条 5xx，与生成规则一致 | [实际 CSV](../samples/report/summary.csv) |
| 静态页面检查 | 1280px 和 390px 宽度无横向溢出，三个总量显示正确 | [截图](evidence/report-preview.png) |
| 真实 Docker 集成测试 | 未执行 | 在 Ubuntu 上运行 tests/integration.sh |

17 组功能检查覆盖五个入口帮助、缺参、非法 top、文件不存在、固定样本总数、TOP 排序、状态/小时趋势、5xx 明细、空日志、坏行保留旧报告、gzip 等价、无结尾换行、坏 gzip、混合时区、HTML 转义、并发锁和十万行样本。

11 组模拟检查覆盖初始化幂等、cron 去重与保留已有任务、Docker 不可用、首次部署失败清理、成功快照、构建失败不替换、启动失败回滚、分析失败回滚、阈值边界、超阈值/停容器告警、cron 卸载。模拟命令不调用真实 Docker，不声称验证了真实镜像、Nginx 或 daemon。

尚待真实验证：镜像构建与 <300MB、容器非 root、healthy、HTTP 可访问、重启持久化、停容器告警、配置故障后的真实回滚、cron 服务调度、十分钟内完成部署、教师指定干净环境复现。验收截图和演示录屏需要在这些操作实际发生后保存。

复现命令见 README 和 ACCEPTANCE。原始输出中的临时路径是测试实际运行路径，不要求它们在交付机器继续存在。

## 真实 Docker 验证（阿里云 ECS，2026-12-26）

- 环境：Ubuntu 24.04.5，Docker Compose v5.8.0，2 vCPU / 2 GiB，从 GitHub clone 开始
- init.sh 连跑两次：首次生成 .env（600）与 100000 行日志，第二次"已存在，跳过"
- analyze.sh：total_requests=100000、unique_ips=1000、errors_5xx=5000，与样例口径一致
- deploy.sh：构建镜像 74MB（<300MB），容器 healthy，页面 /healthz 200，首页 UTF-8 正常
- 故障演练：docker stop 后 check.sh exit 1 且 .state/alert.log 有记录；重启后恢复 exit 0
- 持久化：docker inspect Mounts 显示 data/logs、conf、out 三条只读挂载生效
- tests/integration.sh：通过
