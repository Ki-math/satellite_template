# 衛星バス全体と電源系統の論理アーキテクチャ

更新日: 2026-11-30。状態: Draft。対象は既存テンプレートと同じ小型LEO衛星（参考値: 12 kg、高度500 km）。

実機の機能・制御・期待動作の正本は[実機要求定義書](requirements-definition.md)とSatelliteRequirements.slreqx（47件）です。各機器への機能割当はRelateリンクで示します。以下に記載した旧REQ_SAT_*はMILS実装・検証仕様であり、実機機能要求や実機適合の証拠として扱いません。

## 開き方

MATLAB Projectを開き、次を実行する。

```matlab
open_system('architecture/SatelliteBusArchitecture.slx')
```

[全体図](satellite-bus-architecture.png) / [接続検査結果](satellite-bus-connectivity.csv)

モデル内には `PowerDistribution`、`EPSInternal`、`CommandAndTelemetry`、`ThermalInterfaces`、`MechanicalInterfaces` の5ビューを保存。ビューは関連コンポーネントを抽出するもので、コネクタをインターフェース種別だけでフィルタするものではない。EPSInternalで発電・充放電・配電の内部接続を確認できる。トップ接続一覧は[satellite-bus-connections.csv](satellite-bus-connections.csv)。

既存の `SatelliteArchitecture.slx` はMILSと階層を一致させる実装対応モデル。本モデルは衛星バス全体を表す別の論理アーキテクチャであり、既存モデルのID・要求リンクを保持する。機能・論理・物理の3層を新たに作成したものではない。MILSにもPowerSystemを追加済みで、電源・熱とバス負荷を連成する。[挙動仕様と検証](power-bus-mils.md)を参照。

## 系統と責務

| 系統 | 内部構成 | 主な責務 |
|---|---|---|
| EPS | SolarArray / ChargeController / Battery / PCDU | 発電、充放電、蓄電、枝別配電、保護、負荷要求の集約 |
| CDH | FlightComputer / MassMemory / TimeService / FaultManagement | 指令、時刻、データ保存、運用モード、FDIR |
| ADCS | ADCSController / GNSSReceiver / StarTracker / Gyroscope / SunSensor / Magnetometer / ReactionWheels / Magnetorquers | 状態推定、姿勢誘導、姿勢制御、角運動量管理 |
| TTC | Transceiver / Antenna / RFFrontEnd | 地上通信、指令受信、テレメトリ送信 |
| Thermal | ThermalController / TemperatureSensors / Heaters / Radiators | 温度監視、ヒータ制御、排熱集約 |
| Structure | BusStructure / DeploymentMechanisms | 搭載支持、構体、展開機構 |
| Propulsion | PropulsionController / Tank / ValveAssembly / Thrusters | 任意搭載の推進系の指令と状態管理 |
| Payload | PayloadController / MissionInstrument | ミッション機器への給電・指令と観測データ |
| SunEnvironment | 外部環境 | 放射照度、パネル入射角の余弦、食状態 |
| GroundSegment | 外部地上系 | アップリンク・ダウンリンク |

SunEnvironmentとGroundSegmentは衛星外部の要素。衛星バスの重量・電力集計に含めない。Payloadはバスの供給先であり、ミッション固有の詳細は境界内で置換する。ADCSControllerは既存SatelliteGNCのNavigation / Guidance / AttitudeControl、センサ・アクチュエータは既存SatelliteMILSの対応要素に相当する。追加ポートを含むため、既存GNC挙動モデルへの直接リンクは設定していない。

## 電源系統

SolarArray → ChargeController → PCDU → 各系統の専用給電枝。
ChargeController → Batteryは充電、Battery → PCDUは放電。BatteryのSOC・電圧・電流・温度をChargeControllerとPCDUへ送る。PCDUから充電制御とバッテリへ指令を返す。SolarArrayへのIlluminationInで日照・食・姿勢の影響を受け渡す。

CDH、ADCS、TTC、Thermal、Structureの展開機構、Propulsion、Payloadそれぞれに独立した電源出力と負荷要求入力を設けた。枝別の遮断・復帰と優先順位を後から定義できる。CDHからEPSへ指令を送り、EPSから電源状態をテレメトリで返す。EPS内部機器の発熱をPCDUで論理的に集約し、Thermalへ送る。

PCDU、FlightComputerなどの中央機器は、系統境界の情報を内部機器へ配分・集約する論理責務も持つ。構体からの支持情報や内部発熱の集約は、中央機器を通る物理経路を意味しない。Tank、Radiators、AntennaのStatusは系統で監視・推定する状態であり、受動部品が自律的に通信することを意味しない。

## インターフェース契約

`architecture/SatelliteBusInterfaces.sldd` をモデルへリンクし、全ポートに共有インターフェースを設定。

| インターフェース | 要素（単位） | 用途 |
|---|---|---|
| PowerFlow | Voltage (V), AvailablePower (W), Enabled (1) | 給電能力と枝の有効状態 |
| PowerDemand | RequestedPower (W), Current (A) | 負荷側の電力要求と消費電流 |
| Command | Mode, Enable, Sequence (1) | 系統へのモード・有効化指令 |
| Telemetry | Health, Mode (1), Temperature (K), Timestamp (s) | 共通状態ヘッダ |
| EnergyStatus | StateOfCharge (1), Voltage (V), Current (A), Temperature (K) | バッテリ状態 |
| Illumination | Irradiance (W/m²), IncidenceCosine, Eclipse (1) | 太陽電池への環境入力 |
| DataLink | Sequence, Valid, Payload (1) | データ転送の仮契約 |
| MechanicalMount | Mass (kg), Force (N), Torque (N m) | 支持・荷重の論理契約 |
| ThermalFlow | HeatRate (W), Temperature (K) | 排熱・温度の論理契約 |

全要素は現時点でscalar double。Enabled / Enable / Eclipse / Validは0または1、SOCは0〜1を想定。符号はCurrentを各枝の消費／各充放電経路の流れ方向に正、HeatRateを排熱側への流れに正とする。共通Telemetryは詳細なEPS状態をすべて運ぶものではない。DataLink.Payloadはプレースホルダであり、パケット形式・配列長・通信帯域は未定義。MechanicalMountのForce/Torqueはスカラーの契約案であり、3軸荷重や剛体結合の計算には拡張が必要。

接続の向きは情報・電力供給の論理的な向き。電源リターン、接地、ハーネス、二重化、逆流、熱伝導・放射、流体系を解くSimscapeの保存ポートではない。

## 追加要求案

以下はアーキテクチャ作成時の要求案。MILS実装時にREQ_SAT_022〜035として具体化し、SatelliteRequirements.slreqxへDraft登録してMILS・実装対応アーキテクチャ・本バスアーキテクチャへリンクした。[追加要求本文](power-bus-requirements.md)が現在の要求定義であり、以下のBUS-*は正式IDではない。過電流・低電圧の詳細回路要求など未実装の案は、正式要求の検証済み範囲に含めない。

| ID | 要求案 | 検証方法 |
|---|---|---|
| BUS-EPS-001 | 発電量は日照・食と太陽電池入射角を反映すること。 | 日照／食／入射角変更時の発電解析 |
| BUS-EPS-002 | 充放電損失と負荷を反映してSOCを管理すること。 | 軌道周期のエネルギー収支とSOC上下限確認 |
| BUS-EPS-003 | 負荷枝ごとに給電状態・負荷要求を管理すること。 | 接続検査と枝別遮断／復帰試験 |
| BUS-EPS-004 | 過電流・低電圧・低SOC時の保護と復帰条件を定義すること。 | 閾値境界とヒステリシスの故障注入試験 |
| BUS-CDH-001 | CDHは各系統の指令と状態を管理すること。 | 指令・テレメトリ経路検査 |
| BUS-ADCS-001 | 電力制限と姿勢による発電変化をADCS/EPS間で整合させること。 | 太陽指向・低電力時の連成シミュレーション |
| BUS-TTC-001 | 地上指令とダウンリンクデータをCDHへ接続すること。 | 指令受信とデータ送信の経路検査 |
| BUS-THM-001 | 機器排熱とヒータ負荷を熱・電源設計へ反映すること。 | 熱収支とヒータ電力収支 |
| BUS-STR-001 | 各搭載系統の支持と展開機構の電力要求を定義すること。 | 荷重・展開・電力インターフェースレビュー |
| BUS-PROP-001 | 推進系搭載時は給電・指令・状態・排熱をバスに接続すること。 | 搭載構成レビュー |
| BUS-PLD-001 | ペイロードの電力要求、指令、状態、観測データを定義すること。 | インターフェースレビュー |

## 検証結果と残作業

MATLAB R2026bで作成・保存。トップ10要素、階層全体41コンポーネント・227コネクタ。子要素を持つ全9スコープで `getUnconnectedPorts` が0件。全コンポーネントの境界ポートに型付き共有インターフェースがあることをassertで確認した。構造チェック用MCPツールはMATLABへの接続に失敗したため、公開APIによる接続検査で代替した。

ダイアグラム更新は「すべてのコンポーネントがバーチャル」の診断で終了する。挙動を持たないアーキテクチャのため、実行可能なモデルとしてのコンパイル・型整合検証やMILS/SIL試験は完了していない。

MILSのSpacecraft dynamics/PowerSystemにSimscape Electrical電源を配置し、ネイティブ太陽電池・バッテリ・DCバス容量・7負荷の電圧と電流を計測する。SOC、低電力・低電圧時の駆動制限、集中熱も連成した。35件のDraft要求をMILSと本アーキテクチャに割り当てている。詳細保護回路、冗長構成、実機同定値は未確定。推進系と展開機構は電気負荷のみで、DataLinkやMechanicalMountのプレースホルダを詳細挙動実装済みと扱わない。
