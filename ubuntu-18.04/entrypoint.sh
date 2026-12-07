#!/bin/bash

USER_UID=${USER_UID:-${PUID:-$(id -u)}}
USER_GID=${USER_UID:-${PGID:-$(id -g)}}
USER_NAME=${USER_NAME:-"user"}
USER_HOME=/home/$USER_NAME

# install packages, env or file
if id -Gn | grep &>/dev/null '\bsudo\b' || [ "$(id -u)" -eq 0 ]; then
  if [ -n "$PACKAGES_LIST" ]; then
    sudo apt-get update
    sudo apt-get install -qy --no-install-recommends $PACKAGES_LIST
  fi
  if [ -s /packages.list ]; then
    sudo apt-get update
    sudo apt-get install -qy --no-install-recommends $(cat /packages.list)
  fi

  # drop sudo privilege
  sudo /bin/rm -f /etc/sudoers.d/priv_sudo

  # when running with root privilege
  # allow auto create missing group and user with gid & uid
  if [ "$(id -u)" -eq 0 ]; then
    if ! getent group $USER_GID &>/dev/null; then
      groupadd -g "$USER_GID" "group_$USER_GID"
    fi

    if ! getent passwd $USER_UID &>/dev/null; then
      if getent passwd "$USER_NAME" &>/dev/null; then
        echo "ERROR: user name '$USER_NAME' already exists with a different uid; change USER or PUID" >&2
        exit 1
      fi
      # -G sudo：沿用 %sudo 的免密 apt 规则；-s /bin/bash：与 admin 一致
      useradd -u "$USER_UID" -g "$USER_GID" -G sudo -m -s /bin/bash "$USER_NAME"
      # 只有显式提供密码才设置，不再硬编码弱口令
      [ -z "${USER_PASSWORD:-}" ] || echo "$USER_NAME:$USER_PASSWORD" | chpasswd
    fi
  fi
fi

#setpriv --reuid="$uid" --regid="$gid" --clear-groups test -w "$WORKDIR" \
#  || { echo "ERROR: uid=$uid gid=$gid cannot write $WORKDIR" >&2; exit 1; }

exec setpriv --reuid="$USER_UID" --regid="$USER_GID" --clear-groups \
  env HOME="$USER_HOME" USER="$USER_NAME" LOGNAME="$USER_NAME" \
  "$@"

