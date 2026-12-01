# MATLAB Functionブロックのインライン実装

更新日: 2026-12-01。

[MATLAB Function実装の詳細解説](matlab-function-implementation.md)に、各入力・出力、パラメーターの全要素、式、分岐、状態保持、具体例を記載しています。同じ内容をブロック内の日本語コメントにも追加しました。

SatelliteMILS、SatelliteGNC、MagnetorquerControlの13個のMATLAB Functionブロックで、外部アルゴリズムを呼ぶラッパーを廃止し、計算式・分岐・persistent状態をScript内へ展開しました。ブロックを開くと、その場で処理全体を確認できます。組込みのnorm、dot、cross、minなどは通常のMATLAB演算として使用しています。

| モデル内ブロック | 閲覧・編集用のコード |
|---|---|
| `MagnetorquerControl/AllocationAndBdot` | [magneticAllocation.m](../resources/model-algorithms/magneticAllocation.m) |
| `SatelliteGNC/AttitudeControl/ShortestArcError` | [shortestArcError.m](../resources/model-algorithms/shortestArcError.m) |
| `SatelliteGNC/Guidance/LVLHFrame` | [computeLVLHFrame.m](../resources/model-algorithms/computeLVLHFrame.m) |
| `SatelliteGNC/Navigation/AttitudeEstimate` | [propagateAttitude.m](../resources/model-algorithms/propagateAttitude.m) |
| `SatelliteMILS/Sensors/StarTracker/AvailabilityAndTiming/DeliveryAndAge` | [trackerDelivery.m](../resources/model-algorithms/trackerDelivery.m) |
| `SatelliteMILS/Sensors/StarTracker/AvailabilityAndTiming/MeasurementValidity` | [trackerValidity.m](../resources/model-algorithms/trackerValidity.m) |
| `SatelliteMILS/Sensors/StarTracker/QuaternionMeasurement/AngularErrorToQuaternion` | [rotationToQuaternion.m](../resources/model-algorithms/rotationToQuaternion.m) |
| `SatelliteMILS/Spacecraft dynamics/Actuators/ReactionWheels/MomentumBalance` | [wheelMomentumStep.m](../resources/model-algorithms/wheelMomentumStep.m) |
| `SatelliteMILS/Spacecraft dynamics/PowerSystem/BusLoads/Compute` | [computeBusLoads.m](../resources/model-algorithms/computeBusLoads.m) |
| `SatelliteMILS/Spacecraft dynamics/PowerSystem/ElectricalTelemetry/Compute` | [computePowerTelemetry.m](../resources/model-algorithms/computePowerTelemetry.m) |
| `SatelliteMILS/Spacecraft dynamics/PowerSystem/Illumination/Compute` | [computeIllumination.m](../resources/model-algorithms/computeIllumination.m) |
| `SatelliteMILS/Spacecraft dynamics/PowerSystem/PCDU/Compute` | [distributePower.m](../resources/model-algorithms/distributePower.m) |
| `SatelliteMILS/Spacecraft dynamics/PowerSystem/ThermalState/Compute` | [computeThermalStep.m](../resources/model-algorithms/computeThermalStep.m) |

これらの.mファイルはモデルへコピーするための編集用コードで、シミュレーション中には呼び出しません。`inlineModelAlgorithms`を実行するとファイルの内容を対応するブロックへ反映します。モデル内で直接編集した変更を保持する場合は、再反映前に対応するファイルも更新してください。

パラメーター配列の意味・単位をコメントで記載し、ブロックの入出力・周期・状態保持・SID・結線を維持しています。電源系のSimscape回路も維持しています。

標準Extended Kalman Filterブロックは、公開API上のコールバックとして`orbitStateTransition.m`と`orbitMeasurement.m`を使用します。前者のRK4計算も、4回の微分関数呼び出しをファイル内へ展開しました。設定値を組み立てるヘルパーは、モデルのパラメーター定義で引き続き使用します。

検証: 変更前後の0/1/2/3モードの2 s実行で、34ログ・全時刻・全成分が完全一致しました。mode 3は初期ホイール角運動量を[0.03;-0.02;0.01] N m sとしてアンローディングも作動させています。変更前は保存設定のアクセラレータ、変更後のmode 1〜3は検証用通常モードを使用しました。モデルの保存設定は維持しています。要求リンクと全階層結線の検査も合格しています。

更新前のモデル・Script・比較ログは`work/inline-backup`へ保存しました。

展開後のモデル参照SILも実行し、34ログ・99/99チャンネルが許容差内で一致しました。既存ブロックのSIDと35件の要求リンク、全階層の結線を維持しています。
