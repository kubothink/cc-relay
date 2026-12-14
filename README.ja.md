# cc-relay

[English](README.md) | 日本語

**Claude Code** のサブタスクを、読み取り専用のサブエージェント（**OpenAI Codex CLI**、独立した **Claude Code** プロセス、その他の CLI）にリレーするための、軽量で依存の少ない hooks と skills です。サブエージェントの出力はメインの会話から切り離して扱います。

常駐する MCP サーバーも、大がかりなオーケストレーション基盤も不要です。Claude Code の plugin としてインストールするだけで使えます。

## なぜ cc-relay か

CLI のサブエージェントを MCP 経由で長時間動かすと、タイムアウトやプロセスの固まりが起きやすく、生のログが親セッションに流れ込んでコンテキストを圧迫します。`cc-relay` は Claude Code 標準の **Hooks** と **Skills** だけを使い、次の3つの設計方針でこれを解決します。

1. **イベント駆動のリレー（`UserPromptSubmit` Hook）:** 設計・デバッグ・コードレビューに関するプロンプトを検知し、セカンドオピニオンを求めるよう親エージェントに促すヒントを差し込みます。
2. **読み取り専用のガードレール:** サブエージェントは厳密な読み取り専用モードで動きます（`codex exec --sandbox read-only`、または `claude -p --tools "Read,Glob,Grep" --strict-mcp-config`）。ファイルを編集するのは親の Claude Code セッションだけなので、変更の衝突や競合が起きません。
3. **コンテキストの分離:** サブエージェントの出力は `.claude/tmp/` に書き出し、冗長なログをメインの会話に流しません。

## 前提条件

- [Claude Code CLI](https://docs.anthropic.com/en/docs/claude-code)（`claude`）
- [OpenAI Codex CLI](https://github.com/openai/codex)（`codex`）
- `jq`（hook に渡される JSON の解析に使用）

## クイックスタート

1. このリポジトリを marketplace として追加し、plugin をインストールします。

   ```bash
   claude plugin marketplace add kubothink/cc-relay
   claude plugin install cc-relay@cc-relay
   ```

   Claude Code の中からでもインストールできます。

   ```text
   /plugin marketplace add kubothink/cc-relay
   /plugin install cc-relay@cc-relay
   ```

2. `claude` を起動し、設計・デバッグ・レビューに関する質問をします。`cc-relay` が、コードを変更する前に読み取り専用のサブエージェントへ相談するよう Claude Code に自動で促します。

## 仕組み

1. **きっかけ:** システム設計、リファクタリング、原因調査などを含むプロンプトを送信します。
2. **ヒントの差し込み:** `hooks/relay-hint.sh` が意図を判定し、そのターンのコンテキストに `[cc-relay]` の指示を付け加えます。
3. **分離された実行:** Claude Code が `cc-relay:relay-codex` または `cc-relay:relay-claude` スキルを呼び出し、サブエージェントを非対話で実行して、出力を `.claude/tmp/` に保存します。
4. **統合:** 親の Claude Code が要約を読み、異なる見解をすり合わせたうえで、検証済みの変更だけを適用します。

## レビューゲート（オプトイン）

リレーのヒントは、セカンドオピニオンを*促す*だけです。レビューゲートはそれを*強制*します。Claude がターンを終えようとするたびに、`Stop` hook が Codex（読み取り専用）に未コミットの変更を監査させます。Codex が `BLOCK` と答えた場合はターンが終わらず、Claude は指摘を受け取って検証・修正します。

`~/.claude/settings.json`（またはプロジェクトの `.claude/settings.json`）で有効にします。

```json
{
  "env": {
    "CC_RELAY_REVIEW_GATE": "1",
    "CC_RELAY_REVIEW_TIMEOUT": "180"
  }
}
```

| 変数 | 既定値 | 意味 |
|---|---|---|
| `CC_RELAY_REVIEW_GATE` | `0` | `1` にするとゲートが有効になります |
| `CC_RELAY_REVIEW_TIMEOUT` | `180` | Codex を待つ秒数（hook 自体の上限である 900 未満にしてください） |
| `CC_RELAY_TMP_RETENTION_DAYS` | `7` | この日数より古いリレーとゲートの出力を `.claude/tmp/` から削除します |

動作:

- **リポジトリ全体をレビュー:** ゲートは最初にリポジトリのルートへ移動するため、セッションがサブディレクトリにあっても、未コミットの変更をすべて監査します。
- **スキップする条件:** git リポジトリでない場合、未コミットの変更がない場合、同じ変更がすでにレビューを通過している場合。質問だけのターンではコストがかかりません。
- **ループしない:** ブロックした直後の、同じサイクル内でのターン終了はレビューしません。修正後の変更は、次のターンの終わりにレビューされます。
- **失敗時は通す:** Codex がタイムアウトした場合、エラーになった場合、想定外の形式で答えた場合は、警告を出してターンを通常どおり終えます。厳密さよりも「止まったままにならないこと」を優先する設計です。
- 回答とログは `.claude/tmp/review_gate_<timestamp>.{md,log}` に書き出されます。

リレーのスキルとゲートは、リポジトリのルートにある `.claude/tmp/` に出力します。このディレクトリは専用の `.gitignore`（中身は `*`）付きで作られるため、出力が `git status` に表示されることはなく、プロジェクト自身の `.gitignore` にも手を加えません。`CC_RELAY_TMP_RETENTION_DAYS`（既定は 7 日）より古いファイルは、スキルやゲートが動くたびに自動で削除されます。

## ローカル開発

インストールせずに、作業中のディレクトリから plugin を直接読み込めます。

```bash
claude --plugin-dir /path/to/cc-relay
```

公開前に manifest を検証します。

```bash
claude plugin validate .
```

## 他の CLI への拡張

`skills/relay-codex/SKILL.md` を複製すれば、非対話で動く任意の CLI ツール（たとえば Gemini CLI の `gemini -p "<prompt>"`）を、同じ読み取り専用と `.claude/tmp/` による分離のパターンで追加できます。

## ライセンス

MIT
