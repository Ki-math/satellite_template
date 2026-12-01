# 検証記録

## 2026-11-19: SatelliteMILSによる閉ループMILS/SILS比較

新GUIからSatelliteMILSを300 sずつ実行し、GNCとMagnetorquerControlの両方をNormal→SILへ切り替えた。J2、固定ステップ0.02 s、GNC/測定0.1 s。成果物は `work/b2b/20261119_122817_101/`。

| 確認 | 結果 |
|---|---|
| 全13ログ・64成分 | 全成分の許容内サンプル率100%、PASS |
| SDI compareRuns | WithinTolerance=64、その他の分類=0 |
| 最大絶対差 | 6.9805e-15（各信号の単位） |
| 許容差 | Abs=1e-9、Rel=1e-8、Time=0 |
| 参照モード・Dirty・ログ設定・乱数状態の復元 | すべて一致 |
| 姿勢誤差（300 s） | 約0.0178 deg |
| 位置推定RMS / 測定RMS | 約2.4178 m / 7.2937 m |
| Quaternionノルム誤差 | 2.2204e-16 |
| 要求・アーキテクチャ | 21件Draft、ID維持、実装/アーキテクチャリンク検査PASS |
| 比較ユニットテスト | 11件PASS |
| 実SIL統合テスト | 1件PASS（2秒、両参照モデル、実行後の状態復元） |
| MATLAB Code Analyzer | 変更した6コードファイルで指摘0件 |
| Projectチェック | 12/12 PASS |

[GUI画面](b2b-closed-loop-gui.png)、[全成分CSV](b2b-closed-loop-results.csv)、[システムモデル](architecture-requirements.png)、[要求定義書](requirements-definition.md)。

比較テストでは並び順、数値差、許容差、整数、NaN、欠落、時間ずれ、型、空ログ、重複名、行列形状を確認した。J2時の二体エネルギー・Kepler一致は診断値として扱った。MATLAB接続の300秒応答制限に一度達したが、MATLABは処理を継続し、保存結果・停止状態・設定復元を改めて確認した。

以下は変更前のハーネス試験等の履歴。現在のB2B入口はSatelliteMILSである。



MATLAB R2026b、地球低軌道の基準ミッション、固定ステップRK4 0.02 s、GNC 0.1 sで確認。

## 汎用GUI・磁気制御・スタートラッカ追加後

現在のユーザー設定であるJ2重力を維持して検証した。300秒の姿勢誤差は約0.0178度、軌道EKF位置RMSは約2.42 m。J2が有効なため、下に残した従来の二体エネルギー・Kepler一致の基準値は、このケースの合否には使用しない。

| 追加検証 | 結果 |
|---|---|
| 汎用GUIからSatelliteGNCのSIL比較 | 17成分PASS |
| 同じGUIからMagnetorquerControlのSIL比較 | 6成分PASS（非ゼロのB-dot指令を確認） |
| 許容差ゼロの差異検出ケース | 浮動小数点差を検出しFAIL表示 |
| スタートラッカ角度雑音の実測標準偏差 | 19.88 / 20.26 / 99.28 arcsec |
| スタートラッカ欠測・再捕捉 | PASS、欠測中もGNC姿勢はジャイロで伝播 |
| 磁気配分のモーメント上限 | 2.0 A m²/軸以内 |
| 磁気トルクの磁場直交性 | PASS |
| B-dot試験の600秒後回転エネルギー比 | 0.4146（初期値の約41%） |

汎用ツールの実装はapps内の2クラス、衛星に固有の入力作成はMILSWorkflowのアダプターに分離している。GUIは保存ケース読み込み、2種類の入出力構成、実行、結果行の選択による波形表示を確認した。

![B2B GUI](b2b-gui.png)

## 以前の二体重力・簡易センサー構成の記録

実行の入口は `SatelliteMILSWorkbench.m` に集約した。パラメーター定義から300秒のシミュレーション、評価表、4面グラフ、satelliteScenario再生、結果保存までの実行を確認。共通処理は `MILSWorkflow` にまとめ、既存の回帰・構成・GPS変換・飽和回復チェックも通過した。評価と再生は、ライブスクリプトがSimulationOutputのメタデータへ保存した実行時cfgを優先する。

| 300秒の基準試験 | 結果 |
|---|---:|
| 初期姿勢誤差 | 13.9891 deg |
| 最終姿勢誤差 | 0.00465 deg |
| 最大指令トルク | 0.000648 N m（上限0.01） |
| 最大印加トルク | 0.000642 N m（上限0.01） |
| 最大印加トルク変化率 | 約0.0027 N m/s（上限0.02） |
| Quaternionノルム最大誤差 | 2.22e-16 |
| 比軌道エネルギーの相対変動 | 1.31e-14 |
| GPS位置測定RMS | 7.294 m |
| EKF位置推定RMS | 2.364 m |
| Spacecraft DynamicsとKepler基準の最大位置差 | 5.33e-8 m |

RMSは初期30秒を除外し、**同じ0.1秒測定時刻**で比較する。離散推定値はプラントの0.02秒刻みの間で保持されるため、更新時刻以外の真値とそのまま比較すると軌道移動による差が混入する。

![Nominal results](nominal-results.png)

![satelliteScenario replay](satellite-animation.png)

Simulinkモデルの更新、MILS/GNCの接続検査、モデル参照シミュレーションターゲットの生成・コンパイル、Embedded Coder ERT C生成を確認。可視化有効のモデル実行からsatelliteScenarioビューアーが生成されることを確認した。表示はモデル内で0.5 sごとに収集した実軌道・姿勢と基準軌道の終了後再生。

追加試験では初期角速度を[0.2, -0.2, 0.15] rad/sに設定し、3軸Nonlinear Second-Order Actuatorの印加トルク上限0.01 N m・変化率上限0.02 N m/sを確認。600秒では姿勢誤差約0.0031度へ収束した。`MILSWorkflow.verifySpecialCases`で再実行できる。

`MILSWorkflow.verifySpecialCases`では、同じMeasurement入力でOrbitReferenceだけを変えるとGNCのトルク出力が変わることを確認。GPSブロックの精度をゼロにした5秒の試験で、ICRF→ECEF→LLA/NED→ICRFの最大誤差は位置5.61e-9 m、速度3.30e-12 m/sだった。satelliteScenarioに読み込んだ初点・終点の位置速度と、渡したクォータニオン時系列もMILS結果との一致を確認した。

GPS専用ブロックの位置雑音と速度・コース誤差モデルを使用するため、以前の理想直交白色雑音モデルとはRMSが異なる。現在の値は上表の専用ブロック構成の測定結果。

System Composerは型辞書を設定し、モデル更新を確認。トップはMILSと同じ5要素・9結線、Spacecraft dynamics内部はActuatorsと6DOFの2要素・3結線。既存コンポーネントのUUIDを維持して階層化した。`MILSWorkflow.verifyArchitecture`でMILSとの階層名比較、公開APIによる再帰的な端点・型検査、要件リンク検査を行う。利用環境のmodel_checkツールにはSystem Composerの接続済みポートを未接続と報告する制約がある。MILSとGNCのmodel_checkは正常。

要件はdraft 10件。アーキテクチャと実装へのImplementリンクを保存する。結果の詳細は実行時にwork/validation.mat、work/validation.csvへ生成。`tests/run_regression.m`から再実行できる。

To Workspaceブロックをすべて除去し、7信号を`logsout`へ移行。回帰チェックはブロック数ゼロ、Dataset内の7信号名、旧形式の個別出力が生成されないことも確認する。評価・描画・シナリオ再生は信号ログを直接参照する。

GNCの5境界ポートを共有ValueTypeへ統一した。入力の次元上書きによる「StateVectorに対して所有インターフェース」という不一致を解消し、`MILSWorkflow.verifyArchitecture`は全階層のコネクタ両端で同じ共有インターフェースUUIDを参照することまで検査する。

Projectを再オープンし、Git認識・ファイル存在・パス・保存状態など12項目のProjectチェックがすべて合格した。ベースワークスペースのcfgを削除した状態でも、データ辞書だけでMILSの実行を確認した。MATLABスクリプトのCode Analyzer指摘はなし。

モデル参照SILのB2Bでは、同じ測定・基準軌道入力を使って生成CコードとNormalモデルを比較する。入力データ、cfg、両モードの信号ログ、モデルチェックサム、許容差と成分別の判定をwork/b2bに保存する。Normal再生と元のMILS出力の一致も判定に含める。

2026-11-19にR2026b / Microsoft Visual C++ 2026で、現在の3,000秒設定を実行した。SatelliteGNC_B2B内のGNC参照ブロックをNormalとSoftware-in-the-loop (SIL)へ切り替え、生成されたSatelliteGNC.exeのSIL実行を確認した。

| SIL B2B | 結果 |
|---|---:|
| 比較時間 / 周期 | 3,000 s / 0.1 s |
| サンプル数 / 出力成分数 | 30,001 / 17 |
| Normal再生と元のMILSの最大差 | 全成分ゼロ |
| Normal/SIL間の姿勢誤差出力の最大差 | 3.5527e-15 deg |
| Normal/SIL間のその他16成分の差 | ゼロ |
| 最大許容差比 / 総合判定 | 3.2492e-7 / PASS |

[成分別判定CSV](b2b-results.csv)と[検証用モデル](b2b-model.png)を参照。元のMILSトルク出力の1サンプルだけに0.001 N mを加えた不整合データも与え、総合FAILとエラー停止を確認した。REQ_SAT_008から検証用ModelブロックをたどれるVerifyリンクを保存している。実行結果の合否は上記CSV/MATで管理する。

実機の性能保証、全故障モード、姿勢MEKF、ホイール飽和、PILは本記録の対象外。要求の判定値はテンプレートの回帰条件であり、各ミッションで承認・変更する。
