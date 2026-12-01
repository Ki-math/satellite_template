# Satellite MILS Template

## 学生向けの学習・共有

まず [モデル解説書PDF](docs/SatelliteMILS_ModelGuide_v3.pdf) で機能・座標系・数式を読み、`SatelliteTemplate.prj` を開いて `SatelliteMILSWorkbench.m` をLive Editorで実行してください。最初は `runSILB2B=false` にしてMILSを学び、Cコンパイラーを準備した後にSIL比較を有効にすると段階的に進められます。

共有内容とフォルダの用途は [共有プロジェクトの構成](docs/project-contents.md) にまとめています。実行結果やキャッシュは同梱せず、必要な保存先はプロジェクトを開いたときに自動で作ります。発表資料の画像はPowerPoint内に埋め込まれています。

学生向けスライド：[全体版PDF](docs/SatelliteMILS_ResearchEducation.pdf) / [PowerPoint](docs/SatelliteMILS_ResearchEducation.pptx)、[アンローディング版PDF](docs/SatelliteMILS_ResearchEducation_Unloading.pdf) / [PowerPoint](docs/SatelliteMILS_ResearchEducation_Unloading.pptx)。両版の10～17ページで、現行Simscape回路の全体・太陽電池・蓄電・7負荷・SOC監督制御を説明します。

[モデル解説書](docs/SatelliteMILS_ModelGuide.md)に、実装機能・信号の流れ・アルゴリズム・数式・パラメーター・電源連成をまとめています。[PDF版](docs/SatelliteMILS_ModelGuide_v3.pdf)も利用できます。`publishModelGuide`で再生成できます。

MATLAB Functionブロックは処理をインライン展開し、ブロック内で計算式・分岐・状態保持を読める実装にしています。[コード一覧と反映方法](docs/inline-algorithms.md)。

ワークベンチ第10節では、地球の陸海・軌道の1周参考形状・計算済み区間・開始/終了位置を重ねて表示します。[表示例](docs/mils-earth-overview.png)。

モデル上のコメントは実装済み機能の入力・処理・出力を説明します。`updateModelDocumentation`で更新でき、説明内容は `resources/implemented-functions.json` で管理しています。要求管理の説明はモデルコメントへ混在させません。

実機の機能・制御・期待動作は[要求定義書](docs/requirements-definition.md)と `requirements/SatelliteRequirements.slreqx` に47件のDraftとして定義しています。衛星バスの機能割当は `architecture/SatelliteBusArchitecture.slx`。MILSはこれらの機能を部分的に分析するモデルで、Simscape電源・姿勢制御・センサを含みます。[実装と検証](docs/power-bus-mils.md)を参照。

地球低軌道の小型衛星向け、Simulink / Aerospace BlocksetによるMILSの出発点です。System Composer、要件リンク、MATLAB Project、GNCのCコード生成を含みます。

## 開始方法

1. `SatelliteTemplate.prj` を開く。Projectが必要なパスを設定します。
2. **[SatelliteMILSWorkbench.m](SatelliteMILSWorkbench.m)** をLive Editorで開く。Projectのショートカットにも登録しています。
3. ライブスクリプト内で時刻・周期、機体、軌道、センサー、EKF、制御ゲインを編集する。
4. 上から順にセクションを実行し、モデルへの反映、MILS実行、評価表、グラフ、satelliteScenario再生を確認する。

```matlab
open('SatelliteMILSWorkbench.m')
```

R2026bのテキスト形式ライブスクリプトなので、拡張子は `.m` ですがLive Editorでは説明文・セクション・数式やグラフを扱える形式です。パラメーターと日常の操作はこの1本に集約しています。`runSILB2B=true` を既定にし、MILS結果からモデル参照SILによるB2B検証まで実行します。追加検証、MBSE画面、単独のCコード生成は必要に応じて有効にできます。

日常の入口はライブスクリプト1本です。補助コードは共通処理、モデル用アルゴリズム、汎用GUI、画像再生成、回帰試験の入口に整理しています。GUI部分の2ファイルは別プロジェクトへ持ち出して使用できます。

モデル画面からRunした場合も、`Visualization/SatelliteScenarioPlayback` が0.5秒ごとに真値と基準軌道を収集し、終了後にビューアーを開きます。地球、実際にシミュレートした軌道・姿勢、基準軌道、地上軌跡、機体座標軸を表示します。物理モデルと共通のUTCエポックを使用します。シミュレーション中のライブ表示ではなく、終了後の再生です。

MILSの記録は信号ログ機能に統一しています。To Workspaceブロックは使用しません。結果はSimulink Data Inspectorと、SimulationOutput内の`logsout`（Dataset）から参照できます。

```matlab
out.logsout.getElementNames
truth = out.logsout.get('truth').Values;
plot(truth.Time,truth.Data(:,1:3))
```

基本状態、磁気制御、スタートラッカ、ホイールの既存18ログに、電源・熱・電圧・電流の16ログを加えた34信号を記録します。追加ログの単位と意味は[衛星バスMILS](docs/power-bus-mils.md)を参照してください。以前の結果ファイルは新モデルで再実行して更新してください。

ライブスクリプトの `showScenario=false` で3D表示を省略できます。ライブスクリプトからの実行では結果表示セクションで再生し、モデルのRunボタンからはモデル内の可視化ブロックが再生します。既存結果は `scene=MILSWorkflow.replay(out);` でも再生できます。ライブスクリプトは実行時のcfgをoutのメタデータと結果MATファイルに保存するので、評価・再生が後日の設定変更に影響されません。

## 構成

| ファイル | 内容 |
|---|---|
| `models/SatelliteMILS.slx` | トップ5要素。Spacecraft dynamics内に運動・アクチュエータ・地磁場とSimscape PowerSystemを集約 |
| `models/SatelliteGNC.slx` | Navigation / Guidance / AttitudeControlに分割した0.1 s周期の参照モデル |
| `models/SatelliteGNC_B2B.slx` | 旧入力再生ハーネス（通常B2BはSatelliteMILSを使用） |
| `models/MagnetorquerControl.slx` | 磁気配分・B-dotデタンブリングのコード生成用参照モデル |
| `apps/ModelB2BApp.m` / `apps/B2BRunner.m` | MILSモデルを指定しRunでMILS→SILS→全ログ比較するGUIと実行エンジン |
| `architecture/SatelliteArchitecture.slx` | MILSと同じトップ5要素、Spacecraft dynamicsの4要素、PowerSystemの6要素。GNCは実装モデルを挙動参照 |
| `data/SatelliteData.sldd` | 機体・軌道・センサー・制御・EKFの共有定数 |
| `architecture/SatelliteInterfaces.sldd` | 型、次元、単位、信号配列の契約 |
| `requirements/SatelliteRequirements.slreqx` | 実機の機能・制御・期待動作のDraft正本。機能割当と分析範囲へのリンク |
| `requirements/SatelliteMILSVerification.slreqx` | 旧モデル記述を移したMILS検証仕様・参考情報 |
| `SatelliteMILSWorkbench.m` | パラメーター定義・実行・結果表示・任意の検証とコード生成を集約したライブスクリプト |
| `scripts/MILSWorkflow.m` | パラメーター反映、評価、再生、回帰チェックの共通処理 |
| `tests/run_regression.m` | 現在の辞書パラメーターを使うヘッドレス回帰試験の入口 |

標準ブロックを主体とし、**Spacecraft Dynamics、Orbit Propagator / Kepler、GPS、Extended Kalman Filter、Three-axis Gyroscope、座標変換・クォータニオン演算、Discrete PID Controller（PI設定）、Nonlinear Second-Order Actuator** を使用しています。可視化はsatelliteScenarioへ接続するシミュレーション専用のLevel-2 MATLAB S-Functionです。

ReferenceOrbitの位置・速度がGNCの第2入力 `OrbitReference` に入り、LVLH指向姿勢と角速度指令を生成します。航法推定は姿勢制御のフィードバックに使います。このテンプレートの制御対象は姿勢で、並進軌道を変更する推進制御は含みません。

Sensors/GNSSはGPSライブラリブロックと、ICRF⇔ECEF、LLA、NEDの座標変換を階層化しています。スタートラッカは3軸角度雑音・バイアス・周期・遅延・角速度上限・欠測・再捕捉をモデル化し、GNCは有効更新時に補正、更新間隔ではジャイロで姿勢を伝播します。磁気トルカはWMM地磁場とm×Bで実トルクを計算し、cfg.mtqModeで従来3軸制御(0)、磁気配分(1)、B-dot(2)を選択します。詳細は[磁気トルカとスタートラッカ](docs/magnetic-and-star-tracker.md)を参照してください。

![MILS model](docs/mils-model.png)

![GNC model](docs/gnc-model.png)

GPSとアクチュエータの結線は [GPSサブシステム](docs/gps-model.png)、[3軸アクチュエータ](docs/actuator-model.png) を参照してください。

トップ階層の5つのイメージは `data/mils_icon_*.png` に保存しています。編集・再生成は `scripts/createMILSIcons.m` から行えます。マスク画像だけのため、結線や制御演算には影響しません。

## 初期設定と適用範囲

高度500 km、傾斜角51.6度、12 kg衛星、地心指向。プラントは中心重力を有効にしています。J2・重力傾斜・抗力・太陽輻射圧などはSpacecraft Dynamicsの設定から拡張できます。

**EKFは位置・速度の6状態の軌道航法用**です。姿勢はスタートラッカの新規有効測定とジャイロ伝播を使います。ホイール角運動量・飽和・磁気アンローディングはcfg.mtqMode=3で使用できます（[説明](docs/momentum-unloading.md)）。姿勢MEKF、セーフモードは追加する設計領域です。現在ユーザーが選択したJ2重力設定は維持しています。

GNCは固定ステップ・C・ERT設定。単独生成先は `work/codegen/SatelliteGNC_ert_rtw`。モデル参照SILの生成・ビルド先は `work/codegen/slprj/ert/SatelliteGNC`。実機I/O、スケジューラ、型・スタック制約、PILの適合確認は各プロジェクトで行います。

## SILによるB2B検証

汎用GUIは `ModelB2BApp` で起動します。モデル名・出力数を固定せず、ホストモデル内の参照ブロック、入力Dataset、変数、許容差を指定できます。結果行を選ぶと波形と誤差が表示されます。使い方は[汎用B2B GUI](docs/b2b-gui.md)。衛星の現在の結果を渡す場合は `app=MILSWorkflow.openB2BApp(out)`、ワークベンチでは `openB2BGUI=true` とします。

ワークベンチのセクション15で、記録済みのMeasurement、OrbitReference、StarTrackerUpdateを固定し、汎用B2BRunnerを使って`SatelliteGNC_B2B`の **同じModelブロック**をNormal→Software-in-the-loop (SIL)の順で実行します。SILでは生成Cコードをホスト実行します。

トルク3成分、姿勢誤差1成分、航法推定13成分を、同じサンプル時刻で比較します。判定式は `abs(SIL-Normal) <= AbsTol + RelTol*abs(Normal)`。出力の補間や時間ずらしは行いません。Normal再生と元のMILS結果の一致も確認します。許容差はセクション15で編集できます。

```matlab
b2b = MILSWorkflow.verifySILB2B(out);
b2b.Summary
b2b.Channels
```

結果は `work/b2b/<実行日時>/` に入力・cfg・Normal/SIL結果のMATファイルと判定表CSVとして保存します。最新結果への情報は `work/b2b/latest.mat`。不一致はエラーになり、保存済み結果から調査できます。初回には対応Cコンパイラーが必要です。これは記録した入力範囲のGNC同値性検証であり、PIL、実時間性能や網羅的な故障検証とは別です。

## 製品と環境

MATLAB R2026bで確認。MATLAB、Simulink、Simscape、Simscape Electrical、Aerospace Blockset、Aerospace Toolbox、Control System Toolbox、Navigation ToolboxまたはSensor Fusion and Tracking Toolbox（GPSブロック）、System Composer、Requirements Toolboxを使用。ERT C生成にはSimulink CoderとEmbedded Coderが必要です。通常の実行・回帰チェックにAIツールやMATLAB Agentic Toolkitは不要です。他リリースへの互換保存は未検証です。

## Git運用

モデル、辞書、要件、**`.slmx` リンクファイル**、`.prj`、`resources/project`、スクリプト、資料を一緒にコミットしてください。`work/` の生成物とキャッシュは除外済みです。モデル・辞書の競合はMATLAB/Simulinkの比較・マージ機能で解決します。

ローカルGitを初期化しています。リモート、コミット、pushは利用組織の運用に合わせて設定してください。

詳しくは [設計](docs/design.md)、[検証結果](docs/validation.md)、[拡張手順](docs/customization.md) を参照してください。

## 要求定義とB2B操作

[要求定義書](docs/requirements-definition.md)は、実機機器・運用状態・契機・期待動作・判定基準を定義します。47件の機能要求を正本として管理し、MILSの部分対応と未実装も明記しています。モデル内注釈とDescription、System ComposerのRelateリンクから要求を参照できます。リンクは実機実装・適合検証の完了を意味しません。旧35件は[MILS検証仕様](docs/mils-verification-specification.md)として分離しました。

B2B GUIは ModelB2BApp('SatelliteMILS') で起動し、Runを押すだけでMILS、SILS、全ログ比較を実行します。[操作説明](docs/b2b-gui.md)。
