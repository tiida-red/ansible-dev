# aap27-ops-scripts

AAP 2.7 containerized installer のバックアップ/リストア用シェルスクリプト。

| スクリプト | 用途 |
|---|---|
| `backup_aap.sh [接頭辞]` | 日付付き(UTC)ディレクトリへバックアップし、SHA256SUMS を作成 |
| `restore_aap.sh <親ディレクトリ>` | チェックサム検証、現状の退避、リストア、settings.py 再修正、疎通確認 |

## 前提
- インストーラーのディレクトリ(既定 `~/ansible-automation-platform-containerized-setup-2.7-13`)で実行できるユーザーで使う
- 複数ホスト構成では `INVENTORY=inventory-ha` のように実際のインベントリを指定する

## 使い方
```bash
INVENTORY=inventory-ha ./backup_aap.sh
INVENTORY=inventory-ha ./restore_aap.sh ~/backups/<日付>
```
保存先: `<BACKUP_ROOT>/<日付>/backups/`(既定 `~/backups`)。

## 注意
- `restore_aap.sh` は現在のデータを置き換える。実行前に `RESTORE` の入力を求める
- S3 などの外部ストレージ上のデータはバックアップ対象外
- インベントリ・バックアップには平文の秘匿情報が入るため、リポジトリに含めない(`.gitignore` で除外)
- リストアは検証環境でのみ動作確認済みでない場合がある。本番前に必ず試験すること
