#!/bin/bash

USER_UID=${UID:-$(id -u)}
USER_GID=${GID:-$(id -g)}
USER_NAME=${USER:-"user"}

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
        echo "ERROR: user name '$USER_NAME' already exists with a different uid; change USER or UID" >&2
        exit 1
      fi
      # -G sudo：沿用 %sudo 的免密 apt 规则；-s /bin/bash：与 admin 一致
      useradd -u "$USER_UID" -g "$USER_GID" -G sudo -m -s /bin/bash "$USER_NAME"
      # 只有显式提供密码才设置，不再硬编码弱口令
      [ -z "${USER_PASSWORD:-}" ] || echo "$USER_NAME:$USER_PASSWORD" | chpasswd
    fi
  fi
fi

# root 启动且指定了 UID：切换到该用户后再执行命令（runuser 会按 passwd/group 初始化附加组，保留 sudo 组）
if [ "$(id -u)" -eq 0 ] && [ "$USER_UID" != 0 ]; then
  RUN_USER="$(id -nu "$USER_UID")" || { echo "ERROR: uid $USER_UID has no user in /etc/passwd" >&2; exit 1; }
  exec runuser -u "$RUN_USER" -- "$@"
fi

exec "$@"
