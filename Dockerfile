FROM nginxinc/nginx-unprivileged:1.27-alpine

ARG WEB_BUILD_DIR=build/web

COPY --chown=101:101 deploy/nginx.conf /etc/nginx/conf.d/default.conf
COPY --chown=101:101 ${WEB_BUILD_DIR}/ /usr/share/nginx/html/spf-clicker/

USER 101

EXPOSE 2088

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
    CMD wget -qO- http://127.0.0.1:2088/healthz || exit 1
