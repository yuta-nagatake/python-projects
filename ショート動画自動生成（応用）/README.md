# Horror Shorts Generator

Python・FFmpeg・VOICEVOX を用いた縦型ショート動画のローカル自動生成ツールです。台本を JSON に記述し、任意の画像素材を指定すると、ナレーションの長さに合わせた動画、字幕、BGM、サムネイル、投稿文を一括生成します。

## 主な機能

- 9:16 / 720×1280 / 24 fps の MP4 出力
- VOICEVOX のローカル API による日本語音声合成
- 読み上げ時間に合わせたシーン切り替えと SRT 出力
- 太めの日本語ゴシック体、赤・黒・白の配色、微細なズーム
- オリジナルの合成ホラー BGM（外部音源のサンプル不使用）と音声ミックス
- サムネイルと投稿用タイトル・説明文・ハッシュタグの生成
- BGM 付きプレビュー生成（VOICEVOX 不要）
- 5種類の短尺動画用サンプル台本。単独完結型のため本編誘導なし。

## 必要な環境

- Python 3.10 以上
- FFmpeg（`ffmpeg` が PATH に登録済みで、libx264 が利用可能であること）
- Pillow（`pip install -r requirements.txt`）
- 日本語フォント（Windows のメイリオ Bold 等、または Noto Sans CJK Bold 等）
- VOICEVOX（音声付き動画を生成する場合のみ。ローカル API の既定ポート 50021）

## 実行方法（Windows）

```powershell
python -m pip install -r requirements.txt
ffmpeg -version
```

VOICEVOX を起動した状態で実行します。

```powershell
python main.py
```

`START.bat` のダブルクリックでも同様に実行できます。

ナレーションなしのプレビューは、VOICEVOX を起動しなくても作成できます。

```powershell
python main.py --preview --only 01_psychology --output preview
```

## ディレクトリ構成

```text
horror-shorts-generator/
├── main.py            # 動画生成・音声合成・字幕・BGM・サムネイル・投稿文
├── episodes.json      # 動画の台本とシーン情報
├── config.json        # チャンネル名、速度、音量、フォントなど
├── requirements.txt   # Python依存ライブラリ
├── START.bat          # Windows用実行ファイル
├── assets/            # 任意の素材（Gitで追跡しない）
├── .gitignore
└── README.md
```

`output/` は実行時に作成され、動画ごとに MP4、SRT、サムネイル JPG、投稿文 TXT が保存されます。

## 台本を追加する

`episodes.json` は複数のエピソードを含む JSON 配列です。以下は最小例です。実際の3選動画では `segments` に3つの項目を追加します。

```json
[
  {
    "id": "06_example",
    "title": "深夜の怪談",
    "fiction": true,
    "description": "創作ホラーです。",
    "hashtags": "#shorts #ホラー #怖い話",
    "segments": [
      {
        "label": "閲覧注意",
        "text": "誰もいない部屋から、声が聞こえた。",
        "caption": "誰もいない部屋から、声が聞こえた。",
        "seconds": 2.5,
        "image": "assets/hallway.jpg"
      }
    ]
  }
]
```

- `text`: 読み上げる文章。3選の場合は番号と項目名も含めてください。
- `caption`: 画面上の字幕。省略時は `text` が使用されます。
- `seconds`: BGMのみのプレビューで使う推定秒数。音声付きの場合は実際の音声長に同期します。
- `image`: 台本ファイルを基準とした画像パス。省略すると簡易的なプログラム描画の背景になります。実写風・監視カメラ風の素材は別途用意してください。画像生成AIそのものはこのコードには含まれません。
- `fiction`: 創作の場合は `true` を指定すると、映像と説明文に創作表記が入ります。

## 設定

| キー | 内容 |
|---|---|
| `channel_name` | チャンネル名 |
| `voicevox_url` | VOICEVOXローカルAPIのURL |
| `speaker_id` | 話者ID（null の場合は玄野武宏のノーマルを優先、なければ最初のスタイル） |
| `speed` | 読み上げ速度 |
| `pause` | 各シーン後に追加する間（秒） |
| `bgm_volume` | BGMの音量係数 |
| `bgm_path` | 外部音源の相対パス（null はオリジナル合成BGM） |
| `font_path` | 日本語フォントの絶対パス（null は自動検出） |

## 開発・検証

前回の Ver.3 の音声同期処理をもとに、入力台本と画像から動画を組み立てる汎用実装に再構成しました。Ver.4 の短尺化方針に基づくサンプルも収録しています。

- Linux環境で構文チェックと `--preview --only 01_psychology` の生成テストを実施済み。
- Windows実機およびVOICEVOX接続による日本語音声合成は未検証。
- 音声付き動画の実時間は読み上げ長に依存するため、20〜30秒を保証するものではありません。
- このツールは投稿ファイルを生成するもので、YouTube・TikTokへの自動アップロード機能はありません。
- 動画内容や外部素材の権利・正確性は投稿前に確認してください。

## 利用上の注意

VOICEVOXおよび各キャラクターの最新の利用規約とクレジット条件を確認し、必要な表記を投稿時に追加してください。本ツールは話者名のクレジット候補を投稿文に出力しますが、利用規約を自動判定するものではありません。外部音源・画像は収益化や再配布を含む用途に適した許諾を確認してください。フォントファイルやVOICEVOX本体は同梱していません。

本リポジトリのコードに適用する公開ライセンスは公開者が決定してください。外部ソフトウェアと素材にはそれぞれの利用条件が適用されます。
