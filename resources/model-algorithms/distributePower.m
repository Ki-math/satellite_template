function [commands,fraction,mode,scale]=distributePower(requested,measure,previousMode,parameters)
%#codegen
% SOCと実測電力による配電・駆動監督
%
% 入力:
% requested(7) 枝要求 [W]、measure(14) 前周期の回路計測、previousMode 前の電源状態
%
% 出力:
% commands(7) 枝電力指令 [W]、fraction PV変換器係数[0,1]、mode 電源状態、scale 駆動比[0,1]
%
% 処理の流れ:
% 1. 前のmodeとSOCで0通常/1省電力/2駆動停止を更新する。
% 2. 省電力/停止では追加送信・展開・推進・観測を抑える。
% 3. PV電力と放電余裕をCDHから順に配る。
% 4. 充電余裕を含めた変換器係数を求める。
% 5. ADCS配分不足・低電圧で駆動を0にする。
%
% 状態:
% modeは外側の遅延で保持。SOCは回路の電荷状態を観測し、この関数では積分しない。
%
% 実装範囲・注意:
% 実給電ではなく監督指令。サンプル遅れ・電圧過渡・容量電流で実給電と差が出る。
% 電圧下限は換算用、低電圧判定は下限化前のmeasure(2)を使う。
% enabled=0は駆動比だけを1へ戻し、負荷配分や状態は継続。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 1: Ts / 監督周期 / s
% 2: Vnom / 公称電圧（配列互換用） / V
% 3: capacity / 定格電荷容量 / Ah
% 4: charge target / 監督充電目標 / W
% 5: discharge target / 監督放電目標 / W
% 6: converter efficiency / PV変換効率 / 1
% 7: shed SOC / 省電力移行 / 1
% 8: restore SOC / 通常復帰 / 1
% 9: critical SOC / 駆動停止移行 / 1
% 10: recover SOC / 駆動停止から省電力復帰 / 1
% 11: safe scale / 省電力時の駆動比 / 1
% 12: enabled / 監督駆動制限の有効化 / 0/1
% 13: TTC standby / 通信の維持電力 / W
% 14: reserve SOC / 放電予約 / 1
% 15: charge ceiling / 充電抑制SOC / 1
% 16: minimum voltage / 電流換算の電圧下限 / V
% 17: brownout voltage / 駆動停止電圧 / V
% 18: PV voltage / PV動作電圧（この関数では未使用） / V
% parameters=[Ts; Vnom; Ah; charge W; discharge W; converter efficiency;
% shed SOC; restore SOC; critical SOC; recover SOC; safe drive ratio;
% supervisor enabled; TTC standby W; reserve SOC; charge ceiling SOC;
% minimum load V; brownout V; PV operating V].
    requested=reshape(requested,7,1);
    measure=reshape(measure,14,1);
    parameters=reshape(parameters,18,1);
    % 【観測】SOCはmeasure(4)。換算電圧は負荷モデルと同じ下限を使う。
    soc=measure(4); voltage=max(measure(2),parameters(16));
    solarBusW=max(0,measure(1))*parameters(6);
    % 【状態遷移】0→1/2、1→0/2、2→1。閾値の等号を含む。
    mode=previousMode;
    if mode==0
        if soc<=parameters(9), mode=2;
        elseif soc<=parameters(7), mode=1;
        end
    elseif mode==1
        if soc<=parameters(9), mode=2;
        elseif soc>=parameters(8), mode=0;
        end
    elseif soc>=parameters(10)
        mode=1;
    end
    % 【要求調整】元のrequestedを保存し、配分用desiredだけを変更。
    desired=requested;
    scale=1;
    if mode~=0
        desired(3)=min(requested(3),parameters(13));
        desired(5:7)=0;
        scale=parameters(11);
    end
    if mode==2, scale=0; end
    % Available coulombs are measured by the Simscape Battery. No
    % separate simulated battery energy or SOC integrator is used.
    % 【放電余裕】(SOC-reserve)*Ah*3600は使用可能な電荷[C]。Tsで割り電流、Vを掛け電力へ。
    dischargeW=min(parameters(5),max(0,soc-parameters(14))*parameters(3)*3600*voltage/parameters(1));
    availableW=solarBusW+dischargeW;
    commands=zeros(7,1);
    % 【優先配分】各枝=min(要求,残量)。残量を順に減らす。
    for k=1:7
        commands(k)=min(max(0,desired(k)),availableW);
        availableW=availableW-commands(k);
    end
    % 【充電余裕】電力目標/Vと、次周期の電荷余裕/Tsの小さい方。
    chargeA=min(parameters(4)/voltage,max(0,parameters(15)-soc)*parameters(3)*3600/parameters(1));
    % 【変換器係数】負荷+許容充電をPV変換可能電力で割り、最大1に制限。
    fraction=0;
    if solarBusW>0
        fraction=min(1,(sum(commands)+chargeA*voltage)/solarBusW);
    end
    % 【最終駆動許可】配分不足または実測低電圧では0。検証用無効化では1。
    if commands(2)+1e-10<desired(2) || measure(2)<parameters(17), scale=0; end
    if parameters(12)==0, scale=1; end
end
