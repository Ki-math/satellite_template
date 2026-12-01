# 拡張手順

ライブスクリプトのルートフォルダーは、開いているMATLAB ProjectのRootFolderから取得する。Live Editorのセクション実行ではmfilenameがEditor_*の一時フォルダーを返す場合があるため、プロジェクト判定や結果の保存先に使用しない。

1. `SatelliteMILSWorkbench.m` のパラメーターセクションを編集し、派生値の計算と「パラメーターをモデルへ反映」まで実行する。辞書とライブスクリプトを一緒にコミットする。
2. 同じライブスクリプトの実行・評価セクションを進める。追加検証はrunExtendedChecks、C生成はgenerateCodeをtrueにする。異なるミッションでは共通処理の判定条件も要求に合わせて変更する。
3. PlantでJ2や擾乱を有効化するとKepler基準との差が生じる。対応する高精度基準に置き換え、EKFのモデル化誤差・共分散も見直す。
4. 姿勢推定器を追加する場合、Navigationの正規化とジャイロ経路をMEKF等へ置換する。軌道EKFと姿勢EKFの状態・初期化を分けて設計する。
5. リアクションホイールと磁気アンローディングはcfg.mtqMode=3で使用する。容量・慣性・初期角運動量・開始停止閾値をワークベンチで設定する。詳細はmomentum-unloading.md。
6. 周期を変更する場合はRate Transition、タイムスタンプ、欠測、遅延の扱いを設計する。
7. GNCの入出力変更後はSystem Composer参照・型辞書・要件リンクを更新する。モデル再作成によるSID変更はリンクを壊し得るため、既存モデルを編集する運用を推奨する。

シナリオ表示は `createMILSScenario.m` の `satellite` / `pointAt` / `satelliteScenarioViewer` 設定で変更する。標準のSmallSat.glb形状を使用し、`Visual3DModel` で別のglTF/GLBモデルへ変更できる。表示用の採取周期はcfg.scenarioSampleTime、エポックはcfg.epochJulianDate。シミュレーションとシナリオで同じエポックを使う。

ReferenceOrbitはGNCへの姿勢誘導指令源。別の目標軌道・指向計画を使う場合はGNCのOrbitReference入力契約を保って変更する。現在は軌道遷移用スラスタの誘導制御ではない。

GPSの精度と相関を変更する場合、cfg.navRと航法モデルも見直す。標準GPSブロックの速度は対地速度・コース誤差モデルを含み、理想的なゼロ平均の直交3軸雑音と同じではない。初期版の速度共分散は保守的な設定で、バイアス推定は別途追加する。

複数人で同じslxを編集する頻度が高ければ、所有境界に合わせてセンサー・アクチュエータも参照モデルへ分割できる。

トップ階層のブロック画像は `createMILSIcons` で再生成できる。現在のブロック寸法に合わせたPNGとし、図全体・余白を含めて書き出す。ブロックの縦横比を変更した場合は、このスクリプトの該当するキャンバス寸法も合わせる。画像表示の変更に自動レイアウトは不要。

Spacecraft dynamicsの画像は、地球・軌道・機体3軸を示す模式図。衛星の両パネルは共通の軸・面で描画する。衛星図だけ再生成する場合は `createMILSIcons(["spacecraft","visualization"])` を使う。

モデル参照SILのB2B検証はrunSILB2Bで有効・無効を切り替える。比較条件はワークベンチのセクション15にあるb2bAbsoluteToleranceとb2bRelativeToleranceで設定する。GNCの入出力を変更した場合は、SatelliteGNC_B2BのインターフェースとMILSWorkflow.verifySILB2Bの17成分定義も同時に更新する。過去のMILS結果を再利用するときは、その実行時cfgと現在のモデルの整合が必要で、Normal再生との差も検証される。
