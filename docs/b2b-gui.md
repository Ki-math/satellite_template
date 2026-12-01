# MILS / SILS ログ比較GUI

Projectを開き、次を実行します。

```matlab
app = ModelB2BApp('SatelliteMILS');
```

MILSモデルを指定して **Run** を押すと、同じモデルをMILS、SILSの順に実行して全ログを比較します。専用B2Bモデルや入力MATファイルの準備は不要です。既定終了時刻は選択モデルのStopTimeを読み取ります。短い動作確認には2秒、閉ループ回帰には300秒など、目的に合わせて変更してください。

SatelliteMILS内部のGNCとMagnetorquerControlの参照モードを1回目はNormal、2回目はSoftware-in-the-loop (SIL)へ切り替えます。プラントとセンサーは両方で同じモデルを使います。初期条件、cfg、乱数開始状態、終了時刻をそろえます。閉ループなので、コードの出力差は後続のプラント状態や測定にも伝わります。

比較は13ログを含む全ログ・全成分が対象です。信号名が一意で、型・次元・時刻が一致することを要求します。追加した信号ログも自動で対象になります。空ログ・欠落・重複・時刻差はエラーとし、補間や時刻ずらしは行いません。

浮動小数点の許容値は `max(AbsTol, RelTol * abs(MILS))`。既定は絶対1e-9、相対1e-8、時間0です。異なる単位のログへ同じ絶対値を適用するため、用途に応じて許容差を決めてください。整数/logicalは完全一致、NaN/Infは不合格です。実数固定サイズtimeseriesとそのbus構造体を扱います。

表に許容内サンプル率（MatchPercent）、最大絶対差、RMS差、最初の不一致時刻、合否を表示します。一致率は相関係数ではありません。行を選ぶとMILS/SILS波形と絶対差・許容値を表示します。**Open SDI comparison** は同じログをSimulation Data Inspectorへ読み込み、`Simulink.sdi.compareRuns`で比較画面を開きます。総合PASSは独自の全サンプル検査とSDI比較の両方が通った場合です。

実行ごとに `work/b2b/<日時>/` へ次を保存します。

- `case.mat`: 設定・変数・乱数開始状態・参照対象
- `mils.mat`: MILS完了時点のログ
- `results.mat`: MILS/SILS出力、比較表、波形、SDI集計
- `channels.csv`, `summary.csv`: 比較結果
- `error.txt`: 失敗時の診断

参照モードとログ設定はSimulationInputの一時設定です。実行エンジンはモデルを保存せず、MATLAB乱数状態も復元します。実行中は再Runとウィンドウ破棄を防止し、失敗時に以前のPASSを表示しません。SILには対応コンパイラーとコード生成製品が必要です。

スクリプトからも同じ処理を使用できます。

```matlab
settings = B2BRunner.defaults('SatelliteMILS');
settings.StopTime = 300;
report = B2BRunner.run(settings, @disp);
B2BRunner.openSDI(report);
```

`MILSWorkflow.verifySILB2B(out)` とワークベンチもこの閉ループ実行を使用します。outから引き継ぐのはcfgと終了時刻です。旧SatelliteGNC_B2B / MagnetorquerControl_B2Bは以前の試験資産として残してありますが、この運用の入口では使用しません。

比較ロジックの回帰テストは `runtests('tests/B2BRunnerTest.m')`、実際のモデル参照SILを含む2秒試験は `runtests('tests/SatelliteB2BIntegrationTest.m')` で実行できます。
