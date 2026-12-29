# Pixelodgeの画像

| ファイル | 使う所 | 今の大きさ |
|---|---|---|
| `splash_art.png` | 起動画面の絵 | 368×150 |
| `logo_text.png` | 起動画面の名前の文字(背景は透明) | 47×9 |
| `logo_icon.png` | 家のマーク(背景は透明)。起動画面、「Pixelodgeについて」、ヘルプのメニュー、アプリのアイコン | 16×16 |

## 差し替える手順

1. 同じ名前のPNGで上書きする。大きさと縦横比は違ってもよい。絵は枠に合わせて切り取られ、マークと文字は縦横比のまま、決まった高さに収まる。
2. アプリのアイコンと、起動した直後に出る絵を作り直す。Pythonと[Pillow](https://pypi.org/project/pillow/)を使う。

   ```
   pip install pillow
   python Misc/icons/make_icons.py
   ```

   `assets/graphics/icons` の `icon.ico`(Windowsのexe)、`icon.icns`(macOS)、`icon.png`、`pxo.ico`、Androidのアイコンと、`assets/graphics/splash.png` が新しくなる。
3. Godotのエディタで開き直し、書き出す。
