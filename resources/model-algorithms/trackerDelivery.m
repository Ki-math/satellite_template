function [fresh,valid,age]=trackerDelivery(available,time,parameters)
%#codegen
% 星姿勢の配送周期と測定経過時間
%
% 入力:
% available 受け取った取得可否、time 現在時刻 [s]
%
% 出力:
% fresh 新規有効フレーム、valid 配送可能性、age 最終取得からの経過 [s]
%
% 処理の流れ:
% 時刻をtick=round(time/Ts)へ換算する。遅延tick以降で取得周期の位相が一致したときfresh=true。取得時刻=time-latencyを保存してageを求める。
%
% 状態:
% lastAcquisitionを保持する。受信前のageは-1。
%
% 実装範囲・注意:
% 周期/遅延はTsの整数倍に設定する前提。validはfreshと異なり、取得周期間でも成立し得る。
% ageは受信後ではなく取得後の経過時間。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 1: Ts / 配送処理周期 / s
% 2: period / 星姿勢の取得周期 / s
% 3: latency / 配送遅延 / s
% parameters=[sample time; acquisition period; delivery latency] in seconds.
    % 【履歴】未取得を-1で表す。
    persistent lastAcquisition
    if isempty(lastAcquisition), lastAcquisition=-1; end
    % 【時間の離散化】秒をサンプルtickへ換算する。
    Ts=parameters(1); period=round(parameters(2)/Ts); latency=round(parameters(3)/Ts);
    tick=round(time/Ts);
    % 【有効性】遅延が終わりavailableが成立していること。
    valid=logical(available) && tick>=latency;
    % 【新規フレーム】周期位相が合うtickだけ更新する。
    fresh=valid && mod(tick-latency,period)==0;
    % 【取得時刻】配送時刻から既知遅延を引いて記録する。
    if fresh, lastAcquisition=time-parameters(3); end
    age=-1;
    if lastAcquisition>=0, age=max(0,time-lastAcquisition); end
end
