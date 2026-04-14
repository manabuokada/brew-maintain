# lib/ - モジュール化準備

現在、メインスクリプト（862行）を以下のように分割予定：

- options.sh: オプション解析
- config.sh: 設定読み込み
- tasks.sh: タスク実行エンジン
- lock.sh: ロック管理
- notifications.sh: 通知機構
- validation.sh: バリデーション
- utils.sh: ユーティリティ関数

実装は Phase 1 予定。
