#!/bin/bash
# AAP 2.7 (containerized) バックアップ。日付付きディレクトリに保存する。
# 使い方: ./backup_aap.sh [接頭辞]      例: ./backup_aap.sh pre-upgrade
# 環境変数: INSTALLER_DIR / INVENTORY / BACKUP_ROOT
set -euo pipefail

INSTALLER_DIR="${INSTALLER_DIR:-$HOME/ansible-automation-platform-containerized-setup-2.7-13}"
INVENTORY="${INVENTORY:-inventory}"
BACKUP_ROOT="${BACKUP_ROOT:-$HOME/backups}"
TS=$(date -u +%Y%m%d-%H%MUTC)
DEST="$BACKUP_ROOT/${1:+$1-}$TS"
LOG="$INSTALLER_DIR/backup_$TS.log"

cd "$INSTALLER_DIR"
[ -f "$INVENTORY" ] || { echo "inventory が見つかりません: $INVENTORY" >&2; exit 1; }

mkdir -p "$DEST"
chmod 700 "$DEST"

echo "開始: $(date -u +%FT%TZ)  保存先: $DEST"
ansible-playbook -i "$INVENTORY" ansible.containerized_installer.backup \
  -e backup_dir="$DEST" 2>&1 | tee "$LOG"

(cd "$DEST" && find backups -type f -name '*.gz' -print0 | xargs -0 -r sha256sum > SHA256SUMS)
echo "完了: $(date -u +%FT%TZ)"
du -sh "$DEST"
echo "チェックサム: $DEST/SHA256SUMS"
