# LogOps 日志分析服务

《Unix与Linux系统》课程设计。使用 Bash 与 awk 分析 Nginx 访问日志，使用非 root Nginx 容器展示报告，并由 cron 每日生成报告、每五分钟巡检。

## 1 项目简介

必做模块 M1–M5 均有对应实现。五个顶层入口为 `init.sh`、`analyze.sh`、`check.sh`、`deploy.sh`、`schedule.sh`；其中第五个脚本补充了原要求未单独命名的定时任务管理功能。选做包含静态报告看板与 Makefile。没有数据库，因此没有虚构 `depends_on` 或数据库备份功能。

交付验证状态见 [测试记录](docs/TEST_RESULTS.md)。Windows 上的 Bash 测试、命令模拟测试与 Compose 配置校验，不等同于 Ubuntu 上的真实容器验收。

## 2 架构与目录

```text
访问日志 data/logs/access.log
          │
          ▼
    analyze.sh + awk ───► out/report.md + summary.csv + errors.tsv + index.html
          ▲                                      │ 只读挂载
    cron 每日 00:05                              ▼
                                           Nginx web 容器
    check.sh ◄──── Docker 状态 + /healthz + 磁盘 + 内存
       │ cron 每 5 分钟
       ▼
    .state/alert.log
```

```text
logops/
├── init.sh / analyze.sh / check.sh / deploy.sh / schedule.sh
├── Dockerfile / compose.yml / .env.example / Makefile
├── lib/                   公共函数、awk 解析与报表渲染
├── container/start.sh     非 root Nginx 入口
├── conf/                  Nginx 模板、cron 示例
├── data/logs/             初始化时生成或放入访问日志，不入库
├── out/                   运行报告，不入库
├── .state/                告警、部署日志、版本快照、锁，不入库
├── scripts/               可重复生成样例日志
├── tests/                 固定样本、功能测试、控制流模拟、真实集成测试
├── samples/               教学样例与实际生成的示例报告
└── docs/                  设计报告、验收表、答辩稿、来源映射、测试证据
```

## 3 环境准备与部署

目标环境：Ubuntu 22.04、Docker Engine 24、Docker Compose v2。宿主机需要 Bash、awk、sed、grep、sort、uniq、cut、wc、gzip、curl、cron，以及 coreutils/util-linux/procps 提供的常用命令。`ss` 用于验收时检查端口。项目不依赖在线 API、CDN、Python 包或 Node 服务。

安装 Docker 的准备步骤可参考课程提供的 `实验素材_lab11/docker_install.sh`，不要在已经安装 Docker 的机器上重复执行安装脚本。以下命令在 Ubuntu 上检查准备情况：

```bash
docker version
docker compose version
docker info >/dev/null
command -v bash awk curl crontab ss
systemctl is-active cron
```

如果缺少宿主依赖，在准备环境阶段安装 `curl cron gawk gzip iproute2` 等所缺软件；启动 cron：`sudo systemctl enable --now cron`。当前用户必须能直接访问 Docker daemon。不要将项目初始化脚本整体用 sudo 运行，否则文件归属和定时任务用户会发生变化。

**镜像必须预先准备。** 为兼容实验素材，默认使用 `nginx:1.25-alpine`。可以在联网准备阶段拉取后导出，在验收机器导入：

```bash
# 联网准备机器
docker pull nginx:1.25-alpine
docker save -o nginx-base.tar nginx:1.25-alpine
# 离线验收机器
docker load -i nginx-base.tar
docker image inspect nginx:1.25-alpine >/dev/null
```

这是与课程离线素材一致的教学版本，不宣称是最新版本。换基础镜像后应重新跑集成测试。压缩包不包含大型 Docker 镜像；Docker 与系统依赖安装也不计入十分钟部署目标。

**拿到仓库后的三条操作命令**（已进入 `logops` 目录）：

```bash
chmod +x ./*.sh scripts/*.sh tests/*.sh
./init.sh
./deploy.sh
```

`init.sh` 首次生成十万行教学日志和权限为 600 的 `.env`。部署完成后，根据脚本打印的地址访问报告。默认宿主端口为 8080，可在首次部署前修改 `.env` 的 `WEB_PORT`。`HTTP_PORT` 是容器内部端口，必须至少为 1024；两个端口都来自 `.env`。仅暴露一个 HTTP 端口。

`.env` 只支持不带引号的 `KEY=value`，不支持命令或变量展开。`REPORT_PASSWORD` 是满足初始化要求生成的随机预留密钥；本版没有登录模块，它不会被用作网页访问密码，也不会写入镜像或网页。

从交付包保留完整历史地克隆：`git clone /path/to/logops.bundle /path/to/logops-demo`。压缩包中的 `logops/` 是源码快照；需要展示 git log 时，使用 bundle 克隆出的目录。提交到学校的 Git 平台后，将实际远程地址填入报告。

## 4 使用与维护

```bash
./init.sh                         # 再跑一次验证幂等
./analyze.sh --log data/logs/access.log --top 10 --out out
./check.sh                        # 正常 exit 0；异常 exit 1
./schedule.sh --print             # 查看绝对路径 cron 任务
./schedule.sh --install           # 只替换本项目任务块，不重复追加
./schedule.sh --remove            # 仅移除本项目任务块
docker compose ps
docker compose logs --tail 50 web
docker compose down              # 保留宿主日志、报告与部署快照
```

`deploy.sh` 会安装当前用户的 cron 任务：宿主机时区每日 00:05 重算当前日志全量报告，每五分钟巡检。调度日志在 `.state/cron.log`；告警在 `.state/alert.log`。每日自动出报告不等于“只统计昨天”：本版统计输入日志包含的全部日期。若需要每日独立报告，可由外部日志轮转切换 `LOG_FILE`，扩展时须保持统计口径明确。

输入为 Nginx common/combined 格式，也可为 `.gz`。每条有效记录算一个请求；按 IP 字符串去重；URL 保留查询串；同次数 URL 按 C locale 字典序排列；小时按“日期、小时、时区偏移”分组，每个出现的日期补齐 24 小时。混合时区和坏行会使任务失败并保留旧报告。`"-"` 请求记作 `(unparsed)`。不把不同 URL 的查询参数擅自合并。

生成文件说明：

| 文件 | 内容 |
|---|---|
| `report.md` | 六类指标和全部 5xx 明细 |
| `summary.csv` | `type,key,value` 三列，包含汇总、TOP、状态、小时、5xx 明细，可由 Excel 导入 |
| `errors.tsv` | 原始行号、IP、时间、方法、URL、状态码 |
| `index.html` | 静态看板，5xx 网页预览前 100 条，完整数据可下载 |

`analyze.sh` 使用输出目录锁阻止并发写入，先写临时文件，全部生成成功再逐文件替换。单个文件替换原子，但多个文件不是数据库事务。断电或 kill -9 可能留下锁目录；确认对应进程已经退出后再移除锁，不能盲目清锁。

部署保存不可变的 Nginx 配置和解析后的 Compose 配置。构建失败不会替换运行容器；启动、健康检查或分析失败时，恢复上一成功版本的镜像、配置和旧报告。首次部署没有旧版本，则清理本次容器和网络。始终保留宿主日志，不使用 `down -v`。回滚不承诺零停机；磁盘损坏、Docker daemon 失效等情况下会明确报告回滚失败。

容器使用 `restart: unless-stopped`：Docker 重启后恢复此前运行中的服务；手工 stop 的容器保持停止，便于故障演示。它不表示 unhealthy 容器一定自动重启；健康检查失败由巡检发现并告警。

## 5 测试与验收

```bash
bash tests/unit.sh                # 不依赖 Docker，真实运行分析算法
bash tests/control.sh             # 模拟 Docker/cron/监控命令，仅验证控制流程
bash tests/integration.sh         # Ubuntu 上真实部署，独立临时项目，故障后清理容器
shellcheck -x -P . ./*.sh lib/*.sh container/*.sh scripts/*.sh tests/*.sh
docker compose config --quiet
```

真实集成测试会安装并移除它自己的临时 cron 块，会停掉它自己的 web 容器并注入错误配置来验证回滚，使用独立项目名与未占用端口。不会删除其他项目或卷。测试目录保留供检查，最后会显示位置。确认课程检查的 14 项详见 [验收清单](docs/ACCEPTANCE.md)。

## 6 常见问题

- 缺少 Docker 或没有权限：先检查 `docker info`，不要把连接错误当成脚本成功。
- 8080 被占用：用 `ss -lntp` 查看，修改 `.env` 的 `WEB_PORT` 后重新部署。
- cron 没触发：检查 `systemctl status cron`、`crontab -l` 和 `.state/cron.log`。移动仓库后重新执行 `schedule.sh --install`。
- 容器运行但页面为空：检查 `out/index.html` 是否生成、挂载是否指向当前仓库。健康接口仅证明 Nginx 在服务，部署还会另外验证首页。
- 教师要求恢复上一次部署：故意破坏当前 `conf/nginx.conf.template` 后执行部署，观察失败与回滚；下一次正确部署前修复源配置。
- Excel 中文显示异常：以 UTF-8 方式从“数据→从文本/CSV”导入。CSV 的类别名为英文，避免编码影响；不能直接把行数当作总访问量。
- `grep` 没匹配到会返回 1：预期无匹配的分支使用显式判断；不应把所有错误都用 `|| true` 吞掉。

## 小组分工表

姓名、学号和实际贡献由小组确认后填写。下面是岗位建议，不是已完成的个人贡献声明。

| 姓名 | 学号 | 角色 | 负责模块 |
|---|---|---|---|
| 逯佳明 | 202421130028 | 组长 / 脚本开发 / 数据与巡检 | 架构与进度、init.sh、analyze.sh、check.sh、crontab 与现场演示（M3、M4、M5） |
|  钱震  | 202421130241 | 容器与运维 / 测试与文档 | Dockerfile、compose.yml、deploy.sh、验收测试、README 与报告、告警（M1、M2、M5） |
