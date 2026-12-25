# Portable awk parser for Nginx common/combined access logs. Fail the entire
# analysis on malformed lines instead of silently changing the denominator.
BEGIN {
    split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec", names, " ")
    for(i=1;i<=12;i++) months[names[i]]=i
    files[1]="urls.tsv"; files[2]="status.tsv"; files[3]="hours.tsv"; files[4]="errors.tsv"
    for(i=1;i<=4;i++) { printf "" > (dir "/" files[i]); close(dir "/" files[i]) }
}
function invalid(reason) {
    bad++
    if(bad<=5) printf "ERROR: line %d: %s\n", NR, reason > "/dev/stderr"
}
{
    sub(/\r$/, "")
    nq=split($0,q,"\"")
    if(nq!=3 && nq!=7) { invalid("expected common/combined quoted fields"); next }
    np=split(q[1],p," ")
    if(np!=5 || p[4]!~/^\[/ || p[5]!~/^[+-][0-9][0-9][0-9][0-9]\]$/) { invalid("invalid client/time prefix"); next }
    ts=substr(p[4],2)
    nt=split(ts,t,/[:\/]/)
    if(nt!=6 || t[1]!~/^[0-9][0-9]$/ || !(t[2] in months) || t[3]!~/^[0-9][0-9][0-9][0-9]$/ || t[4]!~/^[0-9][0-9]$/ || t[5]!~/^[0-9][0-9]$/ || t[6]!~/^[0-9][0-9]$/ || t[1]+0<1 || t[1]+0>31 || t[4]+0>23 || t[5]+0>59 || t[6]+0>59) { invalid("invalid timestamp"); next }
    offset=substr(p[5],1,5)
    if(zone!="" && offset!=zone) { invalid("mixed timezone offsets are not supported"); next }
    zone=offset
    nr=split(q[2],r," ")
    if(q[2]=="-") { method="-"; url="(unparsed)" }
    else if(nr==3 && r[3]~/^HTTP\/[0-9.]+$/ && r[2]!~/[\t\r\n]/) { method=r[1]; url=r[2] }
    else { invalid("invalid request line"); next }
    ns=split(q[3],s," ")
    if(ns!=2 || s[1]!~/^[1-5][0-9][0-9]$/ || (s[2]!="-" && s[2]!~/^[0-9]+$/)) { invalid("invalid status/bytes"); next }
    total++; ips[p[1]]=1; urls[url]++; statuses[s[1]]++
    day=sprintf("%04d-%02d-%02d",t[3],months[t[2]],t[1]); days[day]=1
    hour=sprintf("%sT%02d:00%s",day,t[4],zone); hours[hour]++
    if(s[1]+0>=500) {
        errors++
        printf "%d\t%s\t%s %s\t%s\t%s\t%s\n",NR,p[1],ts,zone,method,url,s[1] > (dir "/errors.tsv")
    }
}
END {
    if(bad) { printf "ERROR: %d malformed lines; report not published\n",bad > "/dev/stderr"; exit 1 }
    for(ip in ips) unique++
    printf "%d\t%d\t%d\n",total,unique,errors > (dir "/totals.tsv")
    for(url in urls) printf "%d\t%s\n",urls[url],url > (dir "/urls.tsv")
    for(status in statuses) printf "%s\t%d\n",status,statuses[status] > (dir "/status.tsv")
    for(day in days) for(h=0;h<24;h++) {
        hour=sprintf("%sT%02d:00%s",day,h,zone)
        printf "%s\t%d\n",hour,hours[hour]+0 > (dir "/hours.tsv")
    }
}
