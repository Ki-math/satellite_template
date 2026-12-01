# Simscape電源を含む衛星MILS

更新日: 2026-12-01。12 kg・高度500 kmの小型LEO衛星向け分析テンプレート。実機機能要求の正本は[要求定義書](requirements-definition.md)とSatelliteRequirements.slreqx。以下の設計値・旧REQ_SAT_*はMILS実装/検証資料として扱う。

## 構成と開始方法

電源系は **SatelliteMILS / Spacecraft dynamics / PowerSystem** に配置した。トップはReferenceOrbit、FlightSoftwareGNC、Spacecraft dynamics、Sensors、Visualizationの5要素。Spacecraft dynamicsには6DOF、Actuators、MagneticEnvironment、PowerSystemの4要素がある。

PowerSystemはIllumination、BusLoads、PCDU、ElectricalNetwork、ElectricalTelemetry、ThermalStateに分解した。ElectricalNetworkがSimscapeの物理回路で、配電判断・運用モード・駆動制限はSimulinkの監督制御とする。熱状態は集中定数のSimulinkモデルを継続する。

SatelliteTemplate.prjを開き、SatelliteMILSWorkbench.mのcfg.powerを編集して実行する。モデルからのRunも同じ共有辞書を使用する。

```matlab
open('SatelliteMILSWorkbench.m')
% 電源回路を開く
open_system(Simulink.ID.getFullName('SatelliteMILS:395'))
% 実行結果の電源・熱指標
PowerBusAlgorithms.assess(out)
% 5ケースの回帰試験（約2〜3分、初回ビルドは別途）
run_power_bus_regression
% 中断後、同一cfgの完了済み100 sケースを再利用
run_power_bus_regression(true)
```

[モデル図](power-system-model.png) / [検証グラフ](power-bus-results.png) / [数値結果](power-bus-validation.csv)

結線の可読性を改善するため、ElectricalNetwork内部をSolarPower、EnergyStorage、BranchLoadsの表示用サブシステムに整理した。負荷は7系統の順で1行ずつ配置し、電気保存ポートの配線を維持している。計測後のSimulink信号は名前付きローカルGoto/Fromで集約し、長い計測線の交差を減らした。親階層もポート名の間隔と戻り線の経路を調整し、不要な未接続枝線を削除した。変更前後の2 s実行で34ログ・全時刻・全成分が完全一致。ブロックSIDと35件の要求リンクを保持した。

[電気回路の全体配置](simscape-electrical-network.png) / [7負荷の配置](simscape-branch-loads.png)。`layoutSatellitePower`で配置を再適用できる。

トップ階層に残っていた未接続線・枝線3本を削除した。`auditModelWiring('SatelliteMILS')`で全階層の通常信号線と全信号／物理ポートを確認し、保存後にモデルを開き直して未接続ポート0・未接続線0を検証した。`MILSWorkflow.verifyArchitecture`にもこの検査を追加した。[更新済みMILSトップ図](mils-model.png)。

## Simscape回路

ElectricalNetworkでは電気保存ポートで以下を接続する。SimscapeとSimscape Electricalを使用し、Simscape Battery製品は必須ではない。

| 要素 | 実装と設計値 |
|---|---|
| 太陽電池 | ネイティブSolar Cell。60直列セル、1並列ストリング、セルVoc 0.6 V、品質係数1.5、基準1000 W/m²、固定25℃ |
| バッテリ | ネイティブBatteryの有限電荷モデル。満充電OCV 28 V、半容量時26 V、内部抵抗0.08 Ω |
| 電荷容量 | 80 Wh公称相当 / 28 V = 2.857142857 Ah。初期SOC 0.8はchargeのHigh初期ターゲット |
| DCバス | バス容量0.005 F、初期電圧28 VのHighターゲット。電圧過渡・容量電流を保持 |
| 平均コンバータ | PV側Controlled Voltage Sourceとバス側Controlled Current Sourceを物理信号で結合。固定PV動作電圧28 V、効率0.95、配電係数0〜1 |
| 負荷 | CDH、ADCS、TTC、Thermal、Structure、Propulsion、Payloadの7枝。各枝に電流センサ |
| 計測・基準 | 電圧・電流センサ、Electrical Reference、Solver Configuration |
| 解法 | ローカルBackward Euler、cfg.step=0.02 s。軌道・姿勢の既存固定RK4も0.02 s |

照度は1361 W/m²、パネル面積0.24 m²、基準効率0.28、機体系法線[0;-1;0]を使用する。Illuminationは共通Julian epochから低精度太陽方向と円筒影を求め、入射余弦・食・solarScaleを照度へ反映する。面積と効率はSolar Cellの短絡電流を25℃の基準動作点で較正するために使う。実発電はネイティブ電圧・電流の積から計測し、理想電力源として与えない。食ではPV側クランプも0 Vとして逆給電を避ける。

コンバータは固定動作点の平均モデルであり、PWMスイッチングやMPPT探索は含めない。PV側の実測入力電力×効率×配電係数をバスへ渡し、バス側電圧が20 Vを下回ると電流を制限する。入力と出力の差は変換損失・抑制余剰として集中熱へ渡す。

各負荷は電力指令を物理信号で電流指令へ変換する。20 V以上で定電力、20 V未満で定電流となり、実給電はバス電圧×枝電流で求める。電圧低下で供給できない電力を報告する。

## SOC・配電・駆動制限

SOCはネイティブBatteryのcharge出力 / 定格Ah。実電流が放電正の場合、dq/dt = −I/3600 [Ah/s]。旧版のSimulinkバッテリエネルギー積分器を削除した。固定充放電効率は使用せず、損失は内部抵抗のI²Rで評価する。保存cfgとの互換用のchargeEfficiency/dischargeEfficiencyフィールドは回路に作用しない。

PCDUは0.1 s周期で実測SOC・PV電力・電圧を観測する。次の制御期間の電荷余裕から負荷指令とコンバータ係数を制限する。放電予約SOC 0.02、充電天井0.999、充放電電力の監督目標は各40 W。サンプル間の電流過渡と初期コンデンサ電流を保持し、SOCを事後クリップしない。予約SOCは硬い状態下限ではなく、制御遅れの過渡を含めて0〜1の範囲を検証する。

給電優先順はCDH → ADCS → TTC → Thermal → Structure → Propulsion → Payload。標準負荷はCDH 6 W、ADCSセンサ3 W＋ホイール待機1.5 W、TTC待受け2 W、ペイロード12 W。ホイール負荷は実現トルクとロータ速度、コイル負荷は実現磁気モーメントから見積もる。TTC追加送信8 Wは120 sから600 s周期で60 s。展開5 Wと推進25 Wは任意の作動区間で、既定では無効。

| busMode | 移行・復帰 | 駆動と任意負荷 |
|---|---|---|
| 0 通常 | SOCが0.25以下で1、0.10以下で2 | 駆動スケール1 |
| 1 省電力 | SOCが0.35以上で0、0.10以下で2 | 駆動0.35、追加送信・展開・推進・ペイロード停止 |
| 2 駆動停止 | SOCが0.25以上で1 | 駆動0、任意負荷停止 |

ADCS配分不足または観測バス電圧20 V未満でも駆動を0にする。制限はホイールの角運動量更新前と磁気コイル指令へ適用する。hと機体のジャイロ結合を消去しない。cfg.power.enabled=falseは監督制御の駆動制限のみを無効にする検証用バイパスで、物理回路は継続する。

集中熱は容量1200 J/K、初期293 K、有効背景270 K、放熱1.2 W/K。実給電負荷の0.9倍、PVコンバータの入力・出力差、バッテリI²Rを発熱へ加える。285 K以下で8 Wヒータを要求し、290 K以上で停止する。

## ログと要求リンク

既存18ログと電源・熱12ログに4計測を追加し、**34ログ・99スカラーチャンネル**を記録する。Simscape計測は0.02 s、監督制御は0.1 s。

| 追加・更新ログ | 単位・意味 |
|---|---|
| solarPowerW | W、ネイティブSolar Cellの実電圧×実電流 |
| batterySOC | ネイティブ電荷/定格電荷 |
| batteryPowerW | W、バスへの放電が正 |
| branchPowerW / busPowerW | W、実給電7枝/その合計 |
| busVoltageV | V、実バス電圧 |
| batteryCurrentA | A、放電正・充電負 |
| capacitorPowerW | W、バス容量への蓄積が正 |
| busKCLResidualA | I_converter + I_battery − ΣI_load − I_capacitor |
| powerBalanceResidualW | V_bus × 電流収支残差 |
| unservedPowerW | W、要求と実給電の差。意図的な遮断も含む |
| curtailedPowerW | W、PV変換可能電力と実コンバータ出力の差 |
| eclipse / busMode / actuatorPowerScale / busTemperatureK | 食、監督モード、駆動比、集中温度 |

内部物理状態はout.simlogから参照できる。ワークベンチにSOC・電力・モード・温度・バス電圧・電池電流の図と評価表を用意した。

requirements/SatelliteRequirements.slreqxの既存IDを保持し、電源要求をSimscape版へ改訂した。回路収支のREQ_SAT_035を追加し、合計35件のDraft。PowerSystemの移動・内部置換で変わったMILS SIDとSystem Composerの割当を更新し、旧要素へのリンクを置換した。全バスアーキテクチャへの割当も保存した。

[追加要求本文](power-bus-requirements.md) / [リンク一覧](../requirements/power-bus-traceability.csv)。
updateModelDocumentation.mは電源・バス・熱要求の実装割当を再確認し、移動後のリンクを維持する。

## 実行した検証

MATLAB R2026b、Simscape / Simscape Electricalで実行した。

- 20件の単体試験: 実測収支・容量電力・損失・給電優先度・SOC/電圧による監督制御・ヒータ・運用負荷・食。
- Simscape回路単独試験: ネイティブPV発電と電荷更新、電流収支残差約2.5×10⁻¹⁶ A。
- 通常100 s: SOC約0.799991〜0.804579、通常モードを維持。
- 無発電・0.05 Wh相当小容量の10 s試験: 0→1→2のモード、任意負荷遮断、駆動停止とh保持、SOC範囲を確認。過渡込みの最小SOC約0.014096。
- 満充電10 s: SOC上限1を保持し、余剰抑制を計測。
- TTC負荷ステップ10 s: 試験用に5〜7 sの送信区間へ変更。負荷投入による電圧低下と解除後の回復を確認。
- 駆動バイパス2 s: 回路を継続しながら監督スケール1を確認。
- MILS/SILS 2 s: 両飛行ソフトウェア参照をSIL実行し、34ログ・99/99チャンネルが許容差内。参照モード・Dirty状態・乱数状態の復元も合格。
- 全35要求の実装・アーキテクチャリンクと階層・型・電源端子接続を検査。

5ケースの最大電流収支残差は3.3×10⁻¹⁶ A以下、最大電力収支残差は9.1×10⁻¹⁵ W以下。数値CSVと実行MATはdocs/power-bus-validation.csvおよびwork/simscape-power-validation/results.mat。

## 範囲

電源はネイティブPV・有限電荷Battery・バス容量を含む物理回路。コンバータは平均モデル、アクチュエータ負荷と熱系は集中定数近似。セル劣化、配線・接地の詳細、スイッチング、MPPT最適化、実機CPU/センサの電源断・リセット、機構運動、推力・燃料変化は対象外。供給不足時もGNCとセンサの計算は継続する。

更新前モデル・辞書・要求・リンクをwork/simscape-power-backupへ保存した。長時間の従来300/600 s全回帰は今回再実行していない。レビュー・同定前の設計値と要求はDraft。
