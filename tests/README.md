# テスト

アプリを実際に動かして確かめるテスト。いつ、どれを走らせるかは[CLAUDE.md](../CLAUDE.md)の「テスト」にある。

WindowsのGit Bashで動く。Godot 4.8とPythonが要る。

```
export GODOT="C:/Godot/Godot_v4.8-stable_win64_console.exe"
bash tests/runner/quick.sh               # 基本と、変えたファイルに関係するもの(1〜2分)
bash tests/runner/quick.sh HEAD t71 t126  # 番号を足して走らせる
bash tests/runner/all.sh                 # 全部(約3分)
bash tests/runner/clean.sh               # 作業用のworktreeを片付ける
```

- コミットした内容を試す。まだコミットしていない変更は入らない。
- 作業用のworktree、設定、記録は一時フォルダの `pixelodge-tests` に作る(`PIXELODGE_TEST_DIR` で変えられる)。ふだん使うアプリの設定には触らない。
- 表示スケールは100%で走らせる(アプリの初期値は画面によって違うため)。
- ウィンドウは4つまで、Windowsの別のデスクトップに開く(`runner/hidden.py`)。画面には出ず、使用中のアプリからフォーカスも取らない。1つでも前に出たら失敗にする。手で起動して確かめるときも `python tests/runner/hidden.py Godotの実行ファイル --path . …` を使用する。
- `hidden.py` から起動したアプリは、Discordに接続しない(環境変数 `PIXELODGE_DISCORD=off`)。ほかの方法で計測するときも、これを付ける。
- `FAIL` か `STOPPED` が出たら失敗。記録は `L0` から `L3` の `mix.log` と `own.log`。

| 場所 | 中身 |
|---|---|
| `cases` | テスト。`runner/head.gd` の後につなげて使うので、`extends` は書かない |
| `files` | テストが読むファイル |
| `runner/basic.txt` | いつも走らせる基本のテスト |
| `runner/own.txt` | 別に起動するテスト。1行は、同じ設定のまま続けて起動する組 |
| `runner/base.txt` | テストごとの確認の数。減ったときに気づくため |
| `runner/times.txt` | 前にかかった時間。4つに均等に分けるため |

## 足し方

`cases/t番号.gd` に `_ready()` を書く。`await start()` で始め、`ok("名前", 条件)` で確かめ、`done()` で終える。使える関数は `head.gd` にある。テストの間に設定やプロジェクトは自動で元に戻る。待つときは `create_timer` で長く待たず、待っている状態になるまで `await w(1)` を繰り返す。

## 自分のファイルを使うテスト

次の2つは、環境変数がないと `SKIP` になる。ファイルはリポジトリに入れない。

- `SAMPLE`: EDGE3で書き出したショートカットのファイル(`.edg3keys`)。t61とt62の一部。
- `PALETTE_SAMPLES`: 同じパレットの `a.gpl`、`b.ase`、`c.edg3pal` を入れたフォルダ。t134。
