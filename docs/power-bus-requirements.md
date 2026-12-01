# Simscape電源・熱・バスのモデル検証仕様（参考）

この文書のREQ_SAT_*は分析モデルの実装・検証仕様です。実機の機能・制御・期待動作は[実機要求定義書](requirements-definition.md)とSatelliteFlightRequirements.slreqxを正本とします。

更新日: 2026-11-30。REQ_SAT_022〜035はDraft。正本はSatelliteRequirements.slreqx。MILS、実装対応アーキテクチャ、バス全体へのImplementリンクを保存しています。

[挙動と検証](power-bus-mils.md) / [リンク表](../requirements/power-bus-traceability.csv)

## REQ_SAT_022 — Power

**食の間、電源系は太陽電池の発電電力を0 Wにし、日照時は入射角に応じた放射照度を受けて発電しなければならない。**

cfg.power.solarFlux (1361 W/m²)、panelArea (0.24 m²)、panelEfficiency (0.28)、panelNormalBody ([0;-1;0])、solarScale (1)。共通Julian epochによる太陽方向と円筒影から照度を計算し、Simscape Electrical Solar Cellへ入力する。pvSeriesCells (60)、セルVoc (0.6 V)、pvOperatingVoltage (28 V)、pvReferenceIrradiance (1000 W/m²)、品質係数 (1.5)で25℃の基準動作点を較正。発電電力はネイティブ電圧・電流センサから取得し、理想的な照度比例の電力を直接バスへ与えない。半影・精密ICRF暦は対象外。

理由: 姿勢・食による発電変動を電力設計へ反映する。

検証: 日照・食・逆向き入射を検査。照度0かつPVクランプ0 Vでネイティブ太陽電池出力0 W。

割当: Spacecraft dynamics/PowerSystem/Illumination ／ 実装: `SatelliteMILS:373` ／ Draft

## REQ_SAT_023 — Power

**充電または放電している間、電源系は実電流に応じたバッテリ電荷とSOCを更新しなければならない。**

Simscape Electrical Batteryの有限電荷モデルを使用。cfg.power.nominalVoltage (28 V)、capacityWh (80 Wh相当)から定格電荷容量2.857142857 Ahを設定。initialSOC (0.8)をchargeのHigh初期ターゲットとする。batteryCurrentAはバスへ放電を正とし、dq/dt=-I/3600 [Ah/s]。SOCはネイティブcharge出力を定格Ahで割った値で、別のSimulinkエネルギー積分器は置かない。Vnom 28 V、半容量時26 V、batteryResistance (0.08 Ω)。損失は実I²RとPCDU変換効率 (0.95)から計算し、旧版の固定充放電効率は使用しない。

理由: 化学エネルギーとバス電力の単位・符号・損失を分離する。

検証: 充電・放電のネイティブSOC変化と電流積分を照合。100 s通常運用と太陽電池故障ケースで符号と電荷収支を確認。

割当: Spacecraft dynamics/PowerSystem/ElectricalNetwork ／ 実装: `SatelliteMILS:405` ／ Draft

## REQ_SAT_024 — Power

**蓄積電荷が充放電の保護範囲に達したとき、電源系は給電または充電を制限してSOCを0から1の範囲に保たなければならない。**

cfg.power.batteryReserveSOC (0.02)を放電予約、chargeCeilingSOC (0.999)を充電停止基準とする。PCDUはネイティブSOCと電圧をcfg.Ts (0.1 s)で観測し、次のサンプル期間の電荷余裕から負荷配分と平均コンバータ係数を制限する。maxChargeW/maxDischargeW (各40 W)は監督制御の目標上限。コンデンサの初期過渡や照度急変によるサンプル間電流ピークを理想的に切り捨てない。充電余剰はコンバータで抑制・散逸として記録し、SOC状態を事後クリップしない。

理由: 飽和でエネルギーが消失・生成することを防ぐ。

検証: 満充電初期状態と小容量・無発電の境界試験でSOCが0〜1に留まることを確認。予約SOC近傍で要求給電が減少し、充電天井付近で余剰が計上される。

割当: Spacecraft dynamics/PowerSystem/PCDU ／ 実装: `SatelliteMILS:359` ／ Draft

## REQ_SAT_025 — Power

**供給電力が要求電力に満たない場合、電源系は定義された優先順で負荷へ給電し、供給できない要求電力を報告しなければならない。**

負荷順序はCDH、ADCS、TTC、Thermal、Structure、Propulsion、Payload。PCDUは要求電力、観測したPV電力・SOC・バス電圧から枝別電力指令を配分する。実給電はSimscapeの7枝電流×バス電圧から取得し、電圧がminimumLoadVoltage (20 V)未満では定電流となるため指令より低い電力を許容する。不足には意図的な遮断も含める。監督制御周期cfg.Ts (0.1 s)の過渡を保持する。

理由: 重要負荷と任意負荷の優先順位を明示する。

検証: 供給5 W・CDH要求6 Wで指令をCDHへ5 W、他枝へ0 Wとする。物理電流と実給電、不足電力を照合。

割当: Spacecraft dynamics/PowerSystem/PCDU ／ 実装: `SatelliteMILS:359` ／ Draft

## REQ_SAT_026 — Power

**SOCが設定した閾値を横切ったとき、電源系は省電力または駆動停止へ移行し、復帰閾値に達するまでその状態を維持しなければならない。**

cfg.power.shedSOC (0.25)、restoreSOC (0.35)、criticalSOC (0.10)、recoverSOC (0.25)。busMode=0通常、1省電力、2駆動停止。通常からSOCが0.25以下で1、0.10以下で2へ移行。1から0.35以上で0へ、2から0.25以上で1へ復帰。省電力・駆動停止時はペイロード・展開・推進・追加送信を遮断しTTC待受けとヒータを優先対象として維持する。

理由: 閾値近傍の頻繁な遮断・復帰を防ぐ。

検証: 各閾値の等号・直前・直後と復帰順序を検査。故障時の短い容量試験で0→1→2と負荷遮断を確認。

割当: Spacecraft dynamics/PowerSystem/PCDU ／ 実装: `SatelliteMILS:359` ／ Draft

## REQ_SAT_027 — Power

**省電力または駆動停止の間、アクチュエータは電源系の駆動制限を受け、ホイール角運動量を連続に保たなければならない。**

cfg.power.safeActuatorScale (0.35)。省電力時は駆動指令を0.35倍、駆動停止・ADCS配分不足・観測電圧がbrownoutVoltage (20 V)未満のときは0。ホイールの角運動量更新前の駆動トルクとコイル指令へ適用し、蓄積hとジャイロ結合を保持する。コイルは既存0.1 s応答で減衰。cfg.power.enabled=falseは監督制御の駆動制限だけを無効にする検証用バイパスで、Simscape回路は継続する。

理由: 電力制限をプラントへ反映し、非物理的な角運動量リセットを避ける。

検証: 故障試験で駆動停止後のmotor reactionが1e-12 N m以内、h変化が1e-10 N m s以内。低電圧入力で駆動0、バイパス入力で駆動1を確認。

割当: Spacecraft dynamics/Actuators ／ 実装: `SatelliteMILS:30` ／ Draft

## REQ_SAT_028 — Bus

**衛星バスは各系統の負荷要求を運用状態とアクチュエータの実現駆動状態から計算しなければならない。**

CDH 6 W、ADCSセンサ3 W、ホイール待機1.5 W、TTC待受け2 W。ホイール負荷は各軸abs(tau×h/wheelInertia)/wheelEfficiency (0.7)、driveLossW (0.5 W/軸)のトルク比二乗を加算。コイル負荷はcoilAxisMaxW (1.5 W/軸)の磁気モーメント比二乗。実現値をcfg.Ts (0.1 s)遅延して要求を計算。センサ画像・CPUリセット・ハードウェア電源断は本モデルの対象外。

理由: 指令だけでなく実現駆動とホイール速度による消費を反映する。

検証: 駆動0時のADCS待機4.5 Wと、指定tau/h/momentに対する非負の電力増分を検査。

割当: Spacecraft dynamics/PowerSystem/BusLoads ／ 実装: `SatelliteMILS:337` ／ Draft

## REQ_SAT_029 — Thermal

**バス温度がヒータ投入温度以下になったとき、熱系はヒータを要求し、停止温度以上になるまで要求を維持しなければならない。**

cfg.power.heaterOnTemperature (285 K)、heaterOffTemperature (290 K)、heaterW (8 W)。thermalCapacity (1200 J/K)、radiatorConductance (1.2 W/K)、backgroundTemperature (270 K)、initialTemperature (293 K)。発熱は実給電×heatFraction (0.9)、バッテリI²R、PV入力と平均コンバータ出力の差（変換損失・抑制余剰を含む）。cfg.Ts (0.1 s)で集中熱状態を更新する。多節点熱・直接太陽吸収は対象外。

理由: 熱負荷を電力設計と連成し、ヒータのチャタリングを防ぐ。

検証: 285 K以下で投入、286 Kで保持、290 K以上で停止。集中熱の更新式と有限・正の温度を検査。

割当: Spacecraft dynamics/PowerSystem/ThermalState ／ 実装: `SatelliteMILS:382` ／ Draft

## REQ_SAT_030 — Power

**MILSは電源・熱系の状態と電力収支を信号ログへ記録し、MILSとSILSで同じログ集合を比較できなければならない。**

既存18ログと電源・熱12ログを維持し、busVoltageV、batteryCurrentA、capacitorPowerW、busKCLResidualAを追加する。合計34ログ・99スカラーチャンネル。Simscape計測はcfg.step (0.02 s)、配電・運用モードはcfg.Ts (0.1 s)。全てlogsout Datasetで取得する。発電・電池・配電負荷はSpacecraft dynamics/PowerSystem内のSimscapeプラントで、Cコード生成対象は既存飛行ソフトウェア参照モデル。

理由: 電源制約の発生条件とMILS/SILSの差を追跡可能にする。

検証: 34ログ・99スカラーチャンネルの短時間MILS→SILS比較とログ単位・周期を確認。

割当: Spacecraft dynamics/PowerSystem ／ 実装: `SatelliteMILS:329` ／ Draft

## REQ_SAT_031 — Bus

**定期送信区間の間、通信系は追加送信電力を要求し、省電力または駆動停止時は待受け電力のみを要求しなければならない。**

cfg.power.ttcStandbyW (2 W)、ttcTransmitW (8 W増分)、ttcStart (120 s)、ttcPeriod (600 s)、ttcDuration (60 s)。区間は開始時刻を含み終了時刻を含まない。実RF波形・帯域・地上局可視性は対象外で、送信可否の電気負荷モデル。

理由: 送信負荷の運用依存性と負荷遮断を確認する。

検証: 120 s開始で要求10 W、180 s終了で2 W、低SOCで供給を待受け2 W以下へ制限。

割当: Spacecraft dynamics/PowerSystem/BusLoads ／ 実装: `SatelliteMILS:337` ／ Draft

## REQ_SAT_032 — Bus

**展開機構が有効で展開区間の間、衛星バスは展開電力を要求し、省電力または駆動停止時はその負荷を遮断しなければならない。**

cfg.power.deploymentEnabled (false)、deploymentW (5 W)、deploymentStart (0 s)、deploymentDuration (5 s)。開始を含み終了を含まない。展開状態、機構運動、慣性変化、展開後の太陽電池面積変更は未実装。

理由: 任意の展開負荷を電源設計に含める。

検証: 無効時0 W、有効時0〜5 sで5 W、低SOCで供給0 W。

割当: Spacecraft dynamics/PowerSystem/BusLoads ／ 実装: `SatelliteMILS:337` ／ Draft

## REQ_SAT_033 — Bus

**推進系が有効で作動区間の間、衛星バスは推進電力を要求し、省電力または駆動停止時はその負荷を遮断しなければならない。**

cfg.power.propulsionEnabled (false)、propulsionW (25 W)、propulsionStart (300 s)、propulsionDuration (10 s)。電気負荷のみで、推力・質量流量・軌道変更は未実装。

理由: 任意推進系の電力優先度を定義する。

検証: 無効時0 W、有効時300〜310 sで25 W、低SOCで供給0 W。

割当: Spacecraft dynamics/PowerSystem/BusLoads ／ 実装: `SatelliteMILS:337` ／ Draft

## REQ_SAT_034 — Bus

**ペイロードが運用開始時刻に達したとき、衛星バスはペイロード電力を要求し、省電力または駆動停止時はその給電を停止しなければならない。**

cfg.power.payloadW (12 W)、payloadStart (0 s)。最下位優先度で給電し、SOC閾値により停止する。観測データ生成・ミッション性能は未実装。

理由: ミッション負荷を衛星バスと電力収支に接続する。

検証: 開始前0 W、開始後要求12 W、低SOC時branchPowerW第7成分0 W。

割当: Spacecraft dynamics/PowerSystem/BusLoads ／ 実装: `SatelliteMILS:337` ／ Draft

## REQ_SAT_035 — Power

**電源系はバス電圧と各枝電流を求め、コンデンサの蓄積変化を含む電流・電力収支を満たさなければならない。**

Simscapeの電気保存ポートで太陽電池・平均コンバータ・有限電荷バッテリ・7負荷・busCapacitance (0.005 F)・Electrical Reference・Solver Configurationを接続する。電流/電圧センサの実測値からI_converter+I_battery−sum(I_load)−I_capacitorを算出。capacitorPowerW=V_bus×I_capacitor、正はコンデンサ充電。powerBalanceResidualW=V_bus×電流収支残差。ローカルBackward Eulerの周期はcfg.step (0.02 s)。バス容量の初期電圧はnominalVoltage (28 V)のHighターゲットで、初期の蓄積エネルギーと電流過渡を保持する。電源系をSpacecraft dynamics内に置き、実現駆動負荷と供給制限を内部で連成する。

理由: 発電・電池の理想電力配分に依存せず、実回路の電圧・電流と蓄積を評価する。

検証: 単独回路とMILSで電流収支残差1e-8 A未満、電力収支残差1e-6 W未満。負荷変化時の電圧降下・回復と、ネイティブ有限電荷Battery/Solar Cellの存在を確認。

割当: Spacecraft dynamics/PowerSystem/ElectricalNetwork ／ 実装: `SatelliteMILS:395` ／ Draft
