# トラブルシューティング

## よくある問題

### "Another instance is already running" エラー
前回の実行が不完全に終了した可能性があります。
```bash
rm /tmp/brew-maintain.lock
```

### "Command not found: gtimeout" エラー
必要なツールがインストールされていません。
```bash
brew install coreutils
```

### タイムアウトが頻発する
timeout 値が小さすぎる可能性があります。
`~/.brew-maintain-config.toml` で値を増やしてください。

### ディスク容量不足エラー
```bash
brew cleanup --prune=all
```

詳細は README.md を参照。
