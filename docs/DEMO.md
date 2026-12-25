# 八分钟演示与问答

## 演示时间分配

| 时间 | 操作 | 讲解重点 |
|---|---|---|
| 0:00–0:45 | git log、目录、README | 五个入口和三条部署命令，说明真实提交来源 |
| 0:45–1:30 | init 连跑两次、比对 .env 哈希 | mkdir -p 和不覆盖配置；随机密钥只首次生成 |
| 1:30–3:00 | analyze、打开两个报表、手工核对 | 12 行固定样本先核对，再展示十万行样例 |
| 3:00–5:00 | deploy、compose ps、浏览器访问 | 非 root、一个端口、健康检查、离线构建 |
| 5:00–6:15 | docker stop、check、echo $?、alert.log | 故障检测与日志可追溯 |
| 6:15–7:15 | inspect Mounts、restart、哈希比对 | 输入日志与输出报告都在宿主机持久保存 |
| 7:15–8:00 | 总结三个设计取舍 | 脚本职责、单 web 容器、阈值与边界 |

上述是演示安排，不是测得的运行耗时。提前完成镜像导入、依赖和端口检查；不在八分钟里下载安装软件。中途不切换 PPT。

## 核心操作

```bash
git log --oneline -5
./init.sh
sha256sum .env
./init.sh
sha256sum .env
./analyze.sh --log tests/fixtures/access.log --top 3 --out out-demo
cat out-demo/summary.csv
./deploy.sh
docker compose ps
docker compose exec web whoami
cid=$(docker compose ps -q web)
docker stop "$cid"
./check.sh
echo $?                  # 必须紧接 check，正常预期为 1
tail -n 5 .state/alert.log
docker start "$cid"
docker inspect --format '{{json .Mounts}}' "$cid"
```

## 问答准备

1. **为什么分脚本**：初始化、分析、部署、巡检、定时管理分别有不同输入和副作用。分析不需要 Docker，可单独测试；部署负责协调，不重复编写统计逻辑。
2. **为什么只用一个容器**：业务是日志文本到静态报告，没有关系数据读写需求。数据库是课设选做项；强加数据库会增加状态、凭据、备份和健康依赖的解释成本。
3. **为什么定 80 和 90**：这是课程给定验收阈值。代码用严格大于判断，所以恰好 80% 或 90% 不告警；实际生产阈值应按资源规模和历史波动调整。
4. **第二次为什么不覆盖 .env**：先检查文件存在，再用临时文件和不覆盖的硬链接发布；并发创建时只让一个初始化成功创建配置。
5. **为什么非 root 能启动 Nginx**：内部端口来自 `.env` 且不低于 1024；pid、临时目录都放在可写 tmpfs；不写默认的受保护路径。
6. **healthcheck 检查什么**：容器内 wget 请求 `/healthz`。它证明 HTTP 进程可响应；部署再请求首页证明报告可读。Docker healthy 和 running 是两回事。
7. **为什么用 wget**：教学所用 nginx Alpine 镜像提供 BusyBox wget，避免为 curl 增加构建联网步骤；目标镜像仍应通过集成测试确认。
8. **depends_on 是否保证数据库就绪**：只有启动顺序不足以保证就绪；有数据库时需要健康检查与 `condition: service_healthy`。本版无 db，因此不配置无意义的 depends_on。
9. **cron 为什么使用绝对路径**：cron 的工作目录和 PATH 不同于交互终端；生成任务写入绝对路径并重定向日志。脚本本身也用 BASH_SOURCE 找根目录。
10. **down 与 down -v 的区别**：后者还会移除 Compose 管理的卷。本项目以宿主绑定目录存数据，回滚仍不使用 -v，避免未来扩展后误删卷。
11. **gzip 如何处理**：根据扩展名用 gzip -cd 输入解析器；pipefail 让解压损坏被当作失败，不发布半份报告。
12. **回滚恢复什么**：上次成功版本的镜像引用、解析后的 Compose 配置、Nginx 配置、环境和之前的报告。首次失败则清理本次服务；原始日志不删除。
13. **如何防止日志内容变成网页脚本**：URL 在写 HTML 前转义特殊字符，不拼接为可执行脚本。CSV 对公式开头字符增加文本前缀。
14. **为什么有模拟测试**：本地 Windows 没有 Docker daemon，模拟测试只能证明分支处理；真实容器测试脚本必须到 Ubuntu 再运行。不能将模拟结果当作现场验收。

## 录屏

在 Ubuntu 完成实测后，按上面的六步录制 8 分钟演示，录入终端与浏览器。成员应练习并能够解释本人负责的代码。录屏尚待目标环境运行后补齐。
