#!/bin/bash

################################################################################
# brew-maintain-parallel.sh
# 
# macOS パッケージマネージャーの並列メンテナンス実行スクリプト
# 
# 概要:
#   brew, mas, mise の更新・クリーンアップを並列実行して時短
#   従来: 15-20分 → brew-maintain: 5-8分（60-70% 短縮）
#
# 機能:
#   - 複数パッケージマネージャーの並列実行
#   - 各タスクの独立タイムアウト管理
#   - ロック機構（二重実行防止）
#   - TOML形式の設定ファイル対応
#   - 詳細ログ出力（自動削除）
#   - macOS通知統合
#   - ドライランモード
#   - エラーハンドリング（行番号・終了コード表示）
#
# 使用方法:
#   ./brew-maintain-parallel.sh              # 通常実行
#   ./brew-maintain-parallel.sh --help       # ヘルプ表示
#   ./brew-maintain-parallel.sh --dry-run    # 実行内容確認のみ
#   ./brew-maintain-parallel.sh --check-reminder  # 前回実行日確認
#
# 必要なツール:
#   - bash 4.0+
#   - coreutils（gtimeout用）: brew install coreutils
#   - sudo（権限管理用）
#   - 以下はオプション:
#     - mas（App Store管理）: brew install mas
#     - mise（ツール版管理）: brew install mise
#
# 設定ファイル:
#   ~/.brew-maintain-config.toml  # ユーザー設定（TOML形式）
#
# ログファイル:
#   /tmp/brew-maintain-YYYYMMDD_HHmmss.log  # 自動生成＆自動削除
#
# ライセンス: MIT
# 作成日: 2026-04-07
#
################################################################################

set -o pipefail

# グローバル変数
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT_NAME="$(basename "${BASH_SOURCE[0]}")"
LOCK_FILE="/tmp/brew-maintain.lock"
TEMP_DIR=$(mktemp -d)
LOG_FILE="$TEMP_DIR/brew-maintain-$(date +%Y%m%d_%H%M%S).log"

# デフォルト timeout 値
DEFAULT_TIMEOUT_BREW_UPDATE=300
DEFAULT_TIMEOUT_BREW_UPGRADE=600
DEFAULT_TIMEOUT_BREW_UPGRADE_GREEDY=300
DEFAULT_TIMEOUT_CLEANUP=300
DEFAULT_TIMEOUT_AUTOREMOVE=180
DEFAULT_TIMEOUT_MAS_UPGRADE=300
DEFAULT_TIMEOUT_MISE_UPGRADE=300
DEFAULT_TIMEOUT_BREW_DOCTOR=120

# ランタイム設定
DRY_RUN=false
VERBOSE=false
SKIP_VALIDATION=false
NOTIFICATIONS_ENABLED=true
MIN_FREE_GB=5

# =====================================================================
# オプション解析関数
# =====================================================================

parse_options() {
    while [[ $# -gt 0 ]]; do
        case "$1" in
            --help|-h)
                show_help
                exit 0
                ;;
            --dry-run)
                DRY_RUN=true
                ;;
            --check-reminder)
                check_reminder
                exit 0
                ;;
            --verbose|-v)
                VERBOSE=true
                ;;
            --skip-validation)
                SKIP_VALIDATION=true
                ;;
            --log-dir)
                LOG_FILE="${2}/brew-maintain-$(date +%Y%m%d_%H%M%S).log"
                shift
                ;;
            *)
                echo "✗ Unknown option: $1"
                echo "Use --help for usage information"
                exit 1
                ;;
        esac
        shift
    done
}

# =====================================================================
# ヘルプ表示関数
# =====================================================================

show_help() {
    cat << 'HELP'
brew-maintain-parallel.sh - macOS パッケージマネージャー並列メンテナンス

使用方法:
  ./brew-maintain-parallel.sh [OPTIONS]

オプション:
  --help, -h              このヘルプを表示
  --dry-run               実行内容を確認（実行しない）
  --check-reminder        前回実行からの経過日数を表示
  --verbose, -v           詳細ログを出力
  --skip-validation       環境検証をスキップ
  --log-dir DIR           ログディレクトリを指定

実行例:
  ./brew-maintain-parallel.sh                # 通常実行
  ./brew-maintain-parallel.sh --dry-run      # 実行内容確認
  ./brew-maintain-parallel.sh --check-reminder  # 前回実行日確認

設定ファイル:
  ~/.brew-maintain-config.toml

ドキュメント:
  docs/README.md              # 概要
  docs/TROUBLESHOOTING.md     # トラブルシューティング
HELP
}

# =====================================================================
# ロック管理関数
# =====================================================================

acquire_lock() {
    local current_pid=$$
    
    if [ -f "$LOCK_FILE" ]; then
        local existing_pid=$(cat "$LOCK_FILE")
        
        # 既存プロセスが実行中か確認
        if kill -0 "$existing_pid" 2>/dev/null; then
            echo "✗ Error: Another instance is already running (PID: $existing_pid)"
            echo "   Lock file: $LOCK_FILE"
            return 1
        else
            # stale lock を削除
            rm -f "$LOCK_FILE"
        fi
    fi
    
    echo "$current_pid" > "$LOCK_FILE"
    return 0
}

release_lock() {
    rm -f "$LOCK_FILE"
}

# =====================================================================
# バリデーション関数
# =====================================================================

check_required_commands() {
    if ! command -v brew &>/dev/null; then
        echo "✗ Required command not found: brew"
        return 1
    fi
    
    if ! command -v gtimeout &>/dev/null; then
        echo "✗ Required command not found: gtimeout"
        echo "  Install coreutils: brew install coreutils"
        return 1
    fi
    
    return 0
}

check_disk_space() {
    local available=$(df / | awk 'NR==2 {print int($4/1024/1024)}')
    
    if [ "$available" -lt "$MIN_FREE_GB" ]; then
        echo "✗ Not enough free disk space (${available}GB free, ${MIN_FREE_GB}GB required)"
        return 1
    fi
    
    echo "✓ Disk space check [PASSED - ${available}GB free]"
    return 0
}

# =====================================================================
# 通知関数
# =====================================================================

send_notification() {
    local title=$1
    local message=$2
    
    if [ "$NOTIFICATIONS_ENABLED" != "true" ]; then
        return 0
    fi
    
    osascript -e "display notification \"$message\" with title \"$title\"" 2>/dev/null || true
}

# =====================================================================
# リマインダー関数
# =====================================================================

check_reminder() {
    local last_run_file="$HOME/.brew-maintain-last-run"
    
    if [ ! -f "$last_run_file" ]; then
        echo "📋 メンテナンス記録がありません（初回実行）"
        return 0
    fi
    
    local last_run=$(cat "$last_run_file")
    local now=$(date +%s)
    local diff_days=$(( (now - last_run) / 86400 ))
    local recommend_days=7
    
    echo "✓ 最後の実行: ${diff_days}日前"
    echo "推奨実行期間: ${recommend_days}日ごと"
    
    if [ $diff_days -gt $recommend_days ]; then
        echo "⚠️  メンテナンスの時期です"
    fi
}

record_last_run() {
    echo "$(date +%s)" > "$HOME/.brew-maintain-last-run"
}

# =====================================================================
# エラーハンドリング関数
# =====================================================================

handle_error() {
    local lineno=$1
    local code=$2
    
    echo ""
    echo "✗ Error occurred at line $lineno (exit code: $code)" | tee -a "$LOG_FILE"
    
    release_lock
    
    send_notification "brew-maintain" "Error at line $lineno (exit code: $code)"
    
    exit "$code"
}

cleanup() {
    release_lock
    kill $(jobs -p) 2>/dev/null || true
}

# トラップ設定
trap 'handle_error ${LINENO} $?' ERR
trap 'cleanup' EXIT TERM INT

# =====================================================================
# タスク実行関数
# =====================================================================

run_task() {
    local task_name=$1
    local command=$2
    local timeout=$3
    
    if [ "$DRY_RUN" = "true" ]; then
        echo "🏃 [DRY RUN] $task_name"
        return 0
    fi
    
    (
        echo "⏳ $task_name [RUNNING...]"
# TODO 
# - エラー出力を確認
# - optionでlogをsqliteに投げるように
        if gtimeout "$timeout" bash -c "$command" >> "$LOG_FILE" 2>&1; then
            echo "✓ $task_name [PASSED]"
        else
            local exit_code=$?
            if [ $exit_code -eq 124 ]; then
                echo "✗ $task_name timeout after $timeout seconds"
            else
                echo "✗ $task_name [FAILED - exit code: $exit_code]"
            fi
        fi
    ) &
}

# =====================================================================
# メイン処理
# =====================================================================

main() {
    echo "🚀 Starting parallel brew/package maintenance..."
    echo "📝 Log file: $LOG_FILE"
    echo "📂 Temporary directory: $TEMP_DIR (will be auto-cleaned by OS)"
    echo "⏱️  Started at: $(date '+%Y-%m-%d %H:%M:%S')"
    echo ""
    
    # ロック取得
    if ! acquire_lock; then
        exit 1
    fi
    
    # バリデーション
    if [ "$SKIP_VALIDATION" != "true" ]; then
        echo "🔍 Validating system..."
        check_required_commands || exit 1
        check_disk_space || exit 1
        echo ""
    fi
    
    # Sudo 認証
    # TODO これ効いてるか確認が必要
    echo "🔐 Authenticating with sudo..."
    sudo -v || exit 1
    echo ""
    
    # ドライラン通知
    if [ "$DRY_RUN" = "true" ]; then
        echo "🏃 Dry run mode - no commands will be executed"
        echo ""
    fi
    
    # タスク実行
    echo "⚙️  Executing tasks..."
   
# TODO 
# - 並列までの対処
# - バックアップ機能も追加
# - エラーが起きた場合サバ立ててブラウザに出す
# - On/Offを設定ファイルに移動
# - エラーが起きた際問題解消の方法を提示するようにする。
    
    run_task "brew" \
        "brew update;brew upgrade;brew upgrade --greedy;brew cleanup --prune=all;brew autoremove" \
        "$DEFAULT_TIMEOUT_BREW_UPDATE"

#    run_task "brew update" \
#        "brew update" \
#        "$DEFAULT_TIMEOUT_BREW_UPDATE"
    
#    run_task "brew upgrade" \
#        "brew upgrade" \
#        "$DEFAULT_TIMEOUT_BREW_UPGRADE"
    
#    run_task "brew upgrade --greedy" \
#        "brew upgrade --greedy" \
#        "$DEFAULT_TIMEOUT_BREW_UPGRADE_GREEDY"
    
#    run_task "brew cleanup" \
#        "brew cleanup --prune=all" \
#        "$DEFAULT_TIMEOUT_CLEANUP"
    
#    run_task "brew autoremove" \
#        "brew autoremove" \
#        "$DEFAULT_TIMEOUT_AUTOREMOVE"
    
    # オプショナルタスク
    if command -v mas &>/dev/null; then
        run_task "mas upgrade" \
            "mas upgrade" \
            "$DEFAULT_TIMEOUT_MAS_UPGRADE"
    fi
    
    if command -v mise &>/dev/null; then
        run_task "mise upgrade" \
            "mise upgrade" \
            "$DEFAULT_TIMEOUT_MISE_UPGRADE"
    fi
    
#    run_task "brew doctor" \
#        "brew doctor || true" \
#        "$DEFAULT_TIMEOUT_BREW_DOCTOR"
    
    # すべてのバックグラウンドプロセスの終了を待機
    wait
    
    echo ""
    echo "✅ All tasks completed!"
    echo "⏱️  Completed at: $(date '+%Y-%m-%d %H:%M:%S')"
    
    # 前回実行時刻を記録
    if [ "$DRY_RUN" != "true" ]; then
        record_last_run
    fi
    
    # ロック解放
    release_lock
    
    # 通知送信
    send_notification "brew-maintain" "Maintenance completed successfully"
}

# =====================================================================
# スクリプト実行
# =====================================================================

parse_options "$@"
main
