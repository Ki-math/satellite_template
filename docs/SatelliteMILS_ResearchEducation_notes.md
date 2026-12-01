# 衛星GNC：研究・教育機関向け紹介資料

全24枚（実モデルのスナップショット説明12枚、補足2枚を含む）。

既存の全体構成スライドの後、4ページ目の全体図を撮り直し、5〜16ページは実際のSimulinkスナップショットを中心に内部機能を説明。

## 1. 衛星GNCの研究・教育を、
実行できるモデルでつなぐ

想定聴衆：大学・高専・研究所の教員、研究室責任者、衛星GNCを扱う研究者。約10分の初回紹介。本PJは小型LEO衛星の研究・教育用テンプレート。完成したフライト製品としてではなく、既存の研究テーマを持ち込む実験基盤として紹介する。略語：GNC=Guidance, Navigation and Control。MILS=モデルを閉ループで実行するシミュレーション、SILS=生成したソフトウェアをホスト上で実行するシミュレーション。
出典：README.md、docs/design.md、docs/satellite-animation.png。

## 2. 研究の再現と、学生の理解を同じ基盤で支える



## 3. 要求から実装までを、ひとつの実験として扱う

実装の詳細説明よりも、要求→モデル→実験→検証→考察の一連の流れを伝える。System ComposerとRequirements Toolboxは設計の説明性、MILS/SILSはモデルとコードの一致確認を担う。SIL一致は制御性能や実機の適合性を自動的に保証するものではない。
出典：docs/design.md、docs/requirements-definition.md、apps/B2BRunner.m。

## 4. 小型LEO衛星の閉ループモデルから始められる

基準モデルは地心指向を行う小型衛星。軌道の真値、独立したKepler基準、センサー誤差、GNC、トルク応答を含む。軌道EKFは位置・速度の6状態、姿勢はスタートラッカ更新とジャイロ伝播。プラントと描画はSILのコード生成対象に含めない。MILSモデル画面は本PJの実画面。
出典：models/SatelliteMILS.slx、docs/design.md。

## 5. 基準軌道・誘導｜実モデルの中を読む

ReferenceOrbitとSatelliteGNC/Guidanceの内部を説明する。ReferenceOrbitはOrbit PropagatorのKepler（無摂動）で独立した基準位置速度double[6]を生成。Guidance内のlvlhFrame.mでz=-r/|r|、y=-(r×v)/|r×v|、x=y×z、C_BI=[x';y';z']を求め、標準DCM→Quaternionブロックで目標姿勢に変換する。DesiredAttitudeはdouble[7]=[q_BI(4);omega_I(3)]。Quaternionはスカラー先頭、ICRF→Body。+Xは円軌道の進行方向。基準から姿勢を生成する機能であり、推進による軌道追従制御ではない。J2プラントとの差は摂動の診断値。
出典：scripts/lvlhFrame.m、docs/design.md、REQ_SAT_002/005/018。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:35、SatelliteGNC:15。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 6. GNC全体｜3つの機能と入出力の接続

軌道と姿勢は異なる推定ロジック。OrbitEKFは標準Extended Kalman Filter、状態[r_I;v_I]の6状態。orbitStateTransition.mは二体RK4、orbitMeasurement.mは直接観測。cfg.navQ/navR/navP0でノイズと初期共分散を設定、既定navR位置対角18 m²、速度対角0.0027 (m/s)²。プラントはJ2なので推定モデルとの差がある。姿勢はSpacecraftAlgorithms.attitudeEstimateで、初期cfg.q0を正規化。freshなら測定qに角速度×trackerLatencyの回転を乗算、freshでなければ前回qに角速度×Tsの回転を乗算し正規化する。姿勢MEKFやジャイロバイアス推定は含まない。NavigationEstimate=[rhat;vhat;qhat;omega_meas]。
出典：scripts/orbitStateTransition.m、scripts/orbitMeasurement.m、scripts/SpacecraftAlgorithms.m、REQ_SAT_004/015。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteGNC（トップ階層）。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 7. Navigation｜EKFと姿勢伝播の実装

軌道と姿勢は異なる推定ロジック。OrbitEKFは標準Extended Kalman Filter、状態[r_I;v_I]の6状態。orbitStateTransition.mは二体RK4、orbitMeasurement.mは直接観測。cfg.navQ/navR/navP0でノイズと初期共分散を設定、既定navR位置対角18 m²、速度対角0.0027 (m/s)²。プラントはJ2なので推定モデルとの差がある。姿勢はSpacecraftAlgorithms.attitudeEstimateで、初期cfg.q0を正規化。freshなら測定qに角速度×trackerLatencyの回転を乗算、freshでなければ前回qに角速度×Tsの回転を乗算し正規化する。姿勢MEKFやジャイロバイアス推定は含まない。NavigationEstimate=[rhat;vhat;qhat;omega_meas]。
出典：scripts/orbitStateTransition.m、scripts/orbitMeasurement.m、scripts/SpacecraftAlgorithms.m、REQ_SAT_004/015。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteGNC:10。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 8. AttitudeControl｜信号をたどって制御則を読む

ReferenceInverseとQuaternionErrorで目標と推定姿勢との差を求める。attitudeErrorVector.mではq0<0ならQuaternionの符号を反転し、errorVector=-2*qv、errorDeg=2*atan2(norm(qv),abs(q0))*180/pi。外側姿勢比例に、ICRFから機体系へ変換した軌道角速度をフィードフォワードで加え、測定角速度を引く。内側はDiscrete PID ControllerをPI設定で使用、内部出力制限とclamping anti-windupを有効化。周期0.1 s。指令と印加トルクはプラントの駆動応答を介する。0.1度/300秒の基準は直接トルクモードの基準ケースに対して評価する。
出典：scripts/attitudeErrorVector.m、docs/design.md、REQ_SAT_006/007/008。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteGNC:20。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 9. Spacecraft dynamics｜駆動・運動・環境の接続

直接駆動経路ではNonlinear Second-Order Actuatorを各軸に使用。角変位・角速度制限をトルク・トルク変化率の応答モデルとして利用する。磁気トルクは別経路でm_actual×Bとして計算し、直接トルクに加算して6DOFへ入力する。6DOFはAerospace BlocksetのSpacecraft Dynamics、初期cfg.r0/v0/q0/omega0、質量cfg.mass、慣性cfg.inertia。真値state13=[r_I(3);v_I(3);q_BI(4);omega_B(3)]。J2条件では二体エネルギー保存を合否基準にしない。ホイール角運動量蓄積・アンローディングは未実装。
出典：docs/design.md、REQ_SAT_001/007/010/017/018。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:140、SatelliteMILS:20。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 10. Actuators｜直接トルクと磁気トルクを合成

直接駆動経路ではNonlinear Second-Order Actuatorを各軸に使用。角変位・角速度制限をトルク・トルク変化率の応答モデルとして利用する。磁気トルクは別経路でm_actual×Bとして計算し、直接トルクに加算して6DOFへ入力する。6DOFはAerospace BlocksetのSpacecraft Dynamics、初期cfg.r0/v0/q0/omega0、質量cfg.mass、慣性cfg.inertia。真値state13=[r_I(3);v_I(3);q_BI(4);omega_B(3)]。J2条件では二体エネルギー保存を合否基準にしない。ホイール角運動量蓄積・アンローディングは未実装。
出典：docs/design.md、REQ_SAT_001/007/010/017/018。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:30、SatelliteMILS:204。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 11. Sensors｜真値を測定状態と更新フラグへ変換

GNSS前段はICRFToGPSCoordinates、後段はGPSToICRFCoordinates。Central Body Coordinate Transformを用いて位置・速度のICRF/ECEF変換を行い、LLA/NEDへ変換する。速度には地球自転項を含み、真の局所NED基底を使う。GPS水平3m・垂直3mは精度パラメーターであり、単純に各軸標準偏差3mと扱わない。現設定のEKF位置測定共分散は18m²。GyroscopeはThree-axis Gyroscope、cfg.gyroNoisePower=[1e-10 1e-10 1e-10]。自由落下・重心配置を仮定しg感度入力はゼロ。センサー値はMeasurement[13]へ結合し、真値からGNCへのバイパスを避ける。
出典：docs/design.md、REQ_SAT_003/013/014。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:25。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 12. GNSS・Gyroscope｜誤差モデルのブロック構成

GNSS前段はICRFToGPSCoordinates、後段はGPSToICRFCoordinates。Central Body Coordinate Transformを用いて位置・速度のICRF/ECEF変換を行い、LLA/NEDへ変換する。速度には地球自転項を含み、真の局所NED基底を使う。GPS水平3m・垂直3mは精度パラメーターであり、単純に各軸標準偏差3mと扱わない。現設定のEKF位置測定共分散は18m²。GyroscopeはThree-axis Gyroscope、cfg.gyroNoisePower=[1e-10 1e-10 1e-10]。自由落下・重心配置を仮定しg感度入力はゼロ。センサー値はMeasurement[13]へ結合し、真値からGNCへのバイパスを避ける。
出典：docs/design.md、REQ_SAT_003/013/014。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:50、SatelliteMILS:60。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 13. StarTracker｜測定生成と配送タイミングの内部

QuaternionMeasurementは3軸角度雑音cfg.trackerSigmaRadと取付バイアスcfg.trackerBiasRadを回転ベクトル→Quaternionとして真値へ乗算する。雑音20/20/100 arcsec、バイアス5/-3/2 arcsec。AvailabilityAndTimingはtrackerEnabled、角速度ノルム3deg/s以下、指定欠測区間外の条件を評価する。取得周期0.2秒、配送遅延0.1秒。例：t=0取得→0.1秒配送、0.2取得→0.3秒配送。starTrackerUpdateは新規有効測定の配送パルス、validは有効性、ageは最後の取得からの時間で受信前は-1。GNCは新規測定でのみ補正する。星画像・視野・迷光はこの工学的誤差モデルには含まない。
出典：scripts/SpacecraftAlgorithms.m、docs/magnetic-and-star-tracker.md、REQ_SAT_012/015。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:198、SatelliteMILS:201。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 14. MagneticEnvironment｜座標変換と地磁場計算

MagneticEnvironmentはWorld Magnetic Model 2020に測地位置とdecimal yearを入力し、NED→ECEF→ICRF→Bodyへ変換、nTをTへ変換する。MagnetorquerControlは独立したCコード生成用参照モデル。mode0はdirectTorque=torque、m=0。mode1はm=cross(B,torque)/dot(B,B)。mode2は差分dB/dtを時定数0.5秒でフィルタし、K=2e6 A m² s/TでB-dot制御。各軸±2A m²へ制限し、|B|<5e-6 Tではmode1/2のm指令をゼロにする。コイル時定数0.1秒、tau=m_actual×B。GNCとともにSIL対象なのは磁気制御ソフトウェアで、WMM・コイル・cross-productはホストプラントで計算する。磁力計誤差・機体残留磁場・機上測定との時分割は未実装。WMM係数は対象年を確認する。
出典：scripts/SpacecraftAlgorithms.m、docs/magnetic-and-star-tracker.md、REQ_SAT_011/016/017。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:146（下段は同じ撮影画像の局所拡大）。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 15. 磁気トルカ｜制御ソフトウェアとコイル応答

MagneticEnvironmentはWorld Magnetic Model 2020に測地位置とdecimal yearを入力し、NED→ECEF→ICRF→Bodyへ変換、nTをTへ変換する。MagnetorquerControlは独立したCコード生成用参照モデル。mode0はdirectTorque=torque、m=0。mode1はm=cross(B,torque)/dot(B,B)。mode2は差分dB/dtを時定数0.5秒でフィルタし、K=2e6 A m² s/TでB-dot制御。各軸±2A m²へ制限し、|B|<5e-6 Tではmode1/2のm指令をゼロにする。コイル時定数0.1秒、tau=m_actual×B。GNCとともにSIL対象なのは磁気制御ソフトウェアで、WMM・コイル・cross-productはホストプラントで計算する。磁力計誤差・機体残留磁場・機上測定との時分割は未実装。WMM係数は対象年を確認する。
出典：scripts/SpacecraftAlgorithms.m、docs/magnetic-and-star-tracker.md、REQ_SAT_011/016/017。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：MagnetorquerControl、SatelliteMILS:207。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 16. Visualization｜信号ログとシナリオ再生の実装

VisualizationのLevel-2 MATLAB S-Function satelliteScenarioSink.mはtruthとreferenceOrbitを0.5秒ごとに収集し、終了後にcreateMILSScenario.mでエフェメリス衛星として再生する。pointAtへq_BIを渡して機体の姿勢も一致させる。ライブ描画ではない。B2B比較は可視化の間引きサンプルではなくlogsout全信号を使用し、各信号の元の時刻で比較する。ログ名はtruth,referenceOrbit,measurement,navigation,torque,appliedTorque,pointingError,magneticField,magneticMoment,magneticTorque,starTrackerUpdate,starTrackerValid,starTrackerAge。B2BRunnerは同じSatelliteMILSをNormal/SILの順に実行、名前・型・次元・時刻を検査、差分を集計しSDI compareRunsでも評価する。許容値max(AbsTol,RelTol*abs(MILS))、時間許容0、整数/logical完全一致。MATとCSVを実行別に保存する。
出典：scripts/satelliteScenarioSink.m、scripts/createMILSScenario.m、apps/B2BRunner.m、REQ_SAT_009/019/020/021。

今回のスライドは現行Simulinkモデルから2026-11-19にprint -dpng -r200で撮影した画像。撮影対象：SatelliteMILS:39。モデルのブロック・配線は変更せず、画像の余白・下部の説明注釈をトリミング。掲載画像はPowerPoint内に埋め込み済み。共有フォルダでは重複する撮影用画像を省略。

## 17. 同じ基盤で、授業課題と研究テーマを展開

研究の入口として、既存実装のパラメーター変更で試せる4テーマを紹介。全テーマの性能を一括保証するのではなく、実験仮説と評価指標を学生に設定させる。トラッカ欠測中はジャイロで姿勢伝播、磁気単独では磁場平行方向にトルクを出せない制約がある。比較研究ではbaselineと変更ケースの設定・ログを保存する。
出典：SatelliteMILSWorkbench.m、scripts/SpacecraftAlgorithms.m、docs/magnetic-and-star-tracker.md。

## 18. Runひとつで、MILS → SILS → 全ログ比較

操作はモデル指定とRunを中心に説明する。1回目はNormal、2回目はSoftware-in-the-loop (SIL)。初期条件・cfg・乱数開始状態を合わせ、GNCとMagnetorquerControlの両方を切り替える。13種類のログを全成分・全サンプルで評価。テーブルの行を選ぶと重ね合わせ波形と差分を表示、Open SDI comparisonでSimulation Data Inspectorへ移れる。初回はCコードのビルドが必要であり、300秒はシミュレーション時間、実時間の所要時間ではない。
出典：apps/B2BRunner.m、apps/ModelB2BApp.m、docs/b2b-gui.md。

## 19. 基準ケースで、モデルと生成コードの一致を確認

検証日2026-11-19、MATLAB R2026b。AbsTol=1e-9、RelTol=1e-8、TimeTol=0、許容値max(AbsTol,RelTol*abs(MILS))。全64成分の許容内サンプル率は100%、SDIもWithinTolerance=64。全成分最大絶対差は6.9805e-15（各信号の単位）。位置RMSは初期30秒を除き同じ測定時刻で比較。J2条件では二体エネルギーとKepler基準との差を合否判定に使わない。研究条件の変更や実機環境での性能保証ではない。
出典：docs/validation.md、docs/b2b-closed-loop-results.csv、work/b2b/20261119_122817_101/。

## 20. 「なぜこのモデルか」を要求と結び付けて説明

要求を完成版として配布するのではなく、既存の21件を研究課題に合わせて批判的に見直す演習にも活用できる。GNC・プラント・センサーそれぞれについて、入力、出力、周期、単位、数値条件、検証方法を説明する。既存IDと実装・System Composerへのリンクを保持している。学生のレビューや修士研究の設計根拠を議論する場面に向く。
出典：requirements/requirement-details.json、docs/requirements-definition.md、scripts/updateModelDocumentation.m。

## 21. 4つの演習から、卒業研究・共同研究へ広げる

4回の授業を確約する提案ではなく、学習ステップの例。学部では基準モデルの理解とパラメーター比較、大学院では推定・制御手法や検証方法の拡張に比重を置く。MATLAB/Simulink、制御・推定、座標変換の基礎知識に応じて課題範囲を調整する。評価は正しい値だけでなく再現可能な設定、根拠のある指標、考察も含める。
根拠：本PJの既存機能を用いた活用案。実施済み講義や導入実績の主張ではない。

## 22. まずは研究・授業のテーマを1つ、持ち寄りませんか

ここで本編を締める。対象となる研究テーマ・授業科目、学生人数・前提知識、使えるMATLAB製品とCコンパイラー、既存モデルやデータの有無を聞く。次回は成功条件を1つ定義し、基準実行と1条件変更の比較を行うスコープを合意する。費用・期間・サポート範囲は未確定であり、本資料で約束しない。

## 23. 補足｜現在の実装と、研究として拡張できる領域

支援可能性の議論に使う補足。右側の要素は現状未実装または未検証の拡張領域であり、今すぐ利用できる機能として提示しない。機体モデルの精度は基準パラメーターに依存し、実機特性の同定は別途必要。並進軌道を変更する推進制御は本テンプレートの対象外。
出典：README.md、docs/design.md、docs/customization.md。

## 24. 補足｜導入環境とデモの始め方

製品の詳細：MATLAB、Simulink、Aerospace Blockset、Aerospace Toolbox、Control System Toolbox。GPSブロックはNavigation ToolboxまたはSensor Fusion and Tracking Toolbox。構成モデルはSystem Composer、要求管理はRequirements Toolbox。ERT Cコード生成にはSimulink CoderとEmbedded Coder、および対応Cコンパイラー。確認済みコンパイラーはMicrosoft Visual C++ 2026。通常の実行にAIツールやMATLAB Agentic Toolkitは不要。利用者のライセンスを確認してPoCの範囲を決める。
実行例：ModelB2BApp('SatelliteMILS')
参照：docs/b2b-gui.md、docs/requirements-definition.md、docs/validation.md。
