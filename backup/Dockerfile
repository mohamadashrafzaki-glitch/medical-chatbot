FROM alpine:3.19

RUN apk add --no-cache \
    postgresql16-client \
    aws-cli \
    bash \
    gzip \
    dcron \
 && mkdir -p /var/log /var/spool/cron/crontabs

COPY backup.sh /usr/local/bin/backup.sh
COPY crontab /var/spool/cron/crontabs/root

RUN chmod +x /usr/local/bin/backup.sh \
 && chmod 600 /var/spool/cron/crontabs/root

CMD ["crond", "-f", "-l", "2"]
