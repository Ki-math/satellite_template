function [monitor,branch,solarW,capW,kclA,current,voltage,lossW]=computePowerTelemetry(measure,requested,parameters)
%#codegen
% 回路の実測値から電力と収支を集約
%
% 入力:
% measure(14) 回路計測値（対応表参照）、requested(7) 要求電力 [W]
%
% 出力:
% monitor(6)=[SOC;電池W;実給電W;不足W;余剰抑制W;収支残差W]
% branch(7) 実枝電力、solarW、capW、kclA、current、voltage、lossW
%
% 処理の流れ:
% 電圧×電流で各電力を求める。電池は放電正、容量は充電正。生の電流でKCL残差を求め、電圧を掛けて電力残差にする。要求と実給電の差、PVと変換器の差を集約する。
%
% 状態:
% 状態保持なし。
%
% 実装範囲・注意:
% branchは負の電力を0へクリップするがKCLは生の電流で計算する。
% 不足電力には意図的な負荷遮断も含む。lossWには抑制余剰の散逸も含む。
% 収支の小ささは回路の整合性であり、機器性能を示す値ではない。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 6: converter efficiency / PV変換可能電力を求める係数 / 1
% その他: compatibility / 18要素の監督配列を共有。他の値はここでは使わない / -
% measure=[PV W; bus V; battery A; SOC; loads A (7); converter A; capacitor A; battery loss W].
% monitor=[SOC; battery W; supplied W; unserved W; curtailed W; balance residual W].
    measure=reshape(measure,14,1);
    requested=reshape(requested,7,1);
    parameters=reshape(parameters,18,1);
    % 【計測抽出】PV電力は非負、電池電流は放電正の符号を保つ。
    solarW=max(0,measure(1)); voltage=measure(2); current=measure(3);
    % 【実給電】Vbus*Ibranchを各枝ごとに計算する。
    branch=max(0,voltage*measure(5:11));
    % 【符号】電池Wは放電正、容量Wは容量へ蓄積する方向が正。
    batteryW=voltage*current;
    converterW=voltage*measure(12);
    capW=voltage*measure(13);
    % 【電流収支】電池+変換器-全負荷-容量電流。クリップ前の電流を使用。
    kclA=current+measure(12)-sum(measure(5:11))-measure(13);
    % 【余剰】変換可能なPV電力から実変換器出力を引く。
    curtailedW=max(0,solarW*parameters(6)-converterW);
    % 【不足】元の全要求から実給電合計を引く。
    unservedW=max(0,sum(requested)-sum(branch));
    residualW=voltage*kclA;
    % 【出力配列】ここで定義した6要素順を保持する。
    monitor=[measure(4);batteryW;sum(branch);unservedW;curtailedW;residualW];
    % Includes converter losses and deliberately dumped PV power,
    % plus the native battery's fixed-resistance I^2 R dissipation.
    % 【発熱】PV入力-変換器出力と、電池の抵抗損失を加える。
    lossW=max(0,solarW-converterW)+max(0,measure(14));
end
