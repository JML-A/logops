# 素材使用与要求映射

需求以《Unix与Linux系统》课程设计（Shell与Docker）为准。Docker 操作实例与实验材料提供技术参考，其中单独的实验作业不自动成为本课设的新必做项。

| 材料 | 提取的做法 | 本项目采用或修正 |
|---|---|---|
| Docker_1实例.docx | run、ps、logs、exec、端口映射 | 映射为部署、巡检与现场排障命令；不沿用示例密码 |
| Docker_2实例.docx | Dockerfile、COPY、USER、构建上下文 | 采用 Nginx 静态服务、小构建上下文和非 root；无编译产物，不强行增加多阶段 |
| Docker_1操作附件.docx | 镜像获取与镜像站说明 | 采用预先导入离线镜像；不修改用户 daemon.json，不把第三方镜像站写成运行依赖 |
| 实验素材_lab11.zip | Ubuntu Docker 准备、离线镜像清单 | 兼容素材的 nginx:1.25-alpine，区分环境安装与项目初始化 |
| 实验素材_lab12.zip | .dockerignore、非 root、镜像精简 | 仅 COPY 入口和 Nginx 模板；不引入 Flask、pip 或构建工具 |
| 实验素材_lab13.zip | 持久化、自定义 bridge、备份恢复思路 | 采用日志/报告绑定挂载和自定义网络；数据库备份为未选择扩展 |
| 实验素材_lab14.zip | .env、healthcheck、日志限制、上线回滚 | 补全配置、健康检查及日志限制；实现成功版本快照恢复；没有 db，不配置 depends_on |
| 《Docker容器技术》操作手册.docx | 第11–14讲的命令、卷、网络、Compose、安全与排错 | 编入 README、验收表和问答材料 |

修正点：lab12 的朴素 Dockerfile 在 COPY requirements 之前就执行 pip install，不能作为可直接复用的成品；lab14 的 web→db 条件仍是 service_started，也不能当作数据库已经健康。项目没有复制这些未完成骨架。

课设目录写“五个脚本”但只列四个，本项目以 schedule.sh 补足定时任务职责。进度安排写“12 项验收”，正式表有 14 项，按正式表准备。数据库、多阶段、备份为可选；没有把 Docker 手册中的其他作业要求误加进本课设。

## 官方语义核对

- Dockerfile 的 USER、ARG、ENV、EXPOSE、HEALTHCHECK：<https://docs.docker.com/reference/dockerfile/>
- Compose services、挂载、端口与配置结构：<https://docs.docker.com/reference/compose-file/services/>
- Bash 语言参考：<https://www.gnu.org/software/bash/manual/>
- ShellCheck 项目：<https://github.com/koalaman/shellcheck>

官方页面用于核对配置语义；交付中的配置还使用 Compose v2.24.7 实际校验。示例代码、已运行的测试和未执行的目标环境验收分开记录。
