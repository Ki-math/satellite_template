param([string]$ProjectRoot = (Split-Path -Parent $PSScriptRoot))
# Update existing teaching decks; pictures are embedded, never linked.
# Run exportPowerPresentationFigures in MATLAB before running this script.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$docs = Join-Path $ProjectRoot 'docs'
$stage = Join-Path $ProjectRoot 'work\presentation'
New-Item -ItemType Directory -Path $stage -Force | Out-Null
$navy=0x48301C; $teal=0x929600; $gray=0x62584C
function Find-Shape($slide,$id) {
    foreach($shape in $slide.Shapes) { if($shape.Id -eq $id) { return $shape } }
    throw "Shape $id missing on slide $($slide.SlideIndex)"
}
function Set-Text($slide,$id,$text) { (Find-Shape $slide $id).TextFrame.TextRange.Text=$text }
function Text($slide,$text,$x,$y,$w,$h,$size=20,$color=$navy,$bold=$false) {
    $shape=$slide.Shapes.AddTextbox(1,$x,$y,$w,$h)
    $shape.TextFrame.MarginLeft=0; $shape.TextFrame.MarginRight=0
    $shape.TextFrame.MarginTop=0; $shape.TextFrame.MarginBottom=0
    $shape.TextFrame.WordWrap=-1
    $range=$shape.TextFrame.TextRange; $range.Text=$text
    $range.Font.Name='Meiryo'; $range.Font.NameFarEast='Meiryo'
    $range.Font.Size=$size; $range.Font.Color.RGB=$color
    if($bold) { $range.Font.Bold=-1 }
    return $shape
}
function Picture($slide,$file,$x,$y,$w,$h) {
    $img=[Drawing.Image]::FromFile((Join-Path $docs $file))
    try { $ratio=[double]$img.Width/$img.Height } finally { $img.Dispose() }
    $pw=[Math]::Min($w,$h*$ratio); $ph=$pw/$ratio
    $shape=$slide.Shapes.AddPicture((Join-Path $docs $file),0,-1,($x+($w-$pw)/2),($y+($h-$ph)/2),$pw,$ph)
    return $shape
}
function Reset-Slide($slide,$title,$subtitle='CURRENT MODEL  |  2026.12') {
    while($slide.Shapes.Count -gt 0) { $slide.Shapes.Item(1).Delete() }
    $slide.FollowMasterBackground=0; $slide.Background.Fill.Solid()
    $slide.Background.Fill.ForeColor.RGB=0xFFFFFF
    $null=Text $slide $subtitle 42 22 876 24 12 $teal $true
    $null=Text $slide $title 42 61 876 62 28 $navy $true
    $line=$slide.Shapes.AddLine(42,123,918,123); $line.Line.ForeColor.RGB=$teal
    $null=Text $slide 'Satellite MILS Template  |  学生向け機能解説  |  2026.12' 42 512 830 20 10 $gray
}
function Notes($slide,$content) {
    foreach($shape in $slide.NotesPage.Shapes) {
        if($shape.Type -eq 14 -and $shape.PlaceholderFormat.Type -eq 2) {
            $shape.TextFrame.TextRange.Text=$content; return
        }
    }
}
function Diagram-Slide($slide,$title,$file,$body,$caption,$source) {
    Reset-Slide $slide $title
    $null=Picture $slide $file 42 143 588 310
    $null=Text $slide $body 654 151 264 325 18 $navy
    $null=Text $slide $caption 42 474 876 29 13 $gray
    Notes $slide "$body`r`r$caption`r出典：$source。図は2026-12-01の現行モデルから取得。説明注釈を一時非表示にして撮影し、本文とモデルのDirty状態を復元。モデルの実装・配線は変更していない。"
}
function Box($slide,$label,$x,$y,$w,$h,$size=18) {
    $shape=$slide.Shapes.AddShape(5,$x,$y,$w,$h)
    $shape.Fill.ForeColor.RGB=0xF5F3EE; $shape.Line.ForeColor.RGB=$teal
    $null=Text $slide $label ($x+10) ($y+10) ($w-20) ($h-14) $size $navy $true
}
function Arrow($slide,$x1,$y1,$x2,$y2,$twoWay=$false) {
    $line=$slide.Shapes.AddLine($x1,$y1,$x2,$y2)
    $line.Line.ForeColor.RGB=$teal; $line.Line.Weight=2
    $line.Line.EndArrowheadStyle=3
    if($twoWay) { $line.Line.BeginArrowheadStyle=3 }
}
$app=New-Object -ComObject PowerPoint.Application
try {
foreach($name in @('SatelliteMILS_ResearchEducation','SatelliteMILS_ResearchEducation_Unloading')) {
    $dest=Join-Path $docs "$name.pptx"
    Copy-Item -LiteralPath $dest -Destination (Join-Path $stage "$name-before.pptx") -Force
    $deck=$app.Presentations.Open($dest,0,0,0)
    try {
        # Identify original slides before inserting the new chapter.
        if($deck.Slides.Count -in @(32,34)) {
            for($k=17;$k -ge 10;$k--) { $deck.Slides.Item($k).Delete() }
        }
        if($deck.Slides.Count -notin @(24,26)) { throw 'Unexpected slide count; avoid inserting a duplicate chapter.' }
        $byIndex=@{}; foreach($slide in $deck.Slides) { $byIndex[[int]$slide.SlideIndex]=$slide }
        foreach($slide in $deck.Slides) { foreach($shape in $slide.Shapes) {
            if($shape.HasTextFrame -and $shape.TextFrame.HasText) {
                $shape.TextFrame.TextRange.Text=$shape.TextFrame.TextRange.Text.Replace('2026.11','2026.12').Replace('2026年11月','2026年12月')
            }
        } }
        Set-Text $byIndex[1] 4 "衛星バスの研究・教育を、`r実行できるモデルでつなぐ"
        Notes $byIndex[1] '対象は衛星の機能構成・制御・電源を学ぶ学生。モデルを開いて信号をたどり、計算式と期待する振る舞いを照合する。電源の10～17ページは現行Simscape回路を使用。詳細なアルゴリズム・数式はSatelliteMILS_ModelGuide.mdを併読する。'
        Diagram-Slide $byIndex[4] '衛星バス全体｜GNC・電源・センサーを閉ループで接続' 'mils-model.png' "ReferenceOrbit`r独立したKepler基準`r`rFlightSoftwareGNC`r航法・誘導・姿勢制御`r`rSpacecraft dynamics`r運動・駆動・地磁場・電源`r`rSensors / Visualization`r測定生成・ログ・再生" '真値 → 測定 → 制御指令 → 実トルク → 運動、という循環を追う。' 'models/SatelliteMILS.slx'
        Diagram-Slide $byIndex[9] 'Spacecraft dynamics｜電源制約を受けて衛星が運動する' 'spacecraft-dynamics-power.png' "6DOF`rJ2軌道・剛体姿勢を積分`r`rActuators`rホイール・磁気トルカ`r`rMagneticEnvironment`r機体系の地磁場を計算`r`rPowerSystem`r発電・蓄電・配電・熱`r実測値から駆動比を返す" '運動の積分と電気回路は0.02 s、GNCと電源監督制御は0.1 s。' 'models/SatelliteMILS.slx / Spacecraft dynamics'
        Diagram-Slide $byIndex[10] 'Actuators｜電源制限と角運動量容量を受ける駆動系' 'actuator-model.png' "通常のmode 3`rホイール＋磁気アンロード`r`r電源からの駆動比`rホイール・コイル指令へ反映`r`rホイール容量`r各軸 ±0.05 N m s`r`r実トルク`r駆動応答・容量制限後の`rトルクを6DOFへ渡す" '電源制限は角運動量更新前に適用。保持中のhと機体との結合は残る。' 'Spacecraft dynamics / Actuators; resources/model-algorithms/wheelMomentumStep.m'
        Diagram-Slide $byIndex[15] '磁気制御｜ホイール協調・配分・B-dotを切り替える' 'magnetic-control.png' "mode 0：直接駆動`rmode 1：磁気配分`rmode 2：B-dot`rmode 3：ホイール＋`r磁気アンローディング`r`r各軸 ±2 A m²`r低磁場では指令を抑制`r`r実トルク`r電源制限とコイル応答後の`r実モーメント × 地磁場" '磁場に平行なトルクは瞬時には作れない。配分と実現トルクを比較する。' 'models/MagnetorquerControl.slx; magneticAllocation.m'
        Notes $byIndex[5] 'Kepler基準軌道からLVLH座標系と目標姿勢・軌道角速度を生成。LVLHの計算はMATLAB Function内へインライン展開済み。式と座標系はSatelliteMILS_ModelGuide.mdの基準軌道・誘導の節を参照。図は既存モデル画面を保持。'
        Notes $byIndex[6] 'SatelliteGNCはNavigation、Guidance、AttitudeControlの3機能。測定状態・基準軌道・トラッカ更新を受け、推定状態・姿勢誤差・トルク指令を返す。図は継続利用。詳細な式は解説書を参照。'
        Notes $byIndex[7] '軌道EKFはGNSS位置・速度の6状態を二体RK4で予測・補正。姿勢は新規有効トラッカ取得値と既知遅延を使用し、更新間はジャイロでQuaternionを伝播。姿勢MEKFではない。MATLAB Function内に状態更新の計算を展開済み。出典：解説書、resources/model-algorithms/propagateAttitude.m。'
        Notes $byIndex[8] '最短Quaternion誤差に姿勢比例ゲインを適用し、目標軌道角速度を加える。内側PIは出力飽和とclamping anti-windup。計算内容はMATLAB Function内で可視化。出典：解説書、shortestArcError.m、SatelliteGNC/AttitudeControl。'
        Notes $byIndex[15] '現行mode 3はホイール姿勢制御と磁気アンローディング。磁気配分・B-dot・低磁場保護・指令飽和はMATLAB Function内にインライン展開済み。実磁気モーメントは電源駆動比とコイル一次応答を受け、m×Bで実トルクを生成。出典：magneticAllocation.m、SatelliteMILS_ModelGuide.md。'
        $offset=0; if($name.EndsWith('_Unloading')) { $offset=2 }
        $metrics=$byIndex[(19+$offset)]
        Set-Text $metrics 2 '現行モデルの100秒実行｜航法・姿勢・電源を評価'
        Set-Text $metrics 6 '99 / 99'; Set-Text $metrics 9 '34'; Set-Text $metrics 12 '100 s'
        Set-Text $metrics 17 '7.0919 m'; Set-Text $metrics 20 '1.4895 m'
        Set-Text $metrics 22 '100秒後の姿勢誤差'; Set-Text $metrics 23 '0.0906°'
        Set-Text $metrics 24 'バス最低電圧：27.4001 V'
        Notes $metrics '出典：現行100秒実行の記録とSatelliteMILS_ModelGuide.md。34ログ・99スカラーチャンネル。Normal/SILは99/99一致。位置推定RMS 1.4895 m、測定RMS 7.0919 m、終了姿勢誤差0.0906°、バス最低電圧27.4001 V。条件を変えた場合は再評価する。'
        $requirements=$byIndex[(20+$offset)]
        Set-Text $requirements 9 '47件の機能要求を定義'
        Set-Text $requirements 10 '機能・条件・期待する動作'
        Set-Text $requirements 11 "姿勢保持、電力供給、`r低SOC時の優先給電と`r駆動制限を要求として定義。"
        Set-Text $requirements 7 "衛星バス機能 ↔ 機能要求 ↔ 実装範囲`r機能要求とMILS検証仕様を分け、未実装範囲も明示"
        Notes $requirements '正本：requirements/SatelliteRequirements.slreqx、docs/requirements-definition.md。47件のDraft機能要求。リンクは実機適合性の検証完了を示さない。旧モデル記述はSatelliteMILSVerification.slreqxに分離。'
        $appendix=$byIndex[(23+$offset)]
        Set-Text $appendix 8 "・J2軌道／剛体姿勢とGNC`r・GNSS、ジャイロ、トラッカ`r・ホイールと磁気アンロード`r・Simscape発電・蓄電・7負荷`r・SOC配電監督と集中熱`r・モデル参照SIL／34ログ比較"
        $environment=$byIndex[(24+$offset)]
        Set-Text $environment 7 "確認環境：MATLAB R2026b`rMILS：Simulink / Aerospace Blockset`rAerospace Toolbox / Control System Toolbox`rGPS：Navigation Toolbox等`r電源：Simscape / Simscape Electrical`r要求・構成：Requirements Toolbox / System Composer`rSIL：Simulink Coder / Embedded Coder"
        Set-Text $environment 12 '3  最初はrunSILB2B=falseでMILSを実行'
        Notes $environment 'まずSatelliteTemplate.prjを開き、ワークベンチでrunSILB2B=falseとしてMILSを実行。実行結果の保存先はプロジェクト起動時に作成。必要製品の詳細はREADME.md。SILは対応Cコンパイラーも必要。'
        if($offset -eq 2) {
            Set-Text $byIndex[17] 2 '電源導入前の参考比較｜磁気アンローディング'
            Set-Text $byIndex[17] 3 'HISTORICAL RESULT  |  1200 s  |  現行電源系での再評価は別途必要'
            Notes $byIndex[17] 'この図と数値は電源系統導入前の1200秒比較。現行Simscape電源モデルでの性能確認結果として扱わない。現在の実装の説明は電源章および解説書を参照。'
        }
        $oldGui=$byIndex[(18+$offset)]
        Set-Text $oldGui 16 '図は旧300秒ケースのGUI例。現行モデルでは電源を含む34ログ・99成分を比較。'
        Notes $oldGui '現行モデルは34ログ・99スカラーチャンネルを同じ初期条件のNormal/SILで比較。ここに掲載したGUI画像は旧300秒ケースの操作例。現在の比較結果とは分けて読む。SILの初回は対応Cコンパイラーによるビルドが必要。出典：apps/B2BRunner.m、docs/b2b-gui.md。'
        # Add eight power slides immediately after Spacecraft dynamics.
        $slides=@(); for($k=0;$k -lt 8;$k++) { $slides += $deck.Slides.Add((10+$k),12) }
        Diagram-Slide $slides[0] 'PowerSystem｜環境・電気回路・監督制御の役割' 'power-system-model.png' "Illumination`r食・入射角から照度を作る`r`rBusLoads / PCDU`r負荷要求と優先給電を決定`r`rElectricalNetwork`r実電圧・電流・電荷を解く`r`rTelemetry / ThermalState`r収支・不足電力・温度を計算" 'バッテリSOCはSimscapeの電荷から取得。別のエネルギー積分器で代用しない。' 'SatelliteMILS / Spacecraft dynamics / PowerSystem'
        $s=$slides[1]; Reset-Slide $s '電力の流れ｜発電・蓄電・7負荷の関係' 'FUNCTIONAL DIAGRAM  |  実際のSimscape配線は次ページ'
        Box $s "太陽電池`r実測 Vpv × Ipv" 42 150 192 86
        Box $s "平均コンバータ`r効率・配電係数" 306 150 210 86
        Box $s "DCバス`r電圧・容量電流" 590 150 174 86
        Box $s "バッテリ`r充電／放電" 792 150 126 86 16
        Arrow $s 234 194 306 194; Arrow $s 516 194 590 194; Arrow $s 764 194 792 194 $true
        Arrow $s 677 236 677 306
        $bus=$s.Shapes.AddLine(94,306,866,306); $bus.Line.ForeColor.RGB=$teal; $bus.Line.Weight=3
        $branches=@('CDH','ADCS','TTC','Thermal','Structure','Propulsion','Payload')
        for($k=0;$k -lt 7;$k++) {
            $x=42+129*$k; Arrow $s ($x+52) 306 ($x+52) 353
            Box $s $branches[$k] $x 353 104 54 14
        }
        $null=Text $s '給電優先順：CDH → ADCS → TTC → Thermal → Structure → Propulsion → Payload' 42 435 876 35 17
        $null=Text $s '実計測のSOC・電圧・発電量をPCDUへ戻し、次の制御周期の給電と駆動比を決める。' 42 480 876 25 13 $gray
        Notes $s '現行回路の機能図。線はエネルギー経路を示す概念図であり、物理保存ポートの接続図は次ページ。配電優先順はdistributePower.m。バッテリとバスは双方向。'
        Diagram-Slide $slides[2] 'Simscape回路全体｜物理ポートで電気収支を解く' 'simscape-electrical-network.png' "SolarPower`rSolar Cellと平均コンバータ`r`rEnergyStorage`rBattery・バス容量・センサ`r`rBranchLoads`r7系統の電力指令と電流`r`rElectrical Reference`r基準電位とローカル解法" '保存ポートは電気接続、物理信号は計測・指令。計測後はSimulink信号へ変換。' 'PowerSystem / ElectricalNetwork'
        Diagram-Slide $slides[3] '太陽電池とコンバータ｜照度から実電力へ' 'simscape-solar-power.png' "Solar Cell`r60直列セル・25℃固定`r`r照度`r食・入射余弦を反映`r`r実発電`rVpv × Ipv を計測`r`rバスへの供給`r実測電力 × 効率0.95`r× 配電係数0～1" '固定動作点28 Vの平均モデル。PWMスイッチング・MPPT探索は含まない。' 'ElectricalNetwork / SolarPower; computeIllumination.m'
        Diagram-Slide $slides[4] '蓄電とDCバス｜電荷と電圧過渡を保持する' 'simscape-energy-storage.png' "Battery`r有限電荷：2.857 Ah`r公称80 Wh相当・28 V`r内部抵抗：0.08 Ω`r`rSOC`rネイティブ電荷 / 定格Ah`r`rDCバス容量`r0.005 F・初期28 V`r電流過渡を吸収" '放電電流を正とし、dq/dt = −Ibat / 3600 [Ah/s]。内部抵抗損失はIbat² R。' 'ElectricalNetwork / EnergyStorage'
        Diagram-Slide $slides[5] '7負荷の枝回路｜電力指令を実電流へ変換する' 'simscape-branch-loads.png' "枝ごとの電流指令`rI = P指令 / max(Vbus,20 V)`r`r20 V以上`r定電力負荷`r`r20 V未満`r電流を制限して給電`r`r実給電`rP実 = Vbus × I枝" '電圧低下・優先配電・遮断による未供給電力をログで区別して考察する。' 'ElectricalNetwork / BranchLoads; computePowerTelemetry.m'
        $s=$slides[6]; Reset-Slide $s 'SOC監督制御｜低電力でも重要機能を優先する'
        Box $s "通常運用`r駆動比：1" 42 153 240 78
        Box $s "省電力`r駆動比：0.35" 360 153 240 78
        Box $s "駆動停止`r駆動比：0" 678 153 240 78
        Arrow $s 282 192 360 192; Arrow $s 600 192 678 192
        $null=Text $s 'SOC ≤ 0.25' 281 240 120 26 15
        $null=Text $s 'SOC ≤ 0.10' 599 240 120 26 15
        $null=Text $s "復帰：省電力 → 通常はSOC ≥ 0.35、駆動停止 → 省電力はSOC ≥ 0.25。`rヒステリシスにより境界付近の頻繁な切替を抑える。" 42 289 876 70 20
        $null=Text $s "省電力・駆動停止では追加送信、展開、推進、ペイロードを停止。`rADCS配分不足または観測バス電圧20 V未満でも駆動比を0にする。" 42 380 876 68 20
        $null=Text $s 'SOC ≤ 0.10では通常からも駆動停止へ。監督制御0.1 s、電気回路0.02 s。' 42 479 876 25 14 $gray
        Notes $s '出典：resources/model-algorithms/distributePower.m、docs/power-bus-mils.md。SOC≤0.10で通常から駆動停止へ直接移行する条件もある。復帰は省電力を経由。駆動比は実トルク・磁気モーメントへ反映する。'
        $s=$slides[7]; Reset-Slide $s '電源の演習｜収支・温度・姿勢のつながりを説明する'
        $null=Text $s "観察する信号`rバス電圧、Battery SOC、枝電流、発電量、未供給電力、駆動比、姿勢誤差" 42 151 876 75 22
        $null=Text $s "電流収支`rIconverter + Ibattery − ΣIload − Icapacitor = 0" 42 247 876 65 22
        $null=Text $s "熱の連成`r実給電負荷・変換損失・電池I²Rが発熱へ。ヒータは285 KでON、290 KでOFF。" 42 334 876 65 20
        $null=Text $s "演習：照度を下げる／初期SOCを変える／TTC送信を重ねる。`r電圧・SOC・駆動比の変化を時系列で追い、姿勢応答の変化を説明する。" 42 431 876 61 19
        Notes $s '出典：computePowerTelemetry.m、computeThermalStep.m、docs/power-bus-mils.md。熱モデルはSimulinkの集中定数モデル。電気回路の熱保存ポートとの連成ではない。KCL残差、未供給電力、温度、姿勢を同じ時刻で観察する。'
        foreach($slide in $deck.Slides) { foreach($shape in $slide.NotesPage.Shapes) {
            if($shape.Type -eq 14 -and $shape.PlaceholderFormat.Type -eq 2 -and $shape.TextFrame.HasText) {
                $shape.TextFrame.TextRange.Text=$shape.TextFrame.TextRange.Text.Replace('scripts/SpacecraftAlgorithms.m','docs/matlab-function-implementation.md').Replace('SpacecraftAlgorithms.attitudeEstimate','MATLAB Function内の姿勢推定').Replace('13種類のログ','34種類のログ')
            }
        } }
        $deck.SaveAs((Join-Path $stage "$name.pptx"),24)
        $deck.SaveAs((Join-Path $stage "$name.pdf"),32)
        foreach($n in @(9,10,11,12,13,14,15,16,17,18)) {
            $deck.Slides.Item($n).Export((Join-Path $stage "$name-slide-$n.png"),'PNG',1600,900)
        }
        $report=@()
        foreach($slide in $deck.Slides) { foreach($shape in $slide.Shapes) {
            if($shape.HasTextFrame -and $shape.TextFrame.HasText) {
                if($shape.TextFrame2.TextRange.BoundHeight -gt $shape.Height+5 -or $shape.TextFrame2.TextRange.BoundWidth -gt $shape.Width+5) {
                    $report += "Slide $($slide.SlideIndex), shape $($shape.Id): text may overflow"
                }
            }
        } }
        [IO.File]::WriteAllLines((Join-Path $stage "$name-layout-audit.txt"),$report)
        $notes=@("# 衛星バスMILS：学生向けスライド解説",'',"更新日：2026-12-01。全$($deck.Slides.Count)枚。電源系は現行Simscape回路を反映。",'',
            '10～17ページ：電源系の構成・電力経路・回路全体・太陽電池・蓄電・7負荷・SOC監督制御・演習。',
            '新しい回路図は2026-12-01に現行モデルから取得。既存のGNC・センサー等の図は継続利用。',
            'アンローディング版に残した1200秒の性能図は電源導入前の参考結果。現行回路での結果と混同しない。','')
        foreach($slide in $deck.Slides) {
            $title=''; $largestFont=0; foreach($shape in $slide.Shapes) {
                if($shape.HasTextFrame -and $shape.TextFrame.HasText -and $shape.Top -lt 140 -and $shape.TextFrame.TextRange.Font.Size -gt $largestFont) {
                    $title=$shape.TextFrame.TextRange.Text.Replace("`r",' ')
                    $largestFont=$shape.TextFrame.TextRange.Font.Size
                }
            }
            if(-not $title) { $title="スライド$($slide.SlideIndex)" }
            $notes += "## $($slide.SlideIndex). $title"; $notes += ''
            foreach($shape in $slide.NotesPage.Shapes) {
                if($shape.Type -eq 14 -and $shape.PlaceholderFormat.Type -eq 2 -and $shape.TextFrame.HasText) {
                    $notes += $shape.TextFrame.TextRange.Text.Replace("`r","`n")
                }
            }
            $notes += ''
        }
        [IO.File]::WriteAllText((Join-Path $docs "$($name)_notes.md"),($notes -join "`n").TrimEnd()+"`n",[Text.UTF8Encoding]::new($false))
        Write-Output "$name : $($deck.Slides.Count) slides; layout audit $($report.Count) findings"
    } finally { $deck.Close() }
    Copy-Item -LiteralPath (Join-Path $stage "$name.pptx") -Destination $dest -Force
    Copy-Item -LiteralPath (Join-Path $stage "$name.pdf") -Destination (Join-Path $docs "$name.pdf") -Force
}
} finally { $app.Quit() }
