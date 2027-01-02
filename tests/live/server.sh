#!/usr/bin/env bash
set -euo pipefail

root=$1
mkdir -p "$root/remote/src" "$root/mnt" ~/.ssh
echo remote > "$root/remote/file.txt"
echo needle > "$root/remote/src/found.txt"
echo needle > "$root/remote/elsewhere.txt"
ssh-keygen -q -t ed25519 -N '' -f "$root/key"

if [ "$RUNNER_OS" = Windows ]; then
  port=22
  keys=/c/ProgramData/ssh/administrators_authorized_keys
  cp "$root/key.pub" "$keys"
  export MSYS2_ARG_CONV_EXCL='*'
  icacls "$(cygpath -w "$keys")" /inheritance:r /grant "Administrators:F" /grant "SYSTEM:F"
  icacls "$(cygpath -w "$root/key")" /setowner "$USERNAME"
  icacls "$(cygpath -w "$root/key")" /inheritance:r /grant "$USERNAME:F"
  net start sshd || true
else
  port=2222
  chmod 700 "$root"
  ssh-keygen -q -t ed25519 -N '' -f "$root/host_key"
  cat > "$root/sshd_config" <<EOF
Port $port
HostKey $root/host_key
AuthorizedKeysFile $root/key.pub
PidFile none
StrictModes no
UsePAM no
Subsystem sftp internal-sftp
SetEnv PATH=$PATH
EOF
  [ "$RUNNER_OS" = macOS ] || sudo mkdir -p /run/sshd
  "$(command -v sshd || echo /usr/sbin/sshd)" -f "$root/sshd_config"
fi

cat > "$root/config" <<EOF
Host box
  HostName 127.0.0.1
  Port $port
  User ${USER:-$USERNAME}
  IdentityFile $root/key
  # Path=${root/#[A-Z]:/\/&}/remote
EOF
cp "$root/config" ~/.ssh/config
if [ "$RUNNER_OS" = Windows ]; then
  icacls "$(cygpath -w ~/.ssh/config)" /setowner "$USERNAME"
  icacls "$(cygpath -w ~/.ssh/config)" /inheritance:r /grant "$USERNAME:F"
fi
for _ in $(seq 20); do
  ssh-keyscan -p "$port" 127.0.0.1 > "$root/known_hosts" 2> /dev/null || true
  [ -s "$root/known_hosts" ] && break
  sleep 0.5
done
cp "$root/known_hosts" ~/.ssh/known_hosts
ssh -o BatchMode=yes box echo ready
