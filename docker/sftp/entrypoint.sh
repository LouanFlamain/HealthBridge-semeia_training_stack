#!/bin/sh

set -eu

mkdir -p /run/sshd

install -d -o root -g root -m 0755 /srv/sftp

install -d -o root -g root -m 0755 \
    /etc/ssh/authorized_keys

install -d -o root -g root -m 0700 \
    /etc/ssh/host_keys

for username in hospital_001 hospital_002; do
    user_root="/srv/sftp/$username"

    install -d -o root -g root -m 0755 \
        "$user_root"

    install -d -o "$username" -g sftp_users -m 0700 \
        "$user_root/incoming"

    install -o root -g root -m 0644 \
        "/run/sftp-keys/$username.pub" \
        "/etc/ssh/authorized_keys/$username"
done

if [ ! -f /etc/ssh/host_keys/ssh_host_ed25519_key ]; then
    ssh-keygen \
        -t ed25519 \
        -N "" \
        -f /etc/ssh/host_keys/ssh_host_ed25519_key
fi

/usr/sbin/sshd -t

exec /usr/sbin/sshd -D -e