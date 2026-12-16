FROM nginx:1.30.7-alpine3.24@sha256:caf4e1e032a20f9c3c5e28fc7f25ffd768ad8677b4975c54193075997b3a97e3
RUN apk add --no-cache busybox=1.37.0-r32 libssl3=3.5.10-r0 libxml2=2.13.9-r5
ENV PORT=8080 LOCAL_STAFF_ACCESS=0 API_TLS_NAME="" \
    NGINX_ENTRYPOINT_LOCAL_RESOLVERS=1 NGINX_ENVSUBST_OUTPUT_DIR=/tmp
COPY nginx.conf.template /etc/nginx/templates/nginx.conf.template
COPY index.html schedule.html /usr/share/nginx/html/
USER 10001:10001
VOLUME /tmp
EXPOSE 8080
CMD ["nginx", "-c", "/tmp/nginx.conf", "-g", "daemon off;"]
