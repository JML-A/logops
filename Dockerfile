ARG BASE_IMAGE
FROM ${BASE_IMAGE}
ARG HTTP_PORT
ENV HTTP_PORT=${HTTP_PORT}
COPY conf/nginx.conf.template /etc/logops/nginx.conf.template
COPY container/start.sh /opt/logops/start.sh
USER nginx
EXPOSE ${HTTP_PORT}
HEALTHCHECK --interval=10s --timeout=3s --start-period=5s --retries=3 CMD wget -q -O /dev/null "http://127.0.0.1:${HTTP_PORT}/healthz" || exit 1
ENTRYPOINT ["/bin/sh", "/opt/logops/start.sh"]
