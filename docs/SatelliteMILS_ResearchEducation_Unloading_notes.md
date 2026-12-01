# 衛星バスMILS：学生向けスライド解説

更新日：2026-12-01。全34枚。電源系は現行Simscape回路を反映。

10～17ページ：電源系の構成・電力経路・回路全体・太陽電池・蓄電・7負荷・SOC監督制御・演習。
新しい回路図は2026-12-01に現行モデルから取得。既存のGNC・センサー等の図は継続利用。
アンローディング版に残した1200秒の性能図は電源導入前の参考結果。現行回路での結果と混同しない。

## 1. 衛星バスの研究・教育を、 実行できるモデルでつなぐ

対象は衛星の機能構成・制御・電源を学ぶ学生。モデルを開いて信号をたどり、計算式と期待する振る舞いを照合する。電源の10～17ページは現行Simscape回路を使用。詳細なアルゴリズム・数式はSatelliteMILS_ModelGuide.mdを併読する。

## 2. 研究の再現と、学生の理解を同じ基盤で支える


## 3. 要求から実装までを、ひとつの実験として扱う

実装の詳細説明よりも、要求→モデル→実験→検証→考察の一連の流れを伝える。System ComposerとRequirements Toolboxは設計の説明性、MILS/SILSはモデルとコードの一致確認を担う。SIL一致は制御性能や実機の適合性を自動的に保証するものではない。
出典：docs/design.md、docs/requirements-definition.md、apps/B2BRunner.m。

## 4. 衛星バス全体｜GNC・電源・センサーを閉ループで接続

ReferenceOrbit
独立したKepler基準

FlightSoftwareGNC
航法・誘導・姿勢制御

Spacecraft dynamics
運動・駆動・地磁場・電源

Sensors / Visualization
測定生成・ログ・再生

真値 → 測定 → 制御指令 → 実トルク → 運動、という循環を追う。
出典：models/SatelliteMILS.slx。図は2026-12-01の現行モデルから取得。説明注釈を一時非表示にして撮影し、本文とモデルのDirty状態を復元。モデルの実装・配線は変更していない。

## 5. 基準軌道・誘導｜実モデルの中を読む

Kepler基準軌道からLVLH座標系と目標姿勢・軌道角速度を生成。LVLHの計算はMATLAB Function内へインライン展開済み。式と座標系はSatelliteMILS_ModelGuide.mdの基準軌道・誘導の節を参照。図は既存モデル画面を保持。

## 6. GNC全体｜3つの機能と入出力の接続

SatelliteGNCはNavigation、Guidance、AttitudeControlの3機能。測定状態・基準軌道・トラッカ更新を受け、推定状態・姿勢誤差・トルク指令を返す。図は継続利用。詳細な式は解説書を参照。

## 7. Navigation｜EKFと姿勢伝播の実装

軌道EKFはGNSS位置・速度の6状態を二体RK4で予測・補正。姿勢は新規有効トラッカ取得値と既知遅延を使用し、更新間はジャイロでQuaternionを伝播。姿勢MEKFではない。MATLAB Function内に状態更新の計算を展開済み。出典：解説書、resources/model-algorithms/propagateAttitude.m。

## 8. AttitudeControl｜信号をたどって制御則を読む

最短Quaternion誤差に姿勢比例ゲインを適用し、目標軌道角速度を加える。内側PIは出力飽和とclamping anti-windup。計算内容はMATLAB Function内で可視化。出典：解説書、shortestArcError.m、SatelliteGNC/AttitudeControl。

## 9. Spacecraft dynamics｜電源制約を受けて衛星が運動する

6DOF
J2軌道・剛体姿勢を積分

Actuators
ホイール・磁気トルカ

MagneticEnvironment
機体系の地磁場を計算

PowerSystem
発電・蓄電・配電・熱
実測値から駆動比を返す

運動の積分と電気回路は0.02 s、GNCと電源監督制御は0.1 s。
出典：models/SatelliteMILS.slx / Spacecraft dynamics。図は2026-12-01の現行モデルから取得。説明注釈を一時非表示にして撮影し、本文とモデルのDirty状態を復元。モデルの実装・配線は変更していない。

## 10. PowerSystem｜環境・電気回路・監督制御の役割

Illumination
食・入射角から照度を作る

BusLoads / PCDU
負荷要求と優先給電を決定

ElectricalNetwork
実電圧・電流・電荷を解く

Telemetry / ThermalState
収支・不足電力・温度を計算

バッテリSOCはSimscapeの電荷から取得。別のエネルギー積分器で代用しない。
出典：SatelliteMILS / Spacecraft dynamics / PowerSystem。図は2026-12-01の現行モデルから取得。説明注釈を一時非表示にして撮影し、本文とモデルのDirty状態を復元。モデルの実装・配線は変更していない。

## 11. 電力の流れ｜発電・蓄電・7負荷の関係

現行回路の機能図。線はエネルギー経路を示す概念図であり、物理保存ポートの接続図は次ページ。配電優先順はdistributePower.m。バッテリとバスは双方向。

## 12. Simscape回路全体｜物理ポートで電気収支を解く

SolarPower
Solar Cellと平均コンバータ

EnergyStorage
Battery・バス容量・センサ

BranchLoads
7系統の電力指令と電流

Electrical Reference
基準電位とローカル解法

保存ポートは電気接続、物理信号は計測・指令。計測後はSimulink信号へ変換。
出典：PowerSystem / ElectricalNetwork。図は2026-12-01の現行モデルから取得。説明注釈を一時非表示にして撮影し、本文とモデルのDirty状態を復元。モデルの実装・配線は変更していない。

## 13. 太陽電池とコンバータ｜照度から実電力へ

Solar Cell
60直列セル・25℃固定

照度
食・入射余弦を反映

実発電
Vpv × Ipv を計測

バスへの供給
実測電力 × 効率0.95
× 配電係数0～1

固定動作点28 Vの平均モデル。PWMスイッチング・MPPT探索は含まない。
出典：ElectricalNetwork / SolarPower; computeIllumination.m。図は2026-12-01の現行モデルから取得。説明注釈を一時非表示にして撮影し、本文とモデルのDirty状態を復元。モデルの実装・配線は変更していない。

## 14. 蓄電とDCバス｜電荷と電圧過渡を保持する

Battery
有限電荷：2.857 Ah
公称80 Wh相当・28 V
内部抵抗：0.08 Ω

SOC
ネイティブ電荷 / 定格Ah

DCバス容量
0.005 F・初期28 V
電流過渡を吸収

放電電流を正とし、dq/dt = −Ibat / 3600 [Ah/s]。内部抵抗損失はIbat² R。
出典：ElectricalNetwork / EnergyStorage。図は2026-12-01の現行モデルから取得。説明注釈を一時非表示にして撮影し、本文とモデルのDirty状態を復元。モデルの実装・配線は変更していない。

## 15. 7負荷の枝回路｜電力指令を実電流へ変換する

枝ごとの電流指令
I = P指令 / max(Vbus,20 V)

20 V以上
定電力負荷

20 V未満
電流を制限して給電

実給電
P実 = Vbus × I枝

電圧低下・優先配電・遮断による未供給電力をログで区別して考察する。
出典：ElectricalNetwork / BranchLoads; computePowerTelemetry.m。図は2026-12-01の現行モデルから取得。説明注釈を一時非表示にして撮影し、本文とモデルのDirty状態を復元。モデルの実装・配線は変更していない。

## 16. SOC監督制御｜低電力でも重要機能を優先する

出典：resources/model-algorithms/distributePower.m、docs/power-bus-mils.md。SOC≤0.10で通常から駆動停止へ直接移行する条件もある。復帰は省電力を経由。駆動比は実トルク・磁気モーメントへ反映する。

## 17. 電源の演習｜収支・温度・姿勢のつながりを説明する

出典：computePowerTelemetry.m、computeThermalStep.m、docs/power-bus-mils.md。熱モデルはSimulinkの集中定数モデル。電気回路の熱保存ポートとの連成ではない。KCL残差、未供給電力、温度、姿勢を同じ時刻で観察する。

## 18. Actuators｜電源制限と角運動量容量を受ける駆動系

通常のmode 3
ホイール＋磁気アンロード

電源からの駆動比
ホイール・コイル指令へ反映

ホイール容量
各軸 ±0.05 N m s

実トルク
駆動応答・容量制限後の
トルクを6DOFへ渡す

電源制限は角運動量更新前に適用。保持中のhと機体との結合は残る。
出典：Spacecraft dynamics / Actuators; resources/model-algorithms/wheelMomentumStep.m。図は2026-12-01の現行モデルから取得。説明注釈を一時非表示にして撮影し、本文とモデルのDirty状態を復元。モデルの実装・配線は変更していない。

## 19. Sensors｜真値を測定状態と更新フラグへ変換

GNSS前段はICRFToGPSCoordinates、後段はGPSToICRFCoordinates。Central Body Coordinate Transformを用いて位置・速度のICRF/ECEF変換を行い、LLA/NEDへ変換する。速度には地球自転項を含み、真の局所NED基底を使う。GPS水平3m・垂直3mは精度パラメーターであり、単純に各軸標準偏差3mと扱わない。現設定のEKF位置測定共分散は18m²。GyroscopeはThree-axis Gyroscope、cfg.gyroNoisePower=[1e-10 1e-10 1e-10]。自由落下・重心配置を仮定しg感度入力はゼロ。センサー値はMeasurement[13]へ結合し、真値からGNCへのバイパスを避ける。
出典：docs/design.md、REQ_SAT_003/013/014。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:25。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。未加工画像もdocs/presentation-snapshotsへ保存。

## 20. GNSS・Gyroscope｜誤差モデルのブロック構成

GNSS前段はICRFToGPSCoordinates、後段はGPSToICRFCoordinates。Central Body Coordinate Transformを用いて位置・速度のICRF/ECEF変換を行い、LLA/NEDへ変換する。速度には地球自転項を含み、真の局所NED基底を使う。GPS水平3m・垂直3mは精度パラメーターであり、単純に各軸標準偏差3mと扱わない。現設定のEKF位置測定共分散は18m²。GyroscopeはThree-axis Gyroscope、cfg.gyroNoisePower=[1e-10 1e-10 1e-10]。自由落下・重心配置を仮定しg感度入力はゼロ。センサー値はMeasurement[13]へ結合し、真値からGNCへのバイパスを避ける。
出典：docs/design.md、REQ_SAT_003/013/014。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:50、SatelliteMILS:60。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。未加工画像もdocs/presentation-snapshotsへ保存。

## 21. StarTracker｜測定生成と配送タイミングの内部

QuaternionMeasurementは3軸角度雑音cfg.trackerSigmaRadと取付バイアスcfg.trackerBiasRadを回転ベクトル→Quaternionとして真値へ乗算する。雑音20/20/100 arcsec、バイアス5/-3/2 arcsec。AvailabilityAndTimingはtrackerEnabled、角速度ノルム3deg/s以下、指定欠測区間外の条件を評価する。取得周期0.2秒、配送遅延0.1秒。例：t=0取得→0.1秒配送、0.2取得→0.3秒配送。starTrackerUpdateは新規有効測定の配送パルス、validは有効性、ageは最後の取得からの時間で受信前は-1。GNCは新規測定でのみ補正する。星画像・視野・迷光はこの工学的誤差モデルには含まない。
出典：docs/matlab-function-implementation.md、docs/magnetic-and-star-tracker.md、REQ_SAT_012/015。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:198、SatelliteMILS:201。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。未加工画像もdocs/presentation-snapshotsへ保存。

## 22. MagneticEnvironment｜座標変換と地磁場計算

MagneticEnvironmentはWorld Magnetic Model 2020に測地位置とdecimal yearを入力し、NED→ECEF→ICRF→Bodyへ変換、nTをTへ変換する。MagnetorquerControlは独立したCコード生成用参照モデル。mode0はdirectTorque=torque、m=0。mode1はm=cross(B,torque)/dot(B,B)。mode2は差分dB/dtを時定数0.5秒でフィルタし、K=2e6 A m² s/TでB-dot制御。各軸±2A m²へ制限し、|B|<5e-6 Tではmode1/2のm指令をゼロにする。コイル時定数0.1秒、tau=m_actual×B。GNCとともにSIL対象なのは磁気制御ソフトウェアで、WMM・コイル・cross-productはホストプラントで計算する。磁力計誤差・機体残留磁場・機上測定との時分割は未実装。WMM係数は対象年を確認する。
出典：docs/matlab-function-implementation.md、docs/magnetic-and-star-tracker.md、REQ_SAT_011/016/017。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:146（下段は同じ撮影画像の局所拡大）。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。未加工画像もdocs/presentation-snapshotsへ保存。

## 23. 磁気制御｜ホイール協調・配分・B-dotを切り替える

現行mode 3はホイール姿勢制御と磁気アンローディング。磁気配分・B-dot・低磁場保護・指令飽和はMATLAB Function内にインライン展開済み。実磁気モーメントは電源駆動比とコイル一次応答を受け、m×Bで実トルクを生成。出典：magneticAllocation.m、SatelliteMILS_ModelGuide.md。

## 24. リアクションホイール｜角運動量を追跡する

集中定数の直交3軸ホイールモデル。hNext=h-step*tau_rw。角運動量を切り捨てず、実現可能な反作用トルクを事前制限。機体等価入力はtau_rw+tau_mtq-cross(omega,h)。詳細と制約はdocs/momentum-unloading.md。

## 25. 電源導入前の参考比較｜磁気アンローディング

この図と数値は電源系統導入前の1200秒比較。現行Simscape電源モデルでの性能確認結果として扱わない。現在の実装の説明は電源章および解説書を参照。

## 26. Visualization｜信号ログとシナリオ再生の実装

VisualizationのLevel-2 MATLAB S-Function satelliteScenarioSink.mはtruthとreferenceOrbitを0.5秒ごとに収集し、終了後にcreateMILSScenario.mでエフェメリス衛星として再生する。pointAtへq_BIを渡して機体の姿勢も一致させる。ライブ描画ではない。B2B比較は可視化の間引きサンプルではなくlogsout全信号を使用し、各信号の元の時刻で比較する。ログ名はtruth,referenceOrbit,measurement,navigation,torque,appliedTorque,pointingError,magneticField,magneticMoment,magneticTorque,starTrackerUpdate,starTrackerValid,starTrackerAge。B2BRunnerは同じSatelliteMILSをNormal/SILの順に実行、名前・型・次元・時刻を検査、差分を集計しSDI compareRunsでも評価する。許容値max(AbsTol,RelTol*abs(MILS))、時間許容0、整数/logical完全一致。MATとCSVを実行別に保存する。
出典：scripts/satelliteScenarioSink.m、scripts/createMILSScenario.m、apps/B2BRunner.m、REQ_SAT_009/019/020/021。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:39。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。未加工画像もdocs/presentation-snapshotsへ保存。

## 27. 同じ基盤で、授業課題と研究テーマを展開

研究の入口として、既存実装のパラメーター変更で試せる4テーマを紹介。全テーマの性能を一括保証するのではなく、実験仮説と評価指標を学生に設定させる。トラッカ欠測中はジャイロで姿勢伝播、磁気単独では磁場平行方向にトルクを出せない制約がある。比較研究ではbaselineと変更ケースの設定・ログを保存する。
出典：SatelliteMILSWorkbench.m、docs/matlab-function-implementation.md、docs/magnetic-and-star-tracker.md。

## 28. Runひとつで、MILS → SILS → 全ログ比較

現行モデルは34ログ・99スカラーチャンネルを同じ初期条件のNormal/SILで比較。ここに掲載したGUI画像は旧300秒ケースの操作例。現在の比較結果とは分けて読む。SILの初回は対応Cコンパイラーによるビルドが必要。出典：apps/B2BRunner.m、docs/b2b-gui.md。

## 29. 現行モデルの100秒実行｜航法・姿勢・電源を評価

出典：現行100秒実行の記録とSatelliteMILS_ModelGuide.md。34ログ・99スカラーチャンネル。Normal/SILは99/99一致。位置推定RMS 1.4895 m、測定RMS 7.0919 m、終了姿勢誤差0.0906°、バス最低電圧27.4001 V。条件を変えた場合は再評価する。

## 30. 「なぜこのモデルか」を要求と結び付けて説明

正本：requirements/SatelliteRequirements.slreqx、docs/requirements-definition.md。47件のDraft機能要求。リンクは実機適合性の検証完了を示さない。旧モデル記述はSatelliteMILSVerification.slreqxに分離。

## 31. 4つの演習から、卒業研究・共同研究へ広げる

4回の授業を確約する提案ではなく、学習ステップの例。学部では基準モデルの理解とパラメーター比較、大学院では推定・制御手法や検証方法の拡張に比重を置く。MATLAB/Simulink、制御・推定、座標変換の基礎知識に応じて課題範囲を調整する。評価は正しい値だけでなく再現可能な設定、根拠のある指標、考察も含める。
根拠：本PJの既存機能を用いた活用案。実施済み講義や導入実績の主張ではない。

## 32. まずは研究・授業のテーマを1つ、持ち寄りませんか

ここで本編を締める。対象となる研究テーマ・授業科目、学生人数・前提知識、使えるMATLAB製品とCコンパイラー、既存モデルやデータの有無を聞く。次回は成功条件を1つ定義し、基準実行と1条件変更の比較を行うスコープを合意する。費用・期間・サポート範囲は未確定であり、本資料で約束しない。

## 33. 補足｜現在の実装と、研究として拡張できる領域

支援可能性の議論に使う補足。右側の要素は現状未実装または未検証の拡張領域であり、今すぐ利用できる機能として提示しない。機体モデルの精度は基準パラメーターに依存し、実機特性の同定は別途必要。並進軌道を変更する推進制御は本テンプレートの対象外。
出典：README.md、docs/design.md、docs/customization.md。

## 34. 補足｜導入環境とデモの始め方

まずSatelliteTemplate.prjを開き、ワークベンチでrunSILB2B=falseとしてMILSを実行。実行結果の保存先はプロジェクト起動時に作成。必要製品の詳細はREADME.md。SILは対応Cコンパイラーも必要。
