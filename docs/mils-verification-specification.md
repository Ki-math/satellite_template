# MILS検証仕様・旧モデル要求（参考）

旧記述の保存先はSatelliteMILSVerification.slreqx。SatelliteRequirements.slreqxは機能要件として修正済みで、この参考文書の旧記述を本文へ戻さない。

この文書のREQ_SAT_*はMILS構成と数値検証の仕様です。実機の機能要求の正本は[実機機能要求定義](requirements-definition.md)とSatelliteFlightRequirements.slreqxです。旧ID・モデルリンクを保持しているため、ここでは旧内容を参考資料として保存します。

# 衛星MILS 要求定義書

更新日: 2026-11-30。状態: **Draft（レビュー前）**。既存21件のIDを維持し、電源・熱・バス負荷・Simscape回路収支の14件を追加した35件のテンプレート要求です。数値は実機保証値ではありません。

正本は `SatelliteRequirements.slreqx`。`requirement-details.json` はモデル内説明・要求セットを再生成するための編集用データです。各要求を実装モデルとSystem ComposerコンポーネントからImplementリンクで参照します。検証方法の記載は試験済みを意味せず、実行結果は `docs/validation.md` と実行別成果物に記録します。

REQ_SAT_022〜035の本文・パラメーター・検証条件は[追加要求定義](power-bus-requirements.md)に記載しています。電源はSimscape回路へ改訂し、Spacecraft dynamics内への移動後の割当へリンクを付け替えました。既存GNCの性能要求は給電制約を受けない試験条件を維持し、低電力時の動作は追加要求で検証します。

追補：mode 3のホイール蓄積・磁気アンローディングは [追加仕様](momentum-unloading.md) と専用テストで扱います。以下の既存要求のスコープ・数値は従来モードを基準とします。

既定ミッション実行はcfg.stopTime=100 s、下記の従来回帰試験は明記した300 sまたは600 s。J2プラントとKepler基準の差は摂動を含みます。質量・慣性・センサー精度・ゲインは共有辞書とワークベンチ由来の仮定値です。追加要求では電源収支・集中熱・構造機構と推進系の電気負荷を扱います。機構運動・推力・画像ベース星検出・実機PILは対象外です。

## REQ_SAT_001 — Plant

**プラントは指定した初期状態と重力モデルで軌道・姿勢を伝播しなければならない。**

初期条件は cfg.r0 [m], cfg.v0 [m/s], cfg.q0（スカラー先頭 ICRF→Body）, cfg.omega0 [rad/s]。cfg.mass=12 kg、cfg.inertia=diag([0.20 0.25 0.30]) kg m^2。入力は機体系トルク [N m]、出力truthはdouble[13]。現設定J2を使用し、点質量への切替は明示的な試験条件とする。cfg.step=0.02 sの固定RK4で有限な状態を出力する。

理由: 閉ループの軌道・剛体姿勢を同じ時刻系で評価する。

検証条件: 300 sの基準実行で全truthが有限。重力モデルと初期値を試験記録に保存。

割当: Spacecraft dynamics/6DOF ／ 実装: `SatelliteMILS:20` ／ 状態: Draft

## REQ_SAT_002 — GNC

**誘導基準は指定した初期軌道から独立したKepler軌道を出力しなければならない。**

OrbitReferenceはdouble[6]=[r_I(3);v_I(3)]、単位mとm/s、周期cfg.Ts=0.1 s。基準は高度500 km・傾斜角51.6 degの円軌道。真値で置換せずGNCの指令源とする。プラントがPoint-massの場合に限り300 sで位置差1 m未満。J2時の差は摂動効果の診断値。

理由: 指令と応答を分離し、摂動時にも基準の意味を保つ。

検証条件: verifySpecialCasesの参照軌道回転でトルク変化1e-4 N m超。点質量試験で基準位置差1 m未満。

割当: ReferenceOrbit ／ 実装: `SatelliteMILS:35` ／ 状態: Draft

## REQ_SAT_003 — Sensor

**センサー群は再現可能な状態測定と姿勢更新情報を供給しなければならない。**

入力truth double[13]をGNSS・スタートラッカ・ジャイロに分配する。出力measurement double[13]=[r_I;v_I;q_BI;omega_B]およびStarTrackerUpdate boolean。cfg.Ts=0.1 sで受け渡し、各ノイズ源のseedは固定。姿勢フレームの取得周期cfg.trackerPeriod=0.2 sと配送遅延cfg.trackerLatency=0.1 sを分離する。

理由: 真値とセンサー測定を分け、MILS/SILSの比較条件を再現する。

検証条件: 同じcfg・seed・初期条件で2回実行し測定ログを一致比較。GNCへtruthがバイパスされていないことを接続検査。

割当: Sensors ／ 実装: `SatelliteMILS:25` ／ 状態: Draft

## REQ_SAT_004 — GNC

**航法は基準試験の位置推定RMSをGNSS測定RMSより小さくしなければならない。**

推定状態はICRF位置速度6状態、測定はmeasurement(1:6)。二体RK4状態遷移と直接観測を用い、cfg.navQ/cfg.navR/cfg.navP0を使用する。cfg.navRの位置対角18 m^2、速度対角0.0027 (m/s)^2。起動状態はcfg.r0/cfg.v0。姿勢と角速度を結合しnavigation double[13]をcfg.Ts=0.1 sで出力する。

理由: 測定雑音を低減する。J2真値に対する二体予測のモデル差を含む試験とする。

検証条件: 300 sの基準試験、30 s超の同一測定時刻で位置3軸二乗和平均の平方根を比較。verifyBaseline。

割当: FlightSoftwareGNC ／ 実装: `SatelliteGNC:10` ／ 状態: Draft

## REQ_SAT_005 — GNC

**誘導は基準軌道に対して地心指向姿勢と軌道角速度を生成しなければならない。**

LVLH: +Z=-r/|r|、+Y=-cross(r,v)/|cross(r,v)|、+X=Y cross Z。q_BIは単位・スカラー先頭。DesiredAttitude double[7]=[q_BI(4);omega_I(3)]、omega_I=cross(r,v)/|r|^2。姿勢誤差には航法推定を使用する。入力rと角運動量が非ゼロのLEOを適用範囲とする。

理由: 地心指向と右手系を一意にし、回転軌道で定常レート誤差を減らす。

検証条件: DCM直交性・det=+1・Z方向を解析式と照合。参照軌道変更の制御権をverifySpecialCasesで確認。

割当: FlightSoftwareGNC ／ 実装: `SatelliteGNC:15` ／ 状態: Draft

## REQ_SAT_006 — GNC

**直接トルク制御時の姿勢誤差は基準初期状態から300 sで0.1 deg未満に収束しなければならない。**

cfg.mtqMode=0。qと-qを同一姿勢として最短回転誤差を計算する。cfg.attitudeGain=0.06、レートPIはcfg.rateP=0.06、cfg.rateI=0.001。軌道角速度を機体系へ変換してフィードフォワードし、計測角速度を負帰還する。PointingErrorDegはdegree。

理由: 基準姿勢追従の合否を明示する。磁気のみのモードへ同じ収束条件を流用しない。

検証条件: verifyBaselineで300 sのpointingErrorが0.1 deg未満。高初期レート[0.2 -0.2 0.15] rad/s試験は600 sで同基準。

割当: FlightSoftwareGNC ／ 実装: `SatelliteGNC:20` ／ 状態: Draft

## REQ_SAT_007 — Plant

**指令および直接駆動トルクは各軸の振幅・変化率上限を守らなければならない。**

cfg.torqueMax=0.01 N m、cfg.torqueSlewMax=0.02 N m/s。3軸は固有角周波数cfg.actuatorNaturalFrequency=10 rad/s、減衰比cfg.actuatorDamping=0.8の二次応答。PI内部に同じ指令上限とclampingアンチワインドアップを適用する。振幅基準は直接トルク経路に適用し磁気トルクとの合成を区別する。

理由: 過大指令と積分器の飽和蓄積を抑える。

検証条件: verifyBaseline/verifySpecialCasesで振幅上限+1e-9、適用トルクの差分傾き上限+1e-6を検査。

割当: Spacecraft dynamics/Actuators ／ 実装: `SatelliteMILS:30` ／ 状態: Draft

## REQ_SAT_008 — GNC

**飛行ソフトウェアは固定周期・固定サイズのインターフェースでCコードとして実行できなければならない。**

cfg.Ts=0.1 s。入力Measurement double[13], OrbitReference double[6], StarTrackerUpdate boolean。出力TorqueCommand double[3] N m, PointingErrorDeg double scalar deg, NavigationEstimate double[13]。SatelliteData.slddとSatelliteInterfaces.slddで型を共有。GNCと磁気制御をモデル参照SIL対象とし、プラント・センサー・可視化はホストシミュレーションを継続する。

理由: 実装コードと閉ループモデルを同条件で比較できる境界を定める。

検証条件: B2BRunnerで実際のSILビルド・実行を成功させる。Normalへの代替実行はしない。

割当: FlightSoftwareGNC ／ 実装: `SatelliteMILS:46` ／ 状態: Draft

## REQ_SAT_009 — System

**可視化が有効な場合はシミュレーション済みの軌道と姿勢を再生しなければならない。**

cfg.scenarioSampleTime=0.5 sでtruthとreferenceOrbitを収集し、終了後satelliteScenarioで再生する。時刻原点はcfg.epochJulianDate。q_BIで機体方向を指定し、2サンプル未満ではビューアーを開かない。B2B実行ではshowSatelliteScenario=falseで表示を抑制する。

理由: 表示負荷を数値比較から分離し、真値との一致を保つ。

検証条件: verifySpecialCasesで再生軌道端点の位置差1e-5 m未満、速度差1e-6 m/s未満、Quaternion内積誤差1e-10未満。

割当: Visualization ／ 実装: `SatelliteMILS:39` ／ 状態: Draft

## REQ_SAT_010 — Plant

**プラントはQuaternionの正規化と選択した重力モデルに適した数値整合性を保たなければならない。**

300 sの基準試験でtruth Quaternionノルム誤差1e-8未満。Point-massの場合のみ比軌道エネルギーv^2/2-cfg.mu/rの相対ドリフト1e-7未満。J2でこの二体エネルギーを保存量の合否指標にしない。cfg.mu=3.986004418e14 m^3/s^2。

理由: 数値誤差と物理的な摂動を混同しない。

検証条件: verifyBaselineが重力モデルを読み取り、条件付きエネルギー検査と全条件の姿勢ノルム検査を実施。

割当: Spacecraft dynamics/6DOF ／ 実装: `SatelliteMILS:47` ／ 状態: Draft

## REQ_SAT_011 — GNC

**磁気制御は選択モードに従い制限付き磁気配分またはB-dot減衰を実行しなければならない。**

cfg.mtqMode=0:直接トルク。1: m=(B cross tau)/|B|^2。2: m=-cfg.bdotGain*dB/dt、cfg.bdotGain=2e6、cfg.bdotFilterTime=0.5 sの指数フィルタ。各軸|m|はcfg.dipoleMax=2 A m^2以下。|B|がcfg.minimumMagneticField=5e-6 T未満ならモード1/2はゼロ磁気モーメント。起動時差分はゼロ。

理由: 磁場に平行なトルクは発生できないという制約を扱い、弱磁場で過大な配分を防ぐ。

検証条件: 弱磁場と各モードの境界試験。verifySensorsAndMagneticsで磁気モーメント上限、600 sデタンブリング回転エネルギー比0.8未満。

割当: Spacecraft dynamics/Actuators ／ 実装: `MagnetorquerControl:3` ／ 状態: Draft

## REQ_SAT_012 — Sensor

**スタートラッカは角度誤差、遅延、欠測および測定の鮮度を表現しなければならない。**

cfg.trackerSigmaRad=[9.696273622e-5 9.696273622e-5 4.848136811e-4] rad（20/20/100 arcsec）とcfg.trackerBiasRad=[2.424068406e-5 -1.454441043e-5 9.696273622e-6] rad（5/-3/2 arcsec）を3軸回転Quaternionに変換し真のqへ乗算・正規化する。cfg.trackerPeriod=0.2 s、cfg.trackerLatency=0.1 s。角速度上限cfg.trackerMaxRate=3 deg/s、cfg.trackerDropout=[-1 -1] s（既定は欠測なし）とcfg.trackerEnabled=1で取得可否を決める。新規有効測定のみupdate=true、配送前age=-1、以後ageは最後の取得時刻からの秒数。

理由: 姿勢測定が常に有効であるという不適切な仮定を避ける。

検証条件: verifySensorsAndMagneticsで角度雑音標準偏差の比誤差15%以内、Quaternionノルム誤差1e-10未満、5–15 s欠測と復帰を検査。

割当: Sensors ／ 実装: `SatelliteMILS:55` ／ 状態: Draft

## REQ_SAT_013 — Sensor

**GNSSは地球自転を含む座標変換でICRF位置速度測定を供給しなければならない。**

ICRF→ECEF→LLA/NED→GPS誤差→ECEF→ICRF。位置LLAは緯経度deg・高さm、速度NEDはm/s。速度変換には地球自転項を含める。局所NED基底は真位置から作る。cfg.gpsHorizontalAccuracy=3 m、cfg.gpsVerticalAccuracy=3 m、cfg.gpsVelocityAccuracy=0.03 m/s、cfg.gpsDecayFactor=0。

理由: センサー雑音と座標変換誤差を分離する。

検証条件: verifySpecialCasesで3精度をゼロにした5 s試験、位置誤差1e-5 m未満、速度誤差1e-6 m/s未満。

割当: Sensors ／ 実装: `SatelliteMILS:50` ／ 状態: Draft

## REQ_SAT_014 — Sensor

**ジャイロは機体系角速度に帯域制限と再現可能な雑音を適用しなければならない。**

入力omega_BI_B [rad/s]、出力double[3] [rad/s]、cfg.Ts=0.1 s。cfg.gyroBandwidth=10 rad/s、cfg.gyroNoisePower=[1e-10 1e-10 1e-10]を各軸に設定しseed固定。自由落下・重心搭載の基準ではg感度への加速度入力はゼロ。

理由: 姿勢伝播に使用するレート測定の帯域と誤差源を定義する。

検証条件: ジャイロ入力・出力の周期と単位を検査。同一seedで出力再現。ノイズ無効の定常レート試験は帯域整定後に入力と照合。

割当: Sensors ／ 実装: `SatelliteMILS:60` ／ 状態: Draft

## REQ_SAT_015 — GNC

**有効な新規姿勢測定がない間は航法がジャイロで姿勢を伝播しなければならない。**

初期姿勢cfg.q0を正規化。有効update時は測定qにomega*cfg.trackerLatencyの回転を乗算して配送遅延を補償。それ以外は前回qにomega*cfg.Tsの回転を乗算し正規化する。古い測定の毎ステップ再適用を禁止する。

理由: 欠測中も連続する姿勢推定を供給する。定角速度の遅延補償でありMEKFではない。

検証条件: 5–15 sの欠測中にupdate=false、navigationのqが有限でノルム誤差1e-10未満、復帰後に更新を再開。

割当: FlightSoftwareGNC ／ 実装: `SatelliteGNC:51` ／ 状態: Draft

## REQ_SAT_016 — Plant

**地磁場環境は軌道位置から機体系磁場をTeslaで供給しなければならない。**

ICRF位置をECEF/測地座標に変換しWorld Magnetic Modelを評価する。cfg.magneticDecimalYear=2020、NED成分nTをTに変換してICRF経由でBodyへ回転する。磁場はdouble[3]、トルク計算と配分の双方へ渡す。

理由: 磁場強度の1e9倍の単位誤りと座標系の符号誤りを防ぐ。

検証条件: 基準軌道で有限値、nT→T倍率1e-9とDCMノルム保持を検査。磁気トルクとBの内積絶対値1e-16未満。

割当: Spacecraft dynamics/MagneticEnvironment ／ 実装: `SatelliteMILS:146` ／ 状態: Draft

## REQ_SAT_017 — Plant

**磁気アクチュエータはコイル応答を通した磁気モーメントからm cross Bのトルクを生成しなければならない。**

入力磁気モーメント[A m^2]と機体系B[T]。cfg.coilTimeConstant=0.1 sの一次遅れ後のmを使用し、tau_B=m cross B [N m]を直接駆動トルクに合成する。magneticMomentとmagneticTorqueをログする。

理由: 磁気配分の指令と物理応答を区別し、磁場直交方向の作用を再現する。

検証条件: モード1の10 s試験で|m|各軸が2+1e-8 A m^2以下、tau・B内積1e-16未満、非ゼロトルク1e-8 N m超。

割当: Spacecraft dynamics/Actuators ／ 実装: `SatelliteMILS:207` ／ 状態: Draft

## REQ_SAT_018 — System

**システムは単位・座標系・時刻を全機能境界で一貫させなければならない。**

ICRF慣性系I、右手機体系B、q_BI=[q0 q1 q2 q3]、DCMはI→B。state[13]=位置m(1:3),速度m/s(4:6),Quaternion(7:10),角速度rad/s(11:13)。cfg.epochJulianDateで共通UTC原点を与える。cfg.Ts=0.1 s、cfg.step=0.02 s、表示周期0.5 s。離散周期はstepの整数倍、トラッカ周期と遅延はTsの整数倍。

理由: 多重周期閉ループの変換・スケジューリングを一意にする。

検証条件: applyConfigurationの周期整合検査、共有ValueTypeの型・次元照合、verifyArchitectureの端点インターフェース検査。

割当: Spacecraft dynamics ／ 実装: `SatelliteMILS:140` ／ 状態: Draft

## REQ_SAT_019 — System

**B2Bは同一MILSモデルの参照モードを切り替えてMILSの後にSILSを実行しなければならない。**

SatelliteMILSとそのサブシステム内のModel Reference（GNC、MagnetorquerControl）を自動検出する。1回目Normal、2回目Software-in-the-loop (SIL)。各実行は同じ初期値・cfg・外部入力・終了時刻・乱数開始状態を使用する。SimulationInputによる一時設定とし、成功・失敗のいずれでもモデルファイルを自動保存せず元の参照モードを保つ。

理由: ユーザーが専用ハーネスや再生Datasetを用意せず閉ループコード差を確認できるようにする。

検証条件: B2BRunnerの実行メタデータで2モードを確認、実行前後のブロックモード・ログ設定・Dirty値を照合。SILビルド失敗はエラーとして保存。

割当: FlightSoftwareGNC ／ 実装: `SatelliteMILS:46` ／ 状態: Draft

## REQ_SAT_020 — System

**B2Bは両実行の全ログ信号を対応付けて一致度と不一致位置を評価しなければならない。**

既存13ログと追加ログを名前で照合し、全成分・全時刻を比較する。重複名、欠落、型/次元/時刻差、空ログは明示的エラー。既定AbsTol=1e-9、RelTol=1e-8、TimeTol=0。浮動小数の許容値max(AbsTol,RelTol*abs(MILS))、整数/logicalは完全一致。NaN/Infは不合格。許容内サンプル率[%]、最大絶対差、RMS差、最初の不一致時刻、合否を記録する。

理由: 信号の一部欠落や補間で差を隠さず、SDI相当の比較を提供する。

検証条件: 比較ユニットテストで差分、時間差、欠落、NaN、logicalの不一致を検出。実機モデルでSDI compareRunsと集計判定を照合。

割当: Visualization ／ 実装: `SatelliteMILS:39` ／ 状態: Draft

## REQ_SAT_021 — System

**GUIはMILSモデル指定とRun操作で実行から比較表示まで完了しなければならない。**

既定モデルSatelliteMILS。RunでMILS→SILS→比較を実行し、処理段階を表示。信号表の選択で2波形と差分・許容差を表示する。終了時刻と絶対/相対許容差は編集可能。Open SDI comparisonで保存ログをSDIへ登録して比較画面を開く。実行中は二重Runとウィンドウ破棄を防ぐ。

理由: 操作を最小化し、差の場所をユーザーが確認できるようにする。

検証条件: GUI起動・Run操作・行選択・SDI比較画面を検証。新しい失敗実行で前回PASSを表示しないことを確認。

割当: Visualization ／ 実装: `SatelliteMILS:39` ／ 状態: Draft
