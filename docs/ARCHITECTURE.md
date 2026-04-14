# アーキテクチャ設計

## システム概要

```
メインスクリプト（現在: 862行）
├─ オプション解析
├─ 設定読み込み（TOML）
├─ バリデーション
├─ ロック管理
└─ タスク並列実行エンジン
   ├─ brew update
   ├─ brew upgrade
   ├─ brew upgrade --greedy
   ├─ brew cleanup
   ├─ brew autoremove
   ├─ mas upgrade（オプション）
   ├─ mise upgrade（オプション）
   └─ brew doctor
```

## モジュール化予定（Phase 1）

現在のメインスクリプト（862行）を以下に分割予定：

```
メインスクリプト（200行）
├─ lib/options.sh（40行）
├─ lib/config.sh（80行）
├─ lib/tasks.sh（150行）
├─ lib/lock.sh（60行）
├─ lib/notifications.sh（80行）
├─ lib/validation.sh（60行）
└─ lib/utils.sh（80行）
```

効果：
- 保守性向上
- テスト可能性向上
- 新機能追加が容易

詳細は docs/IMPROVEMENTS-FINAL.md を参照。
