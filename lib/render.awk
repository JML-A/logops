function html(s) { gsub(/&/,"\\&amp;",s); gsub(/</,"\\&lt;",s); gsub(/>/,"\\&gt;",s); gsub(/"/,"\\&quot;",s); return s }
function md(s) { gsub(/\|/,"&#124;",s); gsub(/</,"&lt;",s); gsub(/>/,"&gt;",s); gsub(/`/,"&#96;",s); return s }
function csv(s) { if(s~/^[=+@-]/) s="\047" s; gsub(/"/,"\"\"",s); return "\"" s "\"" }
function row(kind,key,value) { print csv(kind) "," csv(key) "," csv(value) > c }
function table(title,file,reverse,kind,    line,a,key,value) {
    print "\n## " title "\n\n| 项目 | 请求数 |\n|---|---:|" > m
    print "<section><h2>" title "</h2><table><tr><th>项目</th><th>请求数</th></tr>" > h
    while((getline line < file)>0) {
        split(line,a,"\t"); key=a[reverse?2:1]; value=a[reverse?1:2]
        print "| " md(key) " | " value " |" > m
        print "<tr><td>" html(key) "</td><td>" value "</td></tr>" > h
        row(kind,key,value)
    }
    close(file); print "</table></section>" > h
}
BEGIN {
    m=dir "/report.md"; c=dir "/summary.csv"; h=dir "/index.html"
    getline line < (dir "/totals.tsv"); split(line,t,"\t")
    print "# LogOps 日志分析报告\n\n生成时间（UTC）: " created "\n\n统计口径：每条有效日志为一次请求；IP 按文本去重；URL 保留查询串；小时按日志本地时间与时区分组。空日志输出零指标。" > m
    print "\n## 总请求数\n\n" t[1] "\n\n## 独立 IP 数\n\n" t[2] > m
    print "type,key,value" > c
    row("metric","total_requests",t[1]); row("metric","unique_ips",t[2]); row("metric","errors_5xx",t[3])
    print "<!doctype html><html lang=zh-CN><meta charset=utf-8><meta name=viewport content='width=device-width, initial-scale=1'><title>LogOps 日志报告</title><style>body{font:16px/1.6 system-ui,sans-serif;max-width:1040px;margin:40px auto;padding:0 24px;background:#f5f7fa;color:#17233a}h1{font-size:36px}small{color:#536079}.metrics{display:flex;gap:20px;flex-wrap:wrap}.metric,section{background:white;padding:24px;border-radius:12px;margin:16px 0}.metric{flex:1;min-width:150px}.metric strong{display:block;font-size:36px;color:#135b8f}table{border-collapse:collapse;width:100%;font-size:14px}td,th{text-align:left;padding:9px;border-bottom:1px solid #dbe3ec;overflow-wrap:anywhere}td:last-child{text-align:right}a{color:#135b8f}footer{margin:30px 0}</style><header><small>UNIX / LINUX COURSE PROJECT</small><h1>LogOps 日志分析</h1><p>生成时间 " created "</p><p><a href=report.md>下载 Markdown 报告</a> · <a href=summary.csv>下载 CSV</a> · <a href=errors.tsv>全部 5xx 明细</a></p></header>" > h
    print "<div class=metrics><div class=metric>总请求数<strong>" t[1] "</strong></div><div class=metric>独立 IP<strong>" t[2] "</strong></div><div class=metric>5xx 错误<strong>" t[3] "</strong></div></div>" > h
    table("TOP " top " URL",dir "/top.tsv",1,"top_url")
    table("状态码分布",dir "/status.tsv",0,"status")
    table("按小时请求趋势",dir "/hours.tsv",0,"hour")
    print "\n## 5xx 错误明细\n\n共 " t[3] " 条，以下为全部明细。\n\n| 原始行 | IP | 时间 | 方法 | URL | 状态码 |\n|---:|---|---|---|---|---:|" > m
    print "<section><h2>5xx 错误明细</h2><p>共 " t[3] " 条；网页仅预览前 100 条，下载报告或 errors.tsv 可查看全部。</p><table><tr><th>行</th><th>IP</th><th>时间</th><th>方法</th><th>URL</th><th>状态码</th></tr>" > h
    while((getline line < (dir "/errors.tsv"))>0) {
        split(line,a,"\t"); count++
        print "| " a[1] " | " md(a[2]) " | " md(a[3]) " | " md(a[4]) " | " md(a[5]) " | " a[6] " |" > m
        row("5xx_detail",a[1] " " a[2] " " a[3] " " a[4] " " a[5],a[6])
        if(count<=100) print "<tr><td>" a[1] "</td><td>" html(a[2]) "</td><td>" html(a[3]) "</td><td>" html(a[4]) "</td><td>" html(a[5]) "</td><td>" a[6] "</td></tr>" > h
    }
    print "</table></section><footer>统计使用日志中原有时区；URL 保留查询串。教学样例数据不代表真实网站流量。</footer></html>" > h
}
