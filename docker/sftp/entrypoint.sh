#!/bin/sh

set -eu

ACCOUNTS_FILE="/run/sftp-accounts"
KEYS_DIR="/run/sftp-keys"

fail() {
    echo "[SFTP] ERROR: $*" >&2
    exit 1
}

[ -f "$ACCOUNTS_FILE" ] || fail "Missing accounts configuration"
[ -d "$KEYS_DIR" ] || fail "Missing public keys directory"

mkdir -p /run/sshd

install -d -o root -g root -m 0755 /srv/sftp

install -d -o root -g root -m 0755 \
    /etc/ssh/authorized_keys

install -d -o root -g root -m 0700 \
    /etc/ssh/host_keys

# Remove previously generated authorized keys.
find /etc/ssh/authorized_keys \
    -mindepth 1 \
    -maxdepth 1 \
    -type f \
    -delete

seen_usernames=""
seen_uids=""

while IFS= read -r line || [ -n "$line" ]; do
    case "$line" in
        ""|\#*)
            continue
            ;;
    esac

    printf '%s\n' "$line" \
        | grep -Eq '^hospital_[a-z0-9_]{1,23}:[1-9][0-9]{3,4}$' \
        || fail "Invalid account configuration: $line"

    username="${line%%:*}"
    uid="${line#*:}"

    [ "$uid" -ge 2000 ] && [ "$uid" -le 59999 ] \
        || fail "Invalid UID for $username"

    case " $seen_usernames " in
        *" $username "*)
            fail "Duplicate username: $username"
            ;;
    esac

    case " $seen_uids " in
        *" $uid "*)
            fail "Duplicate UID: $uid"
            ;;
    esac

    seen_usernames="$seen_usernames $username"
    seen_uids="$seen_uids $uid"

    public_key="$KEYS_DIR/$username.pub"

    [ -s "$public_key" ] \
        || fail "Missing public key for $username"

    ssh-keygen -lf "$public_key" >/dev/null \
        || fail "Invalid public key for $username"

    if getent passwd "$username" >/dev/null; then
        [ "$(id -u "$username")" = "$uid" ] \
            || fail "UID mismatch for $username"

        [ "$(id -gn "$username")" = "sftp_users" ] \
            || fail "Group mismatch for $username"
    else
        if getent passwd "$uid" >/dev/null; then
            fail "UID $uid is already assigned"
        fi

        useradd \
            --uid "$uid" \
            --gid sftp_users \
            --no-create-home \
            --home-dir /incoming \
            --shell /usr/sbin/nologin \
            "$username"
    fi

    user_root="/srv/sftp/$username"

    if [ -d "$user_root/incoming" ]; then
        [ "$(stat -c '%u' "$user_root/incoming")" = "$uid" ] \
            || fail "Existing directory UID mismatch for $username"
    fi

    install -d -o root -g root -m 0755 \
        "$user_root"

    install -d -o "$username" -g sftp_users -m 0700 \
        "$user_root/incoming"

    install -o root -g root -m 0644 \
        "$public_key" \
        "/etc/ssh/authorized_keys/$username"

    echo "[SFTP] Provisioned $username (UID: $uid)"

done < "$ACCOUNTS_FILE"

if [ ! -f /etc/ssh/host_keys/ssh_host_ed25519_key ]; then
    ssh-keygen \
        -t ed25519 \
        -N "" \
        -f /etc/ssh/host_keys/ssh_host_ed25519_key
fi

/usr/sbin/sshd -t

echo "[SFTP] Starting OpenSSH server"

exec /usr/sbin/sshd -D -e