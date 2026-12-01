# MATLAB Function実装の詳細解説

更新日: 2026-12-01。ここでは現在の実装の計算式・信号・分岐・状態保持を説明する。機能要件の本文とは分けた実装解説であり、今後実装する機能の説明ではない。

MATLAB Functionを開くと、同じ説明と処理順のコメントをコード内で読める。閲覧・編集用ソースはresources/model-algorithms。コードを反映する場合はinlineModelAlgorithmsを使用する。

## 共通の信号規約

- ベクトルは列ベクトル。位置はm、速度m/s、角速度rad/s、トルクN m、磁場T、磁気モーメントA m²。
- 四元数はスカラー先頭。C_BIは慣性系のベクトルを機体系成分へ変換する。
- 要求電力と実給電は別。電池電流/電力は放電が正、容量電流/電力は容量充電が正。
- 電力枝の順序はCDH、ADCS、TTC、Thermal、Structure、Propulsion、Payload。

## 回路計測measure(14)の対応

| 要素 | 内容 | 単位・符号 |
|---|---|---|
| 1 | 太陽電池実電力 | W、出力が正 |
| 2 | バス電圧 | V |
| 3 | 電池電流 | A、放電正 |
| 4 | ネイティブ電池SOC | 0〜1 |
| 5〜11 | 7枝の電流 | A、消費正 |
| 12 | 変換器からバスへの電流 | A、供給正 |
| 13 | バス容量の電流 | A、容量充電正 |
| 14 | 電池抵抗損失 | W |

## ブロック一覧

- [磁気駆動配分とホイール・アンローディング](#magneticAllocation)：MagnetorquerControl:3
- [最短回転の姿勢誤差ベクトルと角度](#shortestArcError)：SatelliteGNC:41
- [基準軌道からLVLH指向目標を生成](#computeLVLHFrame)：SatelliteGNC:33
- [ジャイロ姿勢伝播と星姿勢の遅延補償](#propagateAttitude)：SatelliteGNC:51
- [星姿勢の配送周期と測定経過時間](#trackerDelivery)：SatelliteMILS:194
- [星姿勢の取得可否判定](#trackerValidity)：SatelliteMILS:188
- [3軸回転ベクトルを四元数へ変換](#rotationToQuaternion)：SatelliteMILS:181
- [ホイール容量を守るトルクと角運動量更新](#wheelMomentumStep)：SatelliteMILS:240
- [実現駆動と作動区間から7枝の要求電力を計算](#computeBusLoads)：SatelliteMILS:341
- [回路の実測値から電力と収支を集約](#computePowerTelemetry)：SatelliteMILS:492
- [太陽方向・食・機体姿勢から入射照度を求める](#computeIllumination)：SatelliteMILS:376
- [SOCと実測電力による配電・駆動監督](#distributePower)：SatelliteMILS:479
- [負荷発熱と電源損失から集中温度を更新](#computeThermalStep)：SatelliteMILS:385

<a id="magneticAllocation"></a>

## 磁気駆動配分とホイール・アンローディング

ブロック: `MagnetorquerControl/AllocationAndBdot`（MagnetorquerControl:3）

[コメント付き実装コード](../resources/model-algorithms/magneticAllocation.m)

### 入力

- torque(3) 機体へ加えたいトルク [N m]
- field(3) 機体系磁場 [T]
- mode 駆動方式: 0=直接トルク, 1=磁気配分, 2=B-dot, 3=ホイール+磁気放出
- h(3) ホイール角運動量 [N m s], rate(3) 機体角速度 [rad/s]
- magneticTorque(3) コイル応答後の実トルク [N m]

### 出力

- directTorque(3) 直接/ホイール反作用トルク [N m]
- dipole(3) 磁気モーメント指令 [A m^2], active アンローディング状態

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 1 | Ts | サンプル周期 | s |
| 2 | maximum | 各軸磁気モーメント上限 | A m^2 |
| 3 | minimumField | 磁場ノルムの下限 | T |
| 4 | B-dot gain | 磁場微分から駆動へのゲイン | A m^2 s/T |
| 5 | filter time | 磁場微分フィルタ時定数 | s |
| 6 | unload gain | 角運動量誤差の減衰ゲイン | 1/s |
| 7 | unload on | 開始する誤差ノルム | N m s |
| 8 | unload off | 停止する誤差ノルム | N m s |
| 9:11 | target h | 目標角運動量 | N m s |

### 計算の流れ

1. 前回磁場と平滑化した磁場微分を保持し、毎周期更新する。
2. mode 0/1/2では直接トルク、磁気配分、B-dotを選ぶ。
3. mode 3ではh-targetのノルムに開始/停止ヒステリシスを適用する。
4. 放出トルクを磁気モーメントへ配分し、実コイルトルクとジャイロ結合を補償する。

### 状態と初期化

previous=前回のfield、derivative=平滑化dB/dt、unloading=開始/停止の保持状態。
初回dB/dtは0。方式変更だけでは磁場履歴をリセットしない。
mode 3以外ではunloading=falseへ戻す。

### 実装範囲と境界条件

m×BではB方向のトルクを作れない。磁気配分は指令のB直交成分を実現する。
mode 1/2の各軸クリップと、mode 3の一様縮小では方向保持の扱いが異なる。
B-dotは観測した機体系磁場の変化を使い、純粋な機体回転成分を分離しない。

<a id="shortestArcError"></a>

## 最短回転の姿勢誤差ベクトルと角度

ブロック: `SatelliteGNC/AttitudeControl/ShortestArcError`（SatelliteGNC:41）

[コメント付き実装コード](../resources/model-algorithms/shortestArcError.m)

### 入力

- q(4) 姿勢差の単位四元数。スカラー先頭。

### 出力

- errorVector(3) 制御用誤差ベクトル、errorDeg 誤差角 [deg]

### 計算の流れ

q0<0ならq全体の符号を反転する。errorVector=-2*qV、角度=2*atan2(|qV|,|q0|)を度へ変換する。

### 状態と初期化

状態保持なし。

### 実装範囲と境界条件

-2*qVは制御に使う表現で、有限角の厳密な回転ベクトルではない。単位四元数を入力する。

<a id="computeLVLHFrame"></a>

## 基準軌道からLVLH指向目標を生成

ブロック: `SatelliteGNC/Guidance/LVLHFrame`（SatelliteGNC:33）

[コメント付き実装コード](../resources/model-algorithms/computeLVLHFrame.m)

### 入力

- state(6)=[慣性系位置 r(3) [m]; 速度 v(3) [m/s]]

### 出力

- C(3,3) 慣性系ベクトルをLVLH成分へ写す行列、omegaI(3) 基準角速度 [rad/s]

### 計算の流れ

h=r×v。Z=-r/|r|を地心方向、Y=-h/|h|を軌道法線の反対、X=Y×Zとする。軸をCの行へ並べ、omegaI=h/(r・r)を求める。

### 状態と初期化

状態保持なし。

### 実装範囲と境界条件

rとhが0ではない軌道状態を前提とする。近ゼロの軌道角運動量や位置に対する退避は実装しない。

<a id="propagateAttitude"></a>

## ジャイロ姿勢伝播と星姿勢の遅延補償

ブロック: `SatelliteGNC/Navigation/AttitudeEstimate`（SatelliteGNC:51）

[コメント付き実装コード](../resources/model-algorithms/propagateAttitude.m)

### 入力

- measured(4) 新規星姿勢四元数、rate(3) 機体系角速度 [rad/s]
- fresh 新規有効測定フラグ、initial(4) 初期姿勢

### 出力

- estimate(4) 推定姿勢。スカラー先頭、単位四元数。

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 1 | sample period | 伝播に用いる周期 | s |
| 2 | tracker latency | 補償する配送遅延 | s |

### 計算の流れ

1. 初回はinitialを正規化して状態にする。
2. fresh=trueでは星姿勢を基準に、遅延期間分の回転を右から乗算する。
3. fresh=falseでは保持姿勢に1周期分のジャイロ回転を乗算する。
4. 最後に正規化して状態と出力を更新する。

### 状態と初期化

persistent stateが前周期の姿勢を保持する。
初回でfresh=falseのときは追加伝播を行わない。

### 実装範囲と境界条件

一定角速度による遅延補償。姿勢のMEKF/共分散更新やジャイロバイアス推定は行わない。
角速度が途中で変化する場合、遅延区間の積分誤差が残る。

<a id="trackerDelivery"></a>

## 星姿勢の配送周期と測定経過時間

ブロック: `SatelliteMILS/Sensors/StarTracker/AvailabilityAndTiming/DeliveryAndAge`（SatelliteMILS:194）

[コメント付き実装コード](../resources/model-algorithms/trackerDelivery.m)

### 入力

- available 受け取った取得可否、time 現在時刻 [s]

### 出力

- fresh 新規有効フレーム、valid 配送可能性、age 最終取得からの経過 [s]

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 1 | Ts | 配送処理周期 | s |
| 2 | period | 星姿勢の取得周期 | s |
| 3 | latency | 配送遅延 | s |

### 計算の流れ

時刻をtick=round(time/Ts)へ換算する。遅延tick以降で取得周期の位相が一致したときfresh=true。取得時刻=time-latencyを保存してageを求める。

### 状態と初期化

lastAcquisitionを保持する。受信前のageは-1。

### 実装範囲と境界条件

周期/遅延はTsの整数倍に設定する前提。validはfreshと異なり、取得周期間でも成立し得る。
ageは受信後ではなく取得後の経過時間。

<a id="trackerValidity"></a>

## 星姿勢の取得可否判定

ブロック: `SatelliteMILS/Sensors/StarTracker/AvailabilityAndTiming/MeasurementValidity`（SatelliteMILS:188）

[コメント付き実装コード](../resources/model-algorithms/trackerValidity.m)

### 入力

- rate(3) 機体角速度 [rad/s]、time 現在時刻 [s]

### 出力

- valid 星姿勢を取得可能な条件が成立

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 1 | maximum rate | 有効な角速度ノルム上限 | rad/s |
| 2 | dropout start | 指定欠測開始。負値で無効 | s |
| 3 | dropout end | 指定欠測終了 | s |
| 4 | enabled | 取得の有効化 | 0/1 |

### 計算の流れ

欠測区間は開始を含み終了を含まない。enabled、角速度上限以下、欠測区間外の3条件をANDで判定する。

### 状態と初期化

状態保持なし。

### 実装範囲と境界条件

星画像、視野遮蔽、太陽迷光は扱わず、取得可否の簡略判定。

<a id="rotationToQuaternion"></a>

## 3軸回転ベクトルを四元数へ変換

ブロック: `SatelliteMILS/Sensors/StarTracker/QuaternionMeasurement/AngularErrorToQuaternion`（SatelliteMILS:181）

[コメント付き実装コード](../resources/model-algorithms/rotationToQuaternion.m)

### 入力

- rotation(3) 軸方向×回転角 [rad]

### 出力

- q(4) スカラー先頭の単位四元数

### 計算の流れ

theta=norm(rotation)。通常は[cos(theta/2);sin(theta/2)*rotation/theta]、theta<1e-12では[1;rotation/2]を計算し、正規化する。

### 状態と初期化

状態保持なし。

### 実装範囲と境界条件

入力はオイラー角ではなく回転ベクトル。小角分岐は0割りを避ける。

<a id="wheelMomentumStep"></a>

## ホイール容量を守るトルクと角運動量更新

ブロック: `SatelliteMILS/Spacecraft dynamics/Actuators/ReactionWheels/MomentumBalance`（SatelliteMILS:240）

[コメント付き実装コード](../resources/model-algorithms/wheelMomentumStep.m)

### 入力

- command(3) 機体への反作用トルク [N m]、h(3) 現在のロータ角運動量 [N m s]

### 出力

- nextH(3) 次状態、reaction(3) 実現トルク、rpm(3) 現在のロータ速度、saturated(3) 制限状態

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 1 | dt | 積分周期 | s |
| 2 | hmax | 各軸の角運動量容量 | N m s |
| 3 | tmax | 各軸トルク上限 | N m |
| 4 | rotor inertia | 各ロータの慣性 | kg m^2 |
| 5 | mode | 3でホイール更新を使用 | 0/1/2/3 |

### 計算の流れ

指令をトルク上限へ制限する。さらに次のhが±hmaxを越えないトルク範囲へ制限し、hNext=h-dt*reactionで更新する。現在hからrpmを求める。

### 状態と初期化

この関数は状態を保持せず、外側の遅延ブロックがhを保存する。

### 実装範囲と境界条件

機体への正の反作用トルクはロータhを減らす。rpmはnextHではなく現在hの値。
mode 3以外は直接トルク近似へ戻し、nextH/rpm/飽和を0にする。

<a id="computeBusLoads"></a>

## 実現駆動と作動区間から7枝の要求電力を計算

ブロック: `SatelliteMILS/Spacecraft dynamics/PowerSystem/BusLoads/Compute`（SatelliteMILS:341）

[コメント付き実装コード](../resources/model-algorithms/computeBusLoads.m)

### 入力

- feedback(9)=[実モータ反作用トルク(3);実磁気モーメント(3);ロータh(3)]
- time [s]、temperature [K]、heater 前周期ヒータ状態

### 出力

- requested(7) 各枝の要求 [W]、nextHeater 次のヒータ状態

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 1 | CDH power | 搭載計算機定常負荷 | W |
| 2 | sensor power | ADCSセンサ定常負荷 | W |
| 3 | wheel idle | ホイール待機負荷 | W |
| 4 | wheel efficiency | 機械電力から電気電力への効率 | 1 |
| 5 | drive loss | 最大トルク時の各軸損失 | W |
| 6 | coil power | 最大磁気モーメント時の各軸電力 | W |
| 7 | torque maximum | トルク比の基準 | N m |
| 8 | dipole maximum | 磁気モーメント比の基準 | A m^2 |
| 9 | rotor inertia | 速度算出用ロータ慣性 | kg m^2 |
| 10 | mode | ホイール機械電力を計上する方式 | 0/1/2/3 |
| 11 | TTC standby | 通信待受け | W |
| 12 | TTC increment | 送信中の追加負荷 | W |
| 13 | TTC start | 最初の送信開始 | s |
| 14 | TTC period | 送信周期 | s |
| 15 | TTC duration | 各送信継続時間 | s |
| 16 | payload power | 観測負荷 | W |
| 17 | payload start | 観測開始 | s |
| 18 | deployment enabled | 展開負荷有効 | 0/1 |
| 19 | deployment power | 展開負荷 | W |
| 20 | deployment start | 展開開始 | s |
| 21 | deployment duration | 展開継続 | s |
| 22 | propulsion enabled | 推進負荷有効 | 0/1 |
| 23 | propulsion power | 推進負荷 | W |
| 24 | propulsion start | 推進開始 | s |
| 25 | propulsion duration | 推進継続 | s |
| 26 | heater power | ヒータ負荷 | W |
| 27 | heater on | ヒータ投入温度 | K |
| 28 | heater off | ヒータ停止温度 | K |

### 計算の流れ

ロータ速度h/Jと実トルクから機械電力を計算する。トルク比二乗の駆動損失と磁気モーメント比二乗のコイル電力を加える。ヒータを温度ヒステリシスで切り替え、送信/展開/推進/観測の時刻条件を加算する。

### 状態と初期化

ヒータ状態は外側の遅延で保持。feedbackは前周期の実現駆動を用いる。

### 実装範囲と境界条件

要求電力であり、実給電とは別。回生をモデル化せず機械電力の絶対値を使用する。
観測は開始後継続、展開/推進は開始を含み終了を含まない区間。
mode 3以外で機械ホイール電力だけを0にし、待機・駆動損失・コイル分は残る。

<a id="computePowerTelemetry"></a>

## 回路の実測値から電力と収支を集約

ブロック: `SatelliteMILS/Spacecraft dynamics/PowerSystem/ElectricalTelemetry/Compute`（SatelliteMILS:492）

[コメント付き実装コード](../resources/model-algorithms/computePowerTelemetry.m)

### 入力

- measure(14) 回路計測値（対応表参照）、requested(7) 要求電力 [W]

### 出力

- monitor(6)=[SOC;電池W;実給電W;不足W;余剰抑制W;収支残差W]
- branch(7) 実枝電力、solarW、capW、kclA、current、voltage、lossW

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 6 | converter efficiency | PV変換可能電力を求める係数 | 1 |
| その他 | compatibility | 18要素の監督配列を共有。他の値はここでは使わない | - |

### 計算の流れ

電圧×電流で各電力を求める。電池は放電正、容量は充電正。生の電流でKCL残差を求め、電圧を掛けて電力残差にする。要求と実給電の差、PVと変換器の差を集約する。

### 状態と初期化

状態保持なし。

### 実装範囲と境界条件

branchは負の電力を0へクリップするがKCLは生の電流で計算する。
不足電力には意図的な負荷遮断も含む。lossWには抑制余剰の散逸も含む。
収支の小ささは回路の整合性であり、機器性能を示す値ではない。

<a id="computeIllumination"></a>

## 太陽方向・食・機体姿勢から入射照度を求める

ブロック: `SatelliteMILS/Spacecraft dynamics/PowerSystem/Illumination/Compute`（SatelliteMILS:376）

[コメント付き実装コード](../resources/model-algorithms/computeIllumination.m)

### 入力

- truth(13)=[r(3);v(3);q(4);omega(3)]、time [s]。使用するのはrとq。

### 出力

- irradiance パネル入射照度 [W/m^2]、eclipse 0=日照/1=円筒影

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 1 | epoch | Julian日付の初期時刻 | day |
| 2 | Earth radius | 球形影の半径 | m |
| 3 | solar flux | 正対時照度 | W/m^2 |
| 4 | panel area | 等価電力換算に使う面積 | m^2 |
| 5 | efficiency | 等価電力換算に使う効率 | 1 |
| 6:8 | panel normal | 機体系単位法線 | 1 |
| 9 | array scale | 照度の有効化/劣化係数 | 1 |

### 計算の流れ

Julian epochと経過秒から日数を求め、低精度太陽方向を計算する。地球後方で円筒半径内なら食とする。姿勢で太陽方向を機体系へ回し、パネル法線との正の内積を照度へ反映する。

### 状態と初期化

状態保持なし。

### 実装範囲と境界条件

平均赤道系による低精度方向、球形地球の円筒影。半影・反射光・距離による照度変化はない。
面積×効率を掛けてから割る演算順を維持する。実PV電力は別の電気回路で求める。

<a id="distributePower"></a>

## SOCと実測電力による配電・駆動監督

ブロック: `SatelliteMILS/Spacecraft dynamics/PowerSystem/PCDU/Compute`（SatelliteMILS:479）

[コメント付き実装コード](../resources/model-algorithms/distributePower.m)

### 入力

- requested(7) 枝要求 [W]、measure(14) 前周期の回路計測、previousMode 前の電源状態

### 出力

- commands(7) 枝電力指令 [W]、fraction PV変換器係数[0,1]、mode 電源状態、scale 駆動比[0,1]

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 1 | Ts | 監督周期 | s |
| 2 | Vnom | 公称電圧（配列互換用） | V |
| 3 | capacity | 定格電荷容量 | Ah |
| 4 | charge target | 監督充電目標 | W |
| 5 | discharge target | 監督放電目標 | W |
| 6 | converter efficiency | PV変換効率 | 1 |
| 7 | shed SOC | 省電力移行 | 1 |
| 8 | restore SOC | 通常復帰 | 1 |
| 9 | critical SOC | 駆動停止移行 | 1 |
| 10 | recover SOC | 駆動停止から省電力復帰 | 1 |
| 11 | safe scale | 省電力時の駆動比 | 1 |
| 12 | enabled | 監督駆動制限の有効化 | 0/1 |
| 13 | TTC standby | 通信の維持電力 | W |
| 14 | reserve SOC | 放電予約 | 1 |
| 15 | charge ceiling | 充電抑制SOC | 1 |
| 16 | minimum voltage | 電流換算の電圧下限 | V |
| 17 | brownout voltage | 駆動停止電圧 | V |
| 18 | PV voltage | PV動作電圧（この関数では未使用） | V |

### 計算の流れ

1. 前のmodeとSOCで0通常/1省電力/2駆動停止を更新する。
2. 省電力/停止では追加送信・展開・推進・観測を抑える。
3. PV電力と放電余裕をCDHから順に配る。
4. 充電余裕を含めた変換器係数を求める。
5. ADCS配分不足・低電圧で駆動を0にする。

### 状態と初期化

modeは外側の遅延で保持。SOCは回路の電荷状態を観測し、この関数では積分しない。

### 実装範囲と境界条件

実給電ではなく監督指令。サンプル遅れ・電圧過渡・容量電流で実給電と差が出る。
電圧下限は換算用、低電圧判定は下限化前のmeasure(2)を使う。
enabled=0は駆動比だけを1へ戻し、負荷配分や状態は継続。

<a id="computeThermalStep"></a>

## 負荷発熱と電源損失から集中温度を更新

ブロック: `SatelliteMILS/Spacecraft dynamics/PowerSystem/ThermalState/Compute`（SatelliteMILS:385）

[コメント付き実装コード](../resources/model-algorithms/computeThermalStep.m)

### 入力

- temperature 現在温度 [K]、served(7) 実給電 [W]、lossW 電源損失/余剰散逸 [W]

### 出力

- nextTemperature 次周期の集中温度 [K]

### パラメーター配列

| 要素 | 名称 | 意味 | 単位 |
|---|---|---|---|
| 1 | Ts | 更新周期 | s |
| 2 | heat capacity | 熱容量 | J/K |
| 3 | conductance | 有効放熱係数 | W/K |
| 4 | background | 背景平衡温度 | K |
| 5 | heat fraction | 給電が発熱となる割合 | 1 |

### 計算の流れ

発熱=f*sum(served)+lossW。放熱=G*(T-Tbackground)。差を熱容量で割り、Tsで陽Euler更新する。

### 状態と初期化

温度は外側の遅延ブロックで保持する。

### 実装範囲と境界条件

単一温度の線形近似。T^4放射、多節点、直接日射は含まない。
Tが背景より低いと放熱項は負になり、背景からの加熱を表す。
heat fractionはヒータを含む全給電枝に一律適用する。

## 式の読み方と具体例

### ホイール容量

機体反作用τとロータ角運動量hは `h_next=h-dt*τ` の符号関係。`-hmax≤h_next≤hmax`を解くと、`(h-hmax)/dt≤τ≤(h+hmax)/dt`。

例: h=0.0499 N m s、dt=0.02 s、容量0.05 N m s、指令τ=-0.01 N m。容量側の下限τ=-0.005 N mへ制限され、次hは0.05となる。状態を後から切り捨てず、先にトルクを制限する。

### 磁気配分

`m=(B×τ_requested)/|B|²`から `m×B=τ_requested−B*(B・τ_requested)/|B|²`。要求の磁場直交成分だけが実現する。BがZ方向なら、要求のX/Y成分を作れてもZ成分は作れない。

### 電源監督

SOCの放電余裕から `ΔQ=(SOC−reserve)*Ah*3600` [C]を求め、`ΔQ/Ts` [A]と換算電圧を掛けて供給可能Wを求める。配電は各枝 `min(desired,remaining)` を順に計算する。

満充電時は充電余裕0なので、変換器係数は負荷だけを賄う比率になる。例: 変換可能PV 30 W、負荷24.5 Wならfraction=24.5/30≈0.817。通常SOCで充電余裕があればfractionは1まで増える。

### 電力収支

例: PV入力50 W、効率0.95、実変換器出力47.5 W、負荷24.5 W、容量充電2 W。電池は21 Wを充電するのでbatteryPowerW=-21 W。`47.5−21−24.5−2=0`。

28 Vなら電池電流=-21/28 A、変換器47.5/28 A、負荷24.5/28 A、容量2/28 A。これらからKCL残差0を求める。電池抵抗損失0.045 Wなら発熱集約lossW=50−47.5+0.045=2.545 W。

### 姿勢増分と誤差表現

回転ベクトル[0;0;0.1] radは四元数[cos(0.05);0;0;sin(0.05)]へ変換する。伝播は現在/測定姿勢にこの増分を右から乗算する。

90度の姿勢差では最短誤差角は90 degだが、制御ベクトルの大きさは2*sin(45度)=約1.414。厳密な回転ベクトル角1.571 radとは異なり、有限角で同じものと扱わない。

### 集中温度

`T_next=T+Ts*(f*ΣP_load+P_loss−G*(T−T_background))/C`。無負荷・損失0、T=293 K、背景270 K、G=1.2 W/K、C=1200 J/K、Ts=0.1 sなら次温度は292.9977 K。

## 説明変更の確認

今回の変更はコメントと説明だけで、全13ブロックのコメント・空白を除いたコードが変更前と一致することを確認する。状態・入出力・周期・結線・要求リンクを変更しない。
