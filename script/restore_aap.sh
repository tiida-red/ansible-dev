#!/bin/bash
# AAP 2.7 (containerized) リストア。現在のデータはバックアップの内容で置き換わる。
# 使い方: ./restore_aap.sh <バックアップ親ディレクトリ>   例: ~/backups/20261211-1258UTC
# 環境変数: INSTALLER_DIR / INVENTORY / AAP_HOSTS(省略時は inventory の [automationcontroller])
set -euo pipefail

SRC="${1:?使い方: $0 <バックアップ親ディレクトリ(中に backups/ がある場所)>}"
SRC="${SRC%/}"
INSTALLER_DIR="${INSTALLER_DIR:-$HOME/ansible-automation-platform-containerized-setup-2.7-13}"
INVENTORY="${INVENTORY:-inventory}"
TS=$(date -u +%Y%m%d-%H%MUTC)
LOG="$INSTALLER_DIR/restore_$TS.log"

[ -d "$SRC/backups" ] || { echo "$SRC/backups がありません" >&2; exit 1; }
cd "$INSTALLER_DIR"
[ -f "$INVENTORY" ] || { echo "inventory が見つかりません: $INVENTORY" >&2; exit 1; }

# 対象AAPホスト(controller を持つホスト)
if [ -z "${AAP_HOSTS:-}" ]; then
  AAP_HOSTS=$(ansible-inventory -i "$INVENTORY" --list | python3 -c \
    'import json,sys; print(" ".join(json.load(sys.stdin)["automationcontroller"]["hosts"]))')
fi

run_on() {  # run_on <host> <command>
  local h="$1"; shift
  if [ "$h" = "$(hostname -f)" ] || [ "$h" = "$(hostname)" ]; then bash -c "$*"
  else ssh -n "$h" "$*"; fi
}

echo "== 1. チェックサム検証"
if [ -f "$SRC/SHA256SUMS" ]; then
  if (cd "$SRC" && sha256sum -c SHA256SUMS | grep -v ': OK$'); then
    echo "チェックサム不一致。中止" >&2; exit 1
  fi
  echo "チェックサム OK"
else
  echo "SHA256SUMS なし(検証をスキップ)"
fi

echo
echo "== 警告 =="
echo "現在のデータは、バックアップ($SRC)の内容で置き換わります。"
echo "リストア中はサービスが停止します。対象ホスト: $AAP_HOSTS"
read -r -p "続行するには RESTORE と入力: " ans
[ "$ans" = "RESTORE" ] || { echo "中止しました"; exit 1; }

echo "== 2. リストア前の安全バックアップ(現状の退避)"
SAFE="$HOME/backups/pre-restore-$TS"
mkdir -p "$SAFE"; chmod 700 "$SAFE"
ansible-playbook -i "$INVENTORY" ansible.containerized_installer.backup \
  -e backup_dir="$SAFE" 2>&1 | tee "$INSTALLER_DIR/backup_pre-restore_$TS.log"

echo "== 3. リストア"
ansible-playbook -i "$INVENTORY" ansible.containerized_installer.restore \
  -e backup_dir="$SRC" 2>&1 | tee "$LOG"

echo "== 4. settings.py の slirp4netns 対策を再適用(Podman 6.x 環境向け)"
for h in $AAP_HOSTS; do
  echo "-- $h"
  run_on "$h" '
    F=~/aap/controller/etc/settings.py
    sed -i "/^DEFAULT_CONTAINER_RUN_OPTIONS/s/\"--network\", \"slirp4netns:enable_ipv6=true\", //" $F
    grep -n "^DEFAULT_CONTAINER_RUN_OPTIONS" $F
    systemctl --user restart automation-controller-web automation-controller-task'
done

echo "== 5. 動作確認"
c=000
for i in $(seq 1 40); do
  c=$(curl -sk -o /dev/null -w '%{http_code}' https://localhost/api/gateway/v1/ping/ || true)
  [ "$c" = 200 ] && break
  sleep 5
done
echo "gateway ping=$c"
echo "完了。退避バックアップ: $SAFE  ログ: $LOG"
