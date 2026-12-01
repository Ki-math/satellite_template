# 共有プロジェクトの構成

この教材は、地球低軌道衛星の姿勢・航法・電源・熱を閉ループで理解し、要求と機能・実装の関係を調べるためのMATLABプロジェクトです。MATLAB R2026bで確認しています。必要な製品はREADMEの「製品と環境」を参照してください。

## 学習する順序

1. `SatelliteMILS_ModelGuide_v3.pdf` で実装機能と数式を読む。
2. `SatelliteTemplate.prj` を開き、`SatelliteMILSWorkbench.m` の設定と実行の節を読む。
3. 最初はワークベンチの `runSILB2B=false` としてMILSを実行し、姿勢誤差・軌道・バス電圧を観察する。
4. `models/SatelliteMILS.slx` から各機能を開き、MATLAB Functionブロック内の式・分岐・状態更新を解説書と照合する。
5. System ComposerとRequirements Toolboxで、衛星バスの機能構成と要求リンクを確認する。
6. パラメーターを一つずつ変更し、変化の理由を説明する。Cコンパイラーを準備した後、SIL比較・回帰試験へ進む。

## プロジェクトに含めるもの

| 場所 | 用途 |
|---|---|
| `SatelliteTemplate.prj` | パス・起動処理・ファイル登録を管理する入口 |
| `SatelliteMILSWorkbench.m` | 設定・実行・評価・可視化・任意のSIL比較の入口。過去の実行出力は含めない |
| `models/` | MILS、GNC、磁気制御とB2Bハーネス。`.slmx` は要求とのリンクを保存 |
| `architecture/` | 衛星バスとMILSのSystem Composer構成、インターフェース辞書、要求リンク |
| `data/` | パラメーター辞書とモデル表示用アイコン |
| `requirements/` | 機能要求、検証仕様、互換用要求セット、編集・トレーサビリティ用データ。正本は `SatelliteRequirements.slreqx` |
| `scripts/` | 実行の共通処理、EKFコールバック、可視化、モデル・資料の更新、検証用処理 |
| `apps/` | MIL/SIL比較GUIと実行エンジン |
| `tests/` | 回帰試験とアルゴリズム試験のソース |
| `resources/model-algorithms/` | MATLAB Functionブロックへ展開する編集用コード。変更後の反映は `inlineModelAlgorithms` |
| `resources/implemented-functions.json` | モデル内の機能説明を更新する元データ |
| `resources/project/` | MATLAB Projectの登録・パス・ショートカット等の管理情報。削除しない |
| `docs/` | 解説書、機能要求の説明、検証結果の要約、参照画像、発表資料と説明ノート |

発表資料は全体説明用の `SatelliteMILS_ResearchEducation.pptx` / `.pdf` と、磁気アンローディングを扱う `SatelliteMILS_ResearchEducation_Unloading.pptx` を残しています。解説書の編集元はMarkdown、配布版PDFは修正済みのv3のみです。

発表資料は2026-12-01に更新し、全体版32枚・アンローディング版34枚としました。両方にPDFと発表者ノートを添え、10～17ページに現行電源系の章を追加しています。電源導入前のアンローディング性能図は参考結果として明記しています。図の再取得はMATLABの `exportPowerPresentationFigures`、既存スライドの更新とPDF出力はPowerPointを用いる `scripts/updateTeachingSlides.ps1` で行います。

## 同梱しないもの

`work/` の過去のシミュレーション結果・生成Cコード・作業バックアップ・PDF生成用画像、`cache/` と `tests/slprj/` のキャッシュ、`.slxc`・MEXバイナリ・`.asv`、解説書の旧PDF、発表資料へ埋め込み済みの重複スナップショットを削除しました。発表用に再出力できるアンローディングの4画像は残しています。

プロジェクトの起動処理 `initializeProjectWorkspace` が `work/`、キャッシュ、コード生成の保存先を作ります。実行後に生成物が増えてもGitには含めません。生成結果を共有するときは、実行条件・結果・評価を選んで別途渡してください。

Git管理対象の内容を配布する場合は、コミット後に `git archive --format=zip --output=SatelliteTemplate.zip HEAD` を使うと、`.git/` と生成物を含まないZIPを作れます。
