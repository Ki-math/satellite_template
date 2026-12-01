# 衛星MILSモデル解説書
## 実装機能・アルゴリズム・数式

版: 2026-12-01。対象: SatelliteMILS、SatelliteGNC、MagnetorquerControl、およびSpacecraft dynamics内のSimscape電源系。現在の実装を説明する資料であり、実機の機能要件を定める文書ではない。

## 1. このモデルで計算できること

地球低軌道の小型衛星について、軌道・剛体姿勢、センサ測定、位置速度推定、姿勢伝播、地心指向制御、ホイール蓄積と磁気アンローディング、発電・電池・配電負荷・温度を閉ループで計算する。基準軌道と実軌道を分離し、測定と推定値を経由した姿勢制御の応答を比較できる。

制御対象は姿勢。推進による軌道変更、機構の展開運動、星画像処理、通信波形、搭載計算機の再起動・指令認証は実装していない。推進・展開・観測は電気負荷の作動区間として扱う。

![MILS全体の実装構成](mils-model.png)

図1: センサが真値から測定を生成し、GNCが推定・誘導・制御を行う。Spacecraft dynamicsが実駆動と電源制約を運動へ反映する。

## 2. ファイルと機能の対応

| ファイル/場所 | 実装内容 |
|---|---|
| models/SatelliteMILS.slx | 閉ループのトップ。基準軌道、センサ、GNC参照、機体・電源、再生 |
| models/SatelliteGNC.slx | Navigation、Guidance、AttitudeControl |
| models/MagnetorquerControl.slx | 磁気配分、B-dot、磁気アンローディングとホイール協調 |
| Spacecraft dynamics/PowerSystem | 照度・負荷要求・配電監督・Simscape回路・計測集約・集中熱 |
| data/SatelliteData.sldd | 機体・軌道・制御・センサ・電源の設定 |
| architecture/SatelliteInterfaces.sldd | 共有型、次元、単位の契約 |
| resources/model-algorithms | 13個のMATLAB Functionに埋め込んだコードの編集用コピー |
| scripts/orbitStateTransition.m | 標準EKFに供給する二体RK4状態遷移 |
| scripts/orbitMeasurement.m | EKFの位置速度観測。現在は恒等写像 |
| SatelliteMILSWorkbench.m | 設定、実行、指標、グラフ、再生、SIL比較の入口 |
| scripts/MILSWorkflow.m | 設定反映・評価・検査・再生・比較の共通処理 |

MATLAB Functionには外部アルゴリズムを呼ぶラッパーを置かず、計算式・分岐・persistent状態を直接実装する。標準EKFのコールバックと、設定値を組み立てる関数は別ファイルを使用する。

## 3. 座標系・状態・符号

Iは地球中心のICRF方向慣性系、Bは機体系、Eは地球固定ECEF、Nは局所NED。位置m、速度m/s、角速度rad/s、トルクN m、磁場T、磁気モーメントA m²を基本単位とする。

状態は13要素で、真値、測定、航法推定に同じ並びを使用する。

$$
\mathbf x=[\mathbf r_I^{T},\mathbf v_I^{T},q_0,q_1,q_2,q_3,\boldsymbol\omega_B^{T}]^{T}
$$

四元数はスカラー先頭。C_BIは慣性系ベクトルを機体系へ変換する。qと−qは同じ姿勢を表す。

$$
\mathbf s_B=C_{BI}\mathbf s_I,\qquad q=[w,x,y,z]^{T}
$$

$$
C_{BI}=\begin{bmatrix}
w^2+x^2-y^2-z^2&2(xy+wz)&2(xz-wy)\\
2(xy-wz)&w^2-x^2+y^2-z^2&2(yz+wx)\\
2(xz+wy)&2(yz-wx)&w^2-x^2-y^2+z^2
\end{bmatrix}
$$

角速度は機体系成分。電池電流/電力はバスへの放電が正、バス容量の電流/電力は容量への充電が正。モータ反作用トルクは機体へ加える向きを正とするため、ロータ角運動量は逆向きに変化する。

## 4. 周期と実行の順序

| 処理 | 既定周期/設定 |
|---|---|
| 軌道・姿勢のグローバル積分 | 固定RK4、0.02 s |
| Simscape電気回路 | ローカルBackward Euler、0.02 s |
| GNC・センサ配送・配電監督 | 0.1 s |
| 星姿勢取得 | 0.2 s |
| 星姿勢配送遅延 | 0.1 s |
| 再生用の真値採取 | 0.5 s |

各時刻の真値からセンサ測定と照度を作る。GNCは測定を処理してトルク指令を返す。電源系は前周期の実現駆動と回路計測から負荷要求・配電・駆動比を決める。駆動系はこの制限を受け、実トルクを運動へ入力する。

persistent状態は姿勢推定、B-dot磁場履歴、星姿勢取得時刻、アンローディングのラッチ。ホイールh、電源mode/計測、ヒータ、集中温度は外側の遅延で保持する。電池電荷とバス容量はSimscape内の状態である。

## 5. 軌道と剛体運動

### 5.1 並進運動

rとvを慣性系で積分する。以下は現在使用する重力の説明式。

$$
\dot{\mathbf r}=\mathbf v,\qquad
\dot{\mathbf v}=-\frac{\mu}{r^3}\mathbf r+\mathbf a_{J2}
$$

地球の極軸をzとした標準J2項は次式。実計算はAerospace BlocksetのSpacecraft Dynamicsブロックが行う。

$$
\mathbf a_{J2}=\frac{3J_2\mu R_E^2}{2r^5}
\begin{bmatrix}
x(5z^2/r^2-1)\\
y(5z^2/r^2-1)\\
z(5z^2/r^2-3)
\end{bmatrix}
$$

既定はOblate ellipsoid (J2)。空力・高次重力・第三天体などをこの説明式へ含めない。Kepler基準との差はJ2効果を含み、二体エネルギーの変化をそのまま積分誤差と判定しない。

### 5.2 姿勢運動

主慣性Jに対して、機体の回転は実作用トルクとジャイロ項で決まる。

$$
J\dot{\boldsymbol\omega}_B=\boldsymbol\tau_{\rm body}
-\boldsymbol\omega_B\times(J\boldsymbol\omega_B)
$$

機体系への回転行列の運動学は次式。姿勢四元数の伝播と正規化はSpacecraft Dynamicsが扱う。

$$
\dot C_{BI}=-[\boldsymbol\omega_B]_{\times}C_{BI}
$$

mode 3のホイール蓄積による結合は別に実トルクへ加えるので、Jは機体側の設定、hは保持ロータ角運動量として区別する。

### 5.3 基準軌道

ReferenceOrbitは独立したKepler伝播。初期状態を基に基準位置・速度を生成し、Guidanceへ入力する。真値をそのまま制御目標に置換しない。

円軌道の基準関係は次式。

$$
v_c=\sqrt{\frac{\mu}{R_E+H}},\qquad
T=2\pi\sqrt{\frac{(R_E+H)^3}{\mu}}
$$

高度500 kmでは周期は約95分。100 sは1周の約1.8%なので、拡大図では短い曲線がほぼ直線に見える。

![地球・軌道と制御結果](mils-earth-overview.png)

図2: 地球との距離、高度500 kmの隙間、開始/終了を表示。灰色の1周形状は初期状態から得た参考形状で、追加の計算済み区間ではない。

## 6. GNSS・ジャイロ・スタートラッカ

### 6.1 GNSSの座標変換

GPSブロックへ測地緯度・経度・高度とNED速度を入力する。ICRFからECEFへの回転に地球自転項を含める。

$$
\mathbf r_E=C_{EI}\mathbf r_I,\qquad
\mathbf v_E=C_{EI}\mathbf v_I-\boldsymbol\Omega_E\times\mathbf r_E
$$

$$
\mathbf v_N=C_{NE}\mathbf v_E,\qquad
\mathbf v_I=C_{IE}(\mathbf v_E+\boldsymbol\Omega_E\times\mathbf r_E)
$$

ECEFとLLAの変換は標準ブロックを使用する。局所NED基底は取得位置から作り、速度成分の回転を保持する。位置の平行移動とベクトル成分の回転を混同しない。

既定精度パラメーターは水平3 m、垂直3 m、速度0.03 m/s、DecayFactor=0。これらはGPSブロックの設定値であり、出力誤差の各成分標準偏差と同一ではない。現在の位置観測共分散は18 m²、速度は0.0027 (m/s)²を用いる。

### 6.2 ジャイロ

Three-axis Gyroscopeで機体角速度へ帯域と雑音を適用する。帯域10 rad/s、雑音パワー各軸1e-10、固定乱数seed。重心の自由落下条件としてg感度入力は0である。IMUの加速度積分やジャイロバイアス推定は行わない。

### 6.3 星姿勢の誤差生成

角度誤差は回転ベクトルδθとして作り、単位四元数へ変換する。

$$
\theta=\|\delta\boldsymbol\theta\|,\qquad
q_{\delta}=\begin{bmatrix}
\cos(\theta/2)\\
\frac{\sin(\theta/2)}{\theta}\delta\boldsymbol\theta
\end{bmatrix}
$$

thetaが1e-12未満のときは[1;δθ/2]を正規化し、0割りを避ける。雑音と取付け誤差を姿勢へ乗算する。既定標準偏差は[20,20,100] arcsec、取付けバイアスは[5,−3,2] arcsec。

取得可能性はenabled、角速度ノルムが3 deg/s以下、指定欠測区間外のAND。欠測区間は開始を含み終了を含まない。星画像・視野・迷光の画像処理はない。

### 6.4 配送と鮮度

tickで取得周期と遅延を処理する。

$$
n={\rm round}(t/T_s),\quad
N={\rm round}(T_{\rm tracker}/T_s),\quad
L={\rm round}(T_{\rm latency}/T_s)
$$

validは取得可否が成立しnがL以上、freshはさらにmod(n−L,N)=0のとき成立する。fresh時に取得時刻t−latencyを保存し、age=t−最終取得時刻を出す。受信前はage=−1。validとfreshは同じ意味ではない。

## 7. 航法推定

### 7.1 位置速度EKF

状態は位置速度6要素。測定関数は恒等写像である。

$$
\mathbf x_o=\begin{bmatrix}\mathbf r\\\mathbf v\end{bmatrix},\qquad
\mathbf z=\mathbf x_o+\mathbf n,\qquad H=I_6
$$

状態予測は二体問題RK4。f(x)=[v;−μr/r³]、h=T_sとして次を計算する。

$$
k_1=f(x),\quad k_2=f(x+hk_1/2),\quad
k_3=f(x+hk_2/2),\quad k_4=f(x+hk_3)
$$

$$
x^-_{k+1}=x_k+\frac{h}{6}(k_1+2k_2+2k_3+k_4)
$$

プラントはJ2、フィルタ予測は二体なので両者にモデル差がある。標準Extended Kalman Filterが状態遷移の線形化と共分散更新を行う。離散状態遷移のヤコビアンをFとすると、基本式は以下で説明できる。

$$
P^-=FP^+F^{T}+Q,\qquad
K=P^-H^{T}(HP^-H^{T}+R)^{-1}
$$

$$
x^+=x^-+K(z-Hx^-),\qquad P^+=(I-KH)P^-
$$

最後の共分散式はEKFの説明式で、ライブラリ内部の数値安定化実装を独自に置換していない。Qはdiag(1e-6×6)、Rは前述の測定値、初期Pはdiag([100,100,100,1,1,1])。

### 7.2 姿勢伝播

姿勢は6状態EKFとは別の補正/伝播。共分散を持つMEKFではない。新規星姿勢があれば配送遅延分の回転を補償し、なければ保持姿勢をジャイロで1周期進める。

$$
q_{k+1}={\rm normalize}(q_{\rm base}\otimes\delta q(\boldsymbol\omega_B\Delta t))
$$

fresh時はq_base=星姿勢、Δt=latency。それ以外はq_base=保持姿勢、Δt=T_s。初回fresh=falseでは初期姿勢をそのまま使い、二重に1周期進めない。

四元数積の実装は次式。

$$
a\otimes b=
\begin{bmatrix}
a_0b_0-\mathbf a_v\cdot\mathbf b_v\\
a_0\mathbf b_v+b_0\mathbf a_v+\mathbf a_v\times\mathbf b_v
\end{bmatrix}
$$

NavigationEstimateの角速度は測定ジャイロ値を結合する。推定バイアス・姿勢品質・誤差共分散は13要素出力に含めない。

## 8. 誘導と姿勢制御

![GNCの処理構成](gnc-model.png)

図3: Navigationの推定をAttitudeControlへ供給し、Guidanceは独立した基準軌道から目標を作る。

### 8.1 LVLH目標

rとvから比角運動量h_oを求める。h_oとホイールhは別の量。

$$
\mathbf h_o=\mathbf r\times\mathbf v,\quad
\hat{\mathbf z}=-\frac{\mathbf r}{\|\mathbf r\|},\quad
\hat{\mathbf y}=-\frac{\mathbf h_o}{\|\mathbf h_o\|},\quad
\hat{\mathbf x}=\hat{\mathbf y}\times\hat{\mathbf z}
$$

$$
C_{\rm LVLH,I}=
\begin{bmatrix}\hat{\mathbf x}^{T}\\\hat{\mathbf y}^{T}\\\hat{\mathbf z}^{T}\end{bmatrix},
\qquad
\boldsymbol\omega_{\rm ref,I}=\frac{\mathbf h_o}{\mathbf r\cdot\mathbf r}
$$

標準DCMToQuaternionで目標qを生成する。rとh_oが非ゼロを前提とし、退化した軌道状態のフォールバックはない。

### 8.2 最短姿勢誤差

q_dを目標、q_hatを推定姿勢とする。実装で使用する積順は次である。

$$
q_e=q_d^{-1}\otimes\hat q,\qquad
\mathbf e_q=-2\mathbf q_{e,v}
$$

q_e0が負なら全成分を反転する。指向誤差角は次式で出力する。

$$
\theta_e=2\,{\rm atan2}(\|\mathbf q_{e,v}\|,|q_{e,0}|)\,\frac{180}{\pi}
$$

e_qは小角で回転誤差に対応する制御表現。90度の差では角度は90 degだが、e_qノルムは約1.414で、厳密回転ベクトル角1.571 radとは異なる。

### 8.3 目標レートとPI

推定姿勢で慣性系基準角速度を機体系へ変換する。

$$
\mathbf e_{\omega}=K_{\rm att}\mathbf e_q+
C_{BI}(\hat q)\boldsymbol\omega_{\rm ref,I}-\hat{\boldsymbol\omega}_B
$$

各軸のレートPI、Forward Euler積分、出力制限は以下の関係で説明する。

$$
u_k^*=K_Pe_{\omega,k}+I_k,\qquad
u_k={\rm sat}(u_k^*,-\tau_{\max},\tau_{\max})
$$

$$
I_{k+1}=I_k+K_IT_se_{\omega,k}
$$

clampingは、出力が飽和し積分がさらに同方向へ押すとき積分増加を止める。解除へ戻す方向の積分は許可する。実行は標準Discrete PID ControllerのPI設定。

既定K_att=0.06、K_P=0.06、K_I=0.001、τ_max=0.01 N m。後段で生じる電源駆動制限はPI自身へ直接フィードバックしない。電源制限に対応する追加アンチワインドアップや運用状態に応じた制御器再初期化は未実装。

## 9. アクチュエータ・ホイール・磁気駆動

### 9.1 二次駆動応答

各軸の直接トルク応答を次の二次系で近似し、振幅/変化率制限を加える。

$$
\ddot\tau+2\zeta\omega_n\dot\tau+\omega_n^2\tau=\omega_n^2\tau_{\rm cmd}
$$

既定ω_n=10 rad/s、ζ=0.8、振幅0.01 N m、変化率0.02 N m/s。mode 3の機体合成トルクは磁気とジャイロ結合も含むため、この直接駆動の変化率上限と合成トルクの差分指標は同一ではない。

### 9.2 ホイール角運動量と容量

機体へのモータ反作用τ_rwが正ならロータhは減る。

$$
\mathbf h_{k+1}=\mathbf h_k-\Delta t\,\boldsymbol\tau_{\rm rw}
$$

各軸の容量を守る実現トルク範囲は次式。

$$
\frac{h-h_{\max}}{\Delta t}\leq\tau_{\rm rw}\leq
\frac{h+h_{\max}}{\Delta t}
$$

先にトルクを制限し、hを後から切り捨てない。既定h_max=0.05 N m s、ロータJ_w=1e-4 kg m²。回転速度は現在hから求める。

$$
\omega_w=h/J_w,\qquad {\rm rpm}=\omega_w\,60/(2\pi)
$$

例: h=0.0499、Δt=0.02、指令−0.01 N mでは実トルク−0.005へ制限され、次h=0.05となる。mode 3以外は直接駆動近似へ戻し、h/rpm/飽和出力を0にする。

### 9.3 地磁場と磁気トルク

World Magnetic Modelを軌道位置・decimal yearで評価する。NED出力nTを1e-9倍してTへ変換し、ECEF、ICRF、機体系へ回す。

$$
\mathbf B_B=C_{BI}C_{IE}C_{EN}(10^{-9}\mathbf B_{\rm NED,nT})
$$

磁気モーメントのコイル応答と実トルクは次式。

$$
\dot{\mathbf m}=(\mathbf m_{\rm cmd}-\mathbf m)/T_{\rm coil},
\qquad
\boldsymbol\tau_m=\mathbf m\times\mathbf B_B
$$

既定T_coil=0.1 s、各軸m上限2 A m²。磁場に平行なトルクは作れない。

### 9.4 磁気配分とB-dot

| mtqMode | 実装動作 |
|---|---|
| 0 | 直接3軸トルク近似、磁気モーメント0 |
| 1 | 指令の磁場直交成分を磁気配分 |
| 2 | 平滑化した機体系磁場微分によるB-dot |
| 3 | ホイール姿勢制御＋磁気アンローディング |

磁気配分式と実現成分は次である。

$$
\mathbf m=\frac{\mathbf B\times\boldsymbol\tau_d}{\mathbf B\cdot\mathbf B},
\qquad
\mathbf m\times\mathbf B=
\boldsymbol\tau_d-\frac{\mathbf B(\mathbf B\cdot\boldsymbol\tau_d)}{\mathbf B\cdot\mathbf B}
$$

B-dotは前回磁場との差分と指数平滑を使用する。

$$
\alpha=\exp(-T_s/\max(T_f,T_s)),\quad
\mathbf D_k=\alpha\mathbf D_{k-1}+(1-\alpha)(\mathbf B_k-\mathbf B_{k-1})/T_s
$$

$$
\mathbf m_{\rm cmd}=-K_{\rm Bdot}\mathbf D_k
$$

既定K_Bdot=2e6、T_f=0.5 s。初回微分0。磁場ノルムが5e-6 T未満では配分を抑制する。機体系磁場の軌道変化と機体回転を分離しない。

### 9.5 磁気アンローディング

h_targetを基準に誤差h_eを求め、ノルム0.01以上で開始、0.003以下で停止、その間はラッチを保持する。

$$
\mathbf h_e=\mathbf h-\mathbf h_{\rm target},\qquad
\boldsymbol\tau_{u}=-K_u\mathbf h_e
$$

既定K_u=0.005 1/s。磁気配分後のモーメントを一様縮小し、方向を保つ。

$$
s=\max(1,\|\mathbf m\|_{\infty}/m_{\max}),\qquad
\mathbf m_{\rm cmd}=\mathbf m/s
$$

実コイルトルクをホイールで補償し、機体へのジャイロ結合を相殺する。

$$
\boldsymbol\tau_{\rm rw,cmd}
=\boldsymbol\tau_{\rm GNC}-\boldsymbol\tau_{m,\rm actual}
+\boldsymbol\omega_B\times\mathbf h
$$

$$
\boldsymbol\tau_{\rm body}
=\boldsymbol\tau_{\rm rw,actual}-\boldsymbol\omega_B\times\mathbf h+\boldsymbol\tau_m
$$

駆動応答・容量・電源制限がなければ、合成機体トルクはGNC指令へ近づく。磁場方向・駆動限界により放出は常に任意方向へ実現できるわけではない。

## 10. 電源・負荷・温度の連成

![電源機能の処理](power-system-model.png)

図4: 照度、実現駆動、回路状態から負荷要求と駆動制限を計算する。

![電気回路の3つのまとまり](simscape-electrical-network.png)

図5: SolarPower、EnergyStorage、BranchLoadsに整理。電気保存ポートの配線を保持し、計測後の数値信号を名前付きで集約する。

### 10.1 照度と食

共通Julian epochと経過秒からJ2000以降の日数を求める。実装は低精度の太陽方向近似である。

$$
d=JD+t/86400-2451545,\qquad g=(357.529+0.98560028d)\pi/180
$$

$$
\lambda=(280.459+0.98564736d+1.915\sin g+0.020\sin2g)\pi/180
$$

$$
\epsilon=(23.439-0.00000036d)\pi/180,\quad
\hat{\mathbf s}_I=[\cos\lambda,\cos\epsilon\sin\lambda,\sin\epsilon\sin\lambda]^T
$$

地球後方かつ円筒影半径内なら食。

$$
\ell=\mathbf r\cdot\hat{\mathbf s}_I,\quad
\mathbf r_{\perp}=\mathbf r-\ell\hat{\mathbf s}_I,\quad
{\rm eclipse}=(\ell<0)\land(\|\mathbf r_{\perp}\|<R_E)
$$

パネル法線n_Bと太陽方向の正の内積を照度へ反映する。

$$
G=G_0\,k_{\rm array}\,\max(0,\mathbf n_B\cdot C_{BI}\hat{\mathbf s}_I)\,(1-{\rm eclipse})
$$

既定G0=1361 W/m²、法線[0,−1,0]、array scale=1。食ではPV側動作電圧も0 Vとし、逆流を避ける。精密太陽暦・半影・反射光はない。

### 10.2 ネイティブ太陽電池

Solar Cellブロックを使用。60直列、1並列、セル開放電圧0.6 V、品質係数1.5、Rs=0、Rp=∞、固定25℃。datasheet設定の一ダイオード相当の説明式は以下。

$$
I_{\rm cell}=I_{\rm ph}(G)-I_s\{\exp(V_{\rm cell}/(nV_T))-1\},\qquad
V_T=k_BT/q_e
$$

基準1000 W/m²、PV動作電圧28 Vで面積0.24 m²・効率0.28に対応する短絡電流を較正する。

$$
\beta=\frac{\exp(V_{\rm op}/(N_snV_T))-1}{\exp(V_{\rm oc,cell}/(nV_T))-1},
\qquad
I_{\rm sc}=\frac{G_{\rm ref}A\eta_{\rm ref}}{V_{\rm op}(1-\beta)}
$$

電力は回路の実V×実Iで計測する。照度×面積×効率を直接バスへ注入する電力モデルではない。

### 10.3 電池とバス容量

有限電荷Batteryブロックの状態q_Ahを使用し、別のSOC積分器を設けない。

$$
\dot q_{\rm Ah}=-I_{\rm bat}/3600,\qquad SOC=q_{\rm Ah}/Q_{\rm rated}
$$

定格Q=80 Wh/28 V=2.857142857 Ah。初期SOC0.8はネイティブchargeのHighターゲット。電池OCVはネイティブの有限電荷モデルにより、満充電28 V・半容量26 Vで設定する。固定内部抵抗0.08 Ωの場合の端子関係は次で説明する。

$$
V_{\rm bus}=V_{\rm oc}(q)-R_{\rm bat}I_{\rm bat},\qquad
P_{\rm bat,loss}=R_{\rm bat}I_{\rm bat}^{2}
$$

バス容量0.005 F、初期電圧28 Vの蓄積を保持する。

$$
I_C=C\dot V,\qquad E_C=\tfrac12CV^2,\qquad P_C=VI_C
$$

初期容量電圧とOCVとの差は電流過渡を発生させる。40 W監督目標をすべての瞬時電流に対する理想上限と扱わない。

### 10.4 平均変換器と7負荷

PV側Controlled Voltage Sourceで固定動作点28 Vを保持し、実PV電力と係数からバス側Controlled Current Sourceを駆動する。

$$
I_{\rm conv}=\frac{\eta_c f_c P_{\rm PV}}{\max(V_{\rm bus},V_{\min})},
\qquad
I_{{\rm load},i}=\frac{P_{{\rm cmd},i}}{\max(V_{\rm bus},V_{\min})}
$$

既定ηc=0.95、Vmin=20 V。20 V以上で負荷は定電力、下回ると定電流となり、実給電は指令より低下する。PWM・MPPT探索・実スイッチ損失の回路はない。

### 10.5 要求負荷の計算

枝順はCDH、ADCS、TTC、Thermal、Structure、Propulsion、Payload。駆動電力は前周期の実現トルク・磁気モーメント・hを使う。

$$
P_{\rm wheel}=\sum_j|\tau_{{\rm rw},j}h_j/J_w|/\eta_w+
P_{\rm drive,max}\sum_j(\tau_{{\rm rw},j}/\tau_{\max})^2
$$

$$
P_{\rm coil}=P_{\rm coil,max}\sum_j(m_j/m_{\max})^2
$$

定常CDH6 W、ADCSセンサ3 W＋ホイール待機1.5 W、TTC待受け2 W、観測12 W。送信は120 s開始、600 s周期で60 sの区間に8 Wを加算する。展開5 Wと推進25 Wは既定で無効。機械電力の絶対値を使うため回生は計上しない。

### 10.6 配電と電源状態

| mode | 移行条件 | 動作 |
|---|---|---|
| 0 通常 | SOC≤0.25で1、SOC≤0.10で2 | 通常負荷、駆動比1 |
| 1 省電力 | SOC≥0.35で0、SOC≤0.10で2 | 追加送信/展開/推進/観測を停止、駆動比0.35 |
| 2 駆動停止 | SOC≥0.25で1 | 任意負荷停止、駆動比0 |

配電監督は予約SOC0.02と次周期の電荷余裕から放電予算を求める。

$$
P_{\rm dis,allow}=\min(P_{\rm dis,target},
\max(0,SOC-SOC_{\rm reserve})Q_{\rm rated}3600V_{\rm driver}/T_s)
$$

PV変換可能電力とこの予算を、枝の優先順でmin(要求,残量)として配る。充電電流余裕と係数は次式。

$$
I_{\rm ch,allow}=\min(P_{\rm ch,target}/V_{\rm driver},
\max(0,SOC_{\rm ceiling}-SOC)Q_{\rm rated}3600/T_s)
$$

$$
f_c=\min(1,(\sum_iP_{{\rm cmd},i}+I_{\rm ch,allow}V_{\rm driver})/
(\eta_cP_{\rm PV}))
$$

PV=0なら係数0。充電天井0.999。ADCS予算不足または実測電圧20 V未満なら駆動0。enabled=falseは駆動監督だけを無効にする検証用バイパスで、負荷配分と回路を停止しない。

予約SOCは硬い状態下限ではなく、計測/駆動のサンプル遅れと容量過渡を保持する。SOCを事後クリップして収支を合わせない。

### 10.7 実電力と収支

生の電流から電流収支を求める。監督の指令電力と実V×Iを区別する。

$$
r_I=I_{\rm bat}+I_{\rm conv}-\sum_i I_{{\rm load},i}-I_C,\qquad r_P=V_{\rm bus}r_I
$$

$$
P_{\rm unserved}=\max(0,\sum_iP_{{\rm request},i}-\sum_iP_{{\rm actual},i})
$$

$$
P_{\rm curtailed}=\max(0,\eta_cP_{\rm PV}-P_{\rm conv}),\qquad
P_{\rm heat,loss}=\max(0,P_{\rm PV}-P_{\rm conv})+P_{\rm bat,loss}
$$

不足には意図的負荷遮断、発熱損失には抑制余剰の散逸を含む。例: PV50 W、変換47.5 W、負荷24.5 W、容量充電2 Wなら電池は21 Wを充電し、47.5−21−24.5−2=0となる。

### 10.8 集中熱とヒータ

熱状態はSimscape熱回路ではなく、単一温度の陽Euler近似。

$$
T_{k+1}=T_k+\frac{T_s}{C_T}
\{f_{\rm heat}\sum_iP_{{\rm actual},i}+P_{\rm heat,loss}-G_T(T_k-T_{\rm bg})\}
$$

既定C_T=1200 J/K、G_T=1.2 W/K、背景270 K、初期293 K、発熱率0.9。285 K以下で8 WヒータON、290 K以上でOFF、その間は前状態を保持する。発熱率はヒータにも一律適用する。多節点熱・T⁴放射・直接日射吸収はない。

## 11. ログ・指標・図の読み方

34個のログ、99スカラーチャンネルを記録する。取得はout.logsoutのDataset。物理内部状態はout.simlog。To Workspaceブロックで同じ信号を別出力しない。

| 種類 | 主な信号 |
|---|---|
| 状態・測定・推定 | truth、referenceOrbit、measurement、navigation |
| 姿勢・駆動 | pointingError、torque、appliedTorque |
| 星姿勢 | starTrackerUpdate、starTrackerValid、starTrackerAge |
| 磁気・ホイール | magneticField、magneticMoment、magneticTorque、wheelMomentum、wheelReactionTorque、wheelSpeedRPM、wheelSaturated、unloadingActive |
| 電源・温度 | solarPowerW、eclipse、batterySOC、batteryPowerW、busPowerW、branchPowerW、busMode、actuatorPowerScale、unservedPowerW、curtailedPowerW、powerBalanceResidualW、busTemperatureK |
| 回路計測 | busVoltageV、batteryCurrentA、capacitorPowerW、busKCLResidualA |

位置RMSは測定時刻へ真値/推定を合わせ、初期30 sを除く。30 s以下の実行ではこのRMSは定義できない。

$$
{\rm RMS}_{r}=\sqrt{\frac1N\sum_{k=1}^{N}\|\hat{\mathbf r}_k-\mathbf r_k\|^2}
$$

二体比エネルギーは次式。J2動作中は診断値で、保存検査の合否に直結させない。

$$
\varepsilon=\tfrac12\|\mathbf v\|^2-\mu/\|\mathbf r\|
$$

確認済み100 s実行の表示例では、姿勢誤差13.9898→0.0906 deg、位置推定RMS1.4895 m、GNSS測定RMS7.0919 m、基準との差最大58.7504 m。電源の最小電圧27.4001 V、KCL残差最大2.77e-16 A。これらは当該設定・seed・期間の例で、実機精度保証ではない。

## 12. 実行・設定変更・検証

1. SatelliteTemplate.prjを開く。
2. SatelliteMILSWorkbench.mで初期軌道・姿勢・機体・センサ・制御・電源を設定する。
3. applyConfigurationで共有辞書へ反映する。
4. MILSを実行し、指標と地球表示を確認する。
5. 必要なら保存結果を再生し、MILS/SILSを比較する。

再表示はplotMILSOverview(out)、定量評価はMILSWorkflow.assess(out)とPowerBusAlgorithms.assess(out)。モデルコメントは入力・処理・出力を記載し、updateModelDocumentationで更新できる。

検証用のrun_power_bus_regressionは通常100 s、無発電小容量、満充電、通信負荷ステップ、監督バイパスを実行する。SILはGNCと磁気制御の参照モデルだけを切り替え、同じプラント・初期状態・乱数で34ログを比較する。

インライン化前後の0/1/2/3方式でログ完全一致、SIL99/99チャンネル一致を確認済み。詳細コメント追加はコード本体を変更していない。実行モードがアクセラレータだと設定変更で親モデルの再ビルドが必要となり時間がかかる。結果比較のため通常モードを一時指定する場合も、保存設定と比較条件を区別する。

## 13. 主なパラメーター

| パラメーター | 既定値 | 主に影響する機能 |
|---|---|---|
| 質量 / 主慣性 | 12 kg / [0.20,0.25,0.30] kg m² | 姿勢応答 |
| 初期高度 / 傾斜角 | 500 km / 51.6 deg | 基準・実軌道 |
| 姿勢オフセット | yaw/pitch/roll=[10,−5,8] deg | 初期収束 |
| GNC / プラント刻み | 0.1 / 0.02 s | 制御・積分 |
| 姿勢比例 / レートPI | 0.06 / 0.06,0.001 | 誤差収束・制御状態 |
| 二次応答 / トルク | 10 rad/s,0.8 / 0.01 N m | 実現駆動 |
| ホイール容量 / 慣性 | 0.05 N m s / 1e-4 kg m² | 飽和・速度 |
| 磁気モーメント / コイル | 2 A m² / 0.1 s | 磁気駆動 |
| B-dotゲイン / フィルタ | 2e6 / 0.5 s | 回転低減 |
| 放出ゲイン / 開始停止 | 0.005 / 0.01,0.003 N m s | hの放出 |
| 電池 / 内部抵抗 / バス容量 | 28 V,80 Wh相当 / 0.08 Ω / 0.005 F | 電圧・蓄積・過渡 |
| 電力監督周期 / 目標 | 0.1 s / 充放電40 W | 負荷配分 |
| SOC開始/通常復帰/駆動停止/復帰 | 0.25/0.35/0.10/0.25 | 保護ヒステリシス |
| パネル / 変換器 | 0.24 m²,0.28 / 0.95 | PV電力 |
| 熱容量 / 放熱 | 1200 J/K / 1.2 W/K | 温度応答 |
| ヒータ投入 / 停止 | 285/290 K | 熱負荷 |

温度、電圧、駆動能力を変えると他機能へ連成する。単一ゲインだけで性能を判断せず、実現トルク、飽和、h、電力、温度を合わせて確認する。

## 14. 実装上の限界と実機機能の差

| 項目 | 現在の実装 |
|---|---|
| 姿勢推定 | ジャイロ伝播と星姿勢補正。MEKF・姿勢共分散・バイアス推定なし |
| 制御方式 | 地心指向。太陽指向回復・自律運用管理なし |
| GNSS | 標準GPS測定モデル。疑似距離受信処理・受信機故障処理なし |
| 星姿勢 | 角度誤差と可用性/配送。画像・視野・迷光なし |
| アクチュエータ | トルク応答・h容量・m×B。実モータ回路/故障再配分なし |
| 電源 | ネイティブPV・有限電荷電池・バス容量。平均変換器、枝別短絡保護・セル劣化なし |
| 温度 | 集中1状態。多節点/実放射/直接日射なし |
| 推進・展開・観測 | 電気負荷の期間。機構運動・推力・観測データなし |
| 搭載計算機/通信 | 役割を機能構成へ割当。実指令認証・再起動・RF通信なし |

機能要件の正本SatelliteRequirements.slreqxは、必要な実機動作を定義する。Relateリンクは機能割当・分析範囲。未実装要求を、モデルにないから不要として削除しない。モデルの数値/構成検証資料はSatelliteMILSVerification.slreqxへ分けている。

## 15. ブロックを開いて実装を読む

MATLAB Functionはresources/model-algorithms/manifest.jsonのSIDで特定できる。入力・出力、パラメーターの全要素、分岐、persistent状態、例をコード内で説明している。

主な対応はNavigation=SatelliteGNC:10、Guidance=:15、AttitudeControl=:20、磁気配分=MagnetorquerControl:3、機体運動=SatelliteMILS:20、ホイール=:229、電源=:329、回路=:395。

[MATLAB Functionの詳細解説](matlab-function-implementation.md)に13個の関数ごとの説明とパラメーター表を記載。[実装済み機能のカタログ](../resources/implemented-functions.json)には54箇所の入力・処理・出力を記載する。

## 16. 参照と文書の使い分け

- この解説書: モデル全体の実装・数式・連成と使用方法。
- matlab-function-implementation.md: 個別コードのパラメーターと分岐の詳細。
- requirements-definition.md: 実機機能要件。実装方式やログ数を本文へ記載しない。
- functional-acceptance-criteria.md: 機能要件の作動条件・判定基準。
- power-bus-mils.md: 電源回路と既存試験の詳細。

基礎式の参照は、MathWorksのSpacecraft Dynamics、Orbit Propagator、Extended Kalman Filter、GPS、Three-axis Gyroscope、Discrete PID Controller、Solar Cell、Battery、Solver Configuration、satelliteScenarioの公開ドキュメント。実装固有の積順、状態更新、しきい値、信号順は本リポジトリのコードとブロック設定を優先する。
