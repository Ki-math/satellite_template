# 小型LEO衛星 MILS テンプレート設計

初期対象は地球低軌道の小型衛星。数値はテンプレート用の設計値であり、実機の要求・機体同定値に置換する。

## 境界と構成

MILSは環境・剛体運動、センサー、参照GNC、トルクアクチュエータ、モデル内アニメーションを閉ループ接続する。GNCだけを離散・固定サイズ・Cコード生成対象とし、描画とプラントを含めない。

トップはReferenceOrbit、FlightSoftwareGNC、Spacecraft dynamics、Sensors、Visualizationの5要素。Spacecraft dynamics内にActuators、6DOF、MagneticEnvironment、PowerSystemを配置する。PowerSystemはIllumination、BusLoads、PCDU、ElectricalNetwork、ElectricalTelemetry、ThermalStateに分解し、ElectricalNetworkにSimscape Electricalの太陽電池・有限電荷バッテリ・DCバス・7負荷・センサを接続する。GNCとSensorsの既存階層を維持し、System Composerも同じ階層・名称で表す。電源・熱の仕様と検証は[衛星バスMILS](power-bus-mils.md)を参照。

Navigationは標準Extended Kalman Filterで位置速度6状態を推定する。スタートラッカの新規有効測定で姿勢を補正し、更新間隔と欠測中はジャイロで伝播する。EKFの状態遷移だけを2体問題のRK4関数として供給する。GuidanceはReferenceOrbitから受け取る基準位置速度からLVLHのDCMを作り、標準DCM→Quaternionブロックを通す。AttitudeControlは航法推定をフィードバックとし、標準クォータニオン演算、姿勢比例ゲイン、軌道角速度フィードフォワード、Discrete PID Controller（PI設定）で構成する。

姿勢ゲイン0.06、レートPIのP=0.06・I=0.001。PIDブロック内部の出力制限とclampingアンチワインドアップを有効にする。Control System Toolboxのtf/pid/feedback/poleで内側ループの連続近似を確認し、最終評価は離散制御器を含む非線形MILSで行う。

## 座標系・インターフェース

- 慣性系I: 地心を原点とするICRF方向の非回転座標系。SI単位 (m, s, kg, rad, N m)。地球固定座標系とは区別する。
- 機体系B: 右手系。DCM C_BIは慣性系ベクトルを機体系へ変換する。
- クォータニオン: スカラー先頭 [q0 q1 q2 q3]、C_BIに対応。qと-qは同じ姿勢。
- LVLH指向: +Zは地心、+Yは軌道角運動量の反対、+Xは軌道進行方向。
- GNC入力Measurementはdouble[13]。1:3=r_I、4:6=v_I、7:10=q_BI、11:13=omega_BI_B。出力はTorqueCommand[3]、PointingErrorDeg[1]、NavigationEstimate[13]。
- GNC第2入力OrbitReferenceはdouble[6]。ReferenceOrbitの位置[1:3]・速度[4:6]を0.1 sごとに与える姿勢誘導指令源。推進系による並進軌道追従制御は含めない。
- GNC境界ポートは共有ValueTypeを直接使用する。Measurement/NavigationEstimateはStateVector、OrbitReferenceはOrbitVector、TorqueCommandはTorqueVector、PointingErrorDegはAngleScalar。SatelliteData.slddからSatelliteInterfaces.slddを参照する。Inportの次元は-1（ValueTypeから継承）とし、個別の所有インターフェースを作る次元の上書きを避ける。
- DesiredAttitudeはdouble[7]。1:4=目標q_BI、5:7=軌道角速度のICRF成分。標準DCMブロックで角速度を機体系へ変換する。
- サンプル周期: GNCとセンサーは0.1 s。プラントは固定ステップ0.02 s。アニメーションは間引き表示。
- 初期軌道: 高度500 km、円軌道、軌道傾斜角51.6度。初期姿勢はLVLHから小角度オフセット。
- 基準機体: 質量12 kg、主慣性モーメント [0.20, 0.25, 0.30] kg m^2、各軸トルク限界0.01 N m。

## 初期版の物理モデル

PlantはAerospace Blocksetの **Spacecraft Dynamics**。衛星専用ブロックで軌道・姿勢運動を計算する。現在のユーザー設定であるJ2を維持する。Kepler基準との差と二体エネルギーは参考値となる。ReferenceOrbitは **Orbit Propagator / Kepler (unperturbed)**。基準軌道をGNCの指令入力と可視化へ供給する。プラントの真値をGNCの測定入力へバイパスする接続ではない。

GNSSは専用 **GPS** ライブラリブロックを使用する。位置はGeodetic（緯度・経度deg、高度m）、速度はNED。前後をICRFToGPSCoordinates / GPSToICRFCoordinatesに分け、標準Central Body Coordinate Transformで位置と速度をICRF⇔ECEF変換し、LLAとNEDの標準変換を接続する。速度には地球自転項を含める。センサー内の真の局所NED基底で誤差を発生し、同じ基底でICRFへ戻す。

GPS精度パラメーターは水平3 m、垂直3 m、速度0.03 m/s、DecayFactor=0、固定seed。R2026bのこの設定では位置雑音標準偏差は約sqrt(2)×3 mとなるため、EKFの位置Rは18 m²。速度は対地速度・コース誤差を含むため、速度Rは保守的に3×0.03² (m/s)²とする。ゼロ平均の理想直交雑音とは異なり、バイアス推定は今後の拡張対象。

スタートラッカは3軸角度雑音・取付誤差をQuaternionとして乗算し、周期、遅延、欠測、角速度上限、有効更新フラグと年齢を扱う。ジャイロは **Three-axis Gyroscope**、帯域10 rad/s、固定乱数seed。自由落下・CG搭載の基準条件としてg感度への入力はゼロとする。GPSの疑似距離処理、星画像・視野喪失、姿勢MEKFは拡張対象。

アクチュエータはAerospace Blocksetの **Nonlinear Second-Order Actuator** を各軸に使用する。固有角周波数10 rad/s、減衰比0.8、トルク限界±0.01 N m、トルク変化率限界0.02 N m/s。ブロックの変位・速度制限を、それぞれトルク・トルク変化率の応答モデルとして設定する。mode 3ではReactionWheelsで角運動量蓄積・容量制限・ジャイロ結合を扱い、磁気アンローディングを行う。詳細はmomentum-unloading.md。プラントは固定RK4、0.02 s、GNC・測定は0.1 s。

可視化は **satelliteScenario**。Visualization内のLevel-2 MATLAB S-Functionが0.5 sごとに真値・基準軌道を収集し、終了後にエフェメリス衛星として再生する。pointAtに実際のq_BI時系列を渡す。基準軌道、地上軌跡、機体座標軸を表示し、SmallSat.glbは可視性のため2万倍に拡大する（物理計算には影響しない）。エポックはcfg.epochJulianDateでプラントと一致させる。ライブ更新ではなく終了後の再生で、showSatelliteScenario=falseなら無効化できる。採取時刻が2点未満の短いシミュレーションではビューアーを開かない。

## 検証

MILSの結果記録は信号ログのみを使用し、To Workspaceブロックは置かない。34信号を`logsout` Datasetへ保存し、取得は`out.logsout.get('名前').Values`。連続信号はソルバー刻み、離散信号は自身の周期で記録する。Visualizationのうち値を消費しない監視用入力はTerminatorで終端し、その手前の信号をログする。satelliteScenario用の表示サンプル収集はシミュレーション専用ブロックで継続する。

モデル更新と接続検査、閉ループ収束、トルク上限、軌道エネルギーの保持、姿勢正規化、GNC Cコード生成とモデル参照SILのB2B比較を確認する。B2BはSatelliteMILSをMILS→SILSの順に実行し、GNCと磁気制御のModel Referenceモードを切り替える。初期条件・cfg・乱数状態をそろえ、全34ログ・全成分・全サンプルを比較する。SDI compareRunsも使用し、タイムシフトは許容しない。試験しきい値はテンプレートの回帰条件でありミッション要求ではない。PIL、実機プロセッサ、センサー喪失、ホイール飽和、詳細擾乱・故障モードの保証は別途必要。

MBSEはMILSに対応する構成アーキテクチャを提供する。左からReferenceOrbit、FlightSoftwareGNC、Spacecraft dynamics、下側にSensors、右上にVisualizationを置く。Spacecraft dynamicsを開くとActuators→6DOFと、真値から地磁場を求めるMagneticEnvironmentが見える。既存コンポーネントを移動して識別子を維持し、旧Plantを6DOFに改名した。GNCコンポーネントはlinkToModelでSatelliteGNCを挙動モデルとして参照。その他は同じ要求へのImplementリンクで実装との対応を表す。SatelliteInterfaces.slddのValueTypeで型・次元・単位を定義する。要求35件はdraftとして保存する。既存12件のID・リンクを維持し、追加要求にも実装とアーキテクチャからImplementリンクを付与する。各機能のモデル内注釈・Descriptionに入出力・周期・処理・検証基準を記載する。要求定義書は[こちら](requirements-definition.md)。`MILSWorkflow.verifyArchitecture`はトップ階層とSpacecraft dynamics・PowerSystemの子要素名をMILSと比較する。

R2026bの実ライブラリと公開APIを確認して構築した。参照資料はMathWorksのSpacecraft Dynamics、Orbit Propagator、GPS、Central Body Coordinate Transform、Extended Kalman Filter、Three-axis Gyroscope、Discrete PID Controller、Nonlinear Second-Order Actuator、satelliteScenario、pointAt、systemcomposer.arch.Component.linkToModel、slreq.createLink。


詳細は [磁気トルカとスタートラッカ](magnetic-and-star-tracker.md)、[汎用B2B GUI](b2b-gui.md) を参照。GNCの第3入力StarTrackerUpdateは新規有効姿勢測定の到着を示すboolean。
