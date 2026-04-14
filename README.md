# brew-maintain - 並列 macOS パッケージマネージャーメンテナンス

**複数のパッケージマネージャーを並列実行して macOS メンテナンスを高速化するスクリプト**

## 概要

日々のメンテナンス:
```bash
brew update && brew upgrade && brew upgrade --greedy
brew cleanup --prune=all && brew autoremove
mas upgrade
mise upgrade
brew doctor
```

これらを **全て並列実行** することで、従来の順次実行より **大幅に時短**。

### 実行時間の短縮例
- **従来**: 約15-20分（順次実行）
- **brew-maintain**: 約5-8分（並列実行）

---

## 🚀 クイックスタート

### インストール

```bash
# リポジトリをクローン
git clone https://github.com/yourusername/brew-maintain.git
cd brew-maintain

# スクリプトに実行権限を付与
chmod +x brew-maintain-parallel.sh

# （オプション）ホームディレクトリにコピー
cp brew-maintain-parallel.sh ~/bin/
```

### 使用方法

#### 基本的な実行
```bash
./brew-maintain-parallel.sh
```

#### ドライラン（実行しない、結果確認のみ）
```bash
./brew-maintain-parallel.sh --dry-run
```

#### 実行時間の確認（前回実行から何日経った？）
```bash
./brew-maintain-parallel.sh --check-reminder
```

#### ヘルプ表示
```bash
./brew-maintain-parallel.sh --help
```

---

## 📋 主な機能

### ✅ 実装済み機能

| 機能 | 説明 |
|------|------|
| **並列実行** | 複数タスクを同時実行 |
| **タイムアウト管理** | コマンドが無限待機しない |
| **ロック機構** | 二重実行を防止 |
| **TOML設定** | 柔軟な設定管理 |
| **詳細ログ** | すべての実行を記録 |
| **macOS通知** | 実行完了を通知 |
| **環境検証** | 実行前チェック |
| **ディスク確認** | 実行前に空き容量確認 |
| **エラーハンドリング** | エラーで即中止 |

### 🎯 今後実装予定

詳細は [docs/IMPROVEMENTS-FINAL.md](docs/IMPROVEMENTS-FINAL.md) を参照。

---

## 📊 ドキュメント

| ファイル | 説明 |
|---------|------|
| [docs/IMPROVEMENTS-FINAL.md](docs/IMPROVEMENTS-FINAL.md) | 改善リスト（最終版、優先度順） |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | アーキテクチャ設計 |
| [docs/TROUBLESHOOTING.md](docs/TROUBLESHOOTING.md) | トラブルシューティング |

---

## 📜 ライセンス

MIT License

---

**楽しい brew ライフを！** 🍺
