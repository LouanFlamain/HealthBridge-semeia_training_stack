FROM debian:13-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends openssh-server \
    && rm -rf /var/lib/apt/lists/* \
    && rm -f /etc/ssh/ssh_host_*

RUN groupadd sftp_users \
    && useradd \
        --uid 2001 \
        --gid sftp_users \
        --no-create-home \
        --home-dir /incoming \
        --shell /usr/sbin/nologin \
        hospital_001 \
    && useradd \
        --uid 2002 \
        --gid sftp_users \
        --no-create-home \
        --home-dir /incoming \
        --shell /usr/sbin/nologin \
        hospital_002

COPY sshd_config /etc/ssh/sshd_config

COPY entrypoint.sh /usr/local/bin/entrypoint.sh

RUN chmod 755 /usr/local/bin/entrypoint.sh

EXPOSE 22

ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]