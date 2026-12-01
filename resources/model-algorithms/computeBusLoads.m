function [requested,nextHeater]=computeBusLoads(feedback,time,temperature,heater,parameters)
%#codegen
% 実現駆動と作動区間から7枝の要求電力を計算
%
% 入力:
% feedback(9)=[実モータ反作用トルク(3);実磁気モーメント(3);ロータh(3)]
% time [s]、temperature [K]、heater 前周期ヒータ状態
%
% 出力:
% requested(7) 各枝の要求 [W]、nextHeater 次のヒータ状態
%
% 処理の流れ:
% ロータ速度h/Jと実トルクから機械電力を計算する。トルク比二乗の駆動損失と磁気モーメント比二乗のコイル電力を加える。ヒータを温度ヒステリシスで切り替え、送信/展開/推進/観測の時刻条件を加算する。
%
% 状態:
% ヒータ状態は外側の遅延で保持。feedbackは前周期の実現駆動を用いる。
%
% 実装範囲・注意:
% 要求電力であり、実給電とは別。回生をモデル化せず機械電力の絶対値を使用する。
% 観測は開始後継続、展開/推進は開始を含み終了を含まない区間。
% mode 3以外で機械ホイール電力だけを0にし、待機・駆動損失・コイル分は残る。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 1: CDH power / 搭載計算機定常負荷 / W
% 2: sensor power / ADCSセンサ定常負荷 / W
% 3: wheel idle / ホイール待機負荷 / W
% 4: wheel efficiency / 機械電力から電気電力への効率 / 1
% 5: drive loss / 最大トルク時の各軸損失 / W
% 6: coil power / 最大磁気モーメント時の各軸電力 / W
% 7: torque maximum / トルク比の基準 / N m
% 8: dipole maximum / 磁気モーメント比の基準 / A m^2
% 9: rotor inertia / 速度算出用ロータ慣性 / kg m^2
% 10: mode / ホイール機械電力を計上する方式 / 0/1/2/3
% 11: TTC standby / 通信待受け / W
% 12: TTC increment / 送信中の追加負荷 / W
% 13: TTC start / 最初の送信開始 / s
% 14: TTC period / 送信周期 / s
% 15: TTC duration / 各送信継続時間 / s
% 16: payload power / 観測負荷 / W
% 17: payload start / 観測開始 / s
% 18: deployment enabled / 展開負荷有効 / 0/1
% 19: deployment power / 展開負荷 / W
% 20: deployment start / 展開開始 / s
% 21: deployment duration / 展開継続 / s
% 22: propulsion enabled / 推進負荷有効 / 0/1
% 23: propulsion power / 推進負荷 / W
% 24: propulsion start / 推進開始 / s
% 25: propulsion duration / 推進継続 / s
% 26: heater power / ヒータ負荷 / W
% 27: heater on / ヒータ投入温度 / K
% 28: heater off / ヒータ停止温度 / K
% Feedback=[motor reaction N*m (3); coil A*m^2 (3); rotor N*m*s (3)].
% Branch order: CDH, ADCS, TTC, Thermal, Structure, Propulsion, Payload.
    % 【信号形状】列ベクトル化し、トルク・磁気モーメント・hの3群へ分ける。
    feedback=reshape(feedback,9,1);
    parameters=reshape(parameters,28,1);
    % Feedback is sampled at the preceding control epoch: realized
    % motor reaction torque, coil moment and stored rotor momentum.
    torque=feedback(1:3); moment=feedback(4:6); h=feedback(7:9);
    % 【機械→電気】sum(abs(tau*(h/J)))/eta。回生分も消費として近似。
    mechanicalW = sum(abs(torque.*h/parameters(9)))/parameters(4);
    % 【駆動損失】各軸の(tau/tauMax)^2に比例する近似。
    driveLoss = parameters(5)*sum((torque/max(parameters(7),eps)).^2);
    if parameters(10)~=3
        mechanicalW=0; % legacy ideal torque actuator has no rotor
    end
    % 【コイル電力】各軸の(m/mMax)^2に比例する抵抗負荷の近似。
    coilW = parameters(6)*sum((moment/max(parameters(8),eps)).^2);
    % 【ヒステリシス】投入以下でON、停止以上でOFF、間は前状態を保持。
    nextHeater = heater;
    if temperature<=parameters(27), nextHeater=1;
    elseif temperature>=parameters(28), nextHeater=0;
    end
    % 【時刻条件】送信は周期的、展開/推進は有限区間、観測は開始後継続。
    tx = time>=parameters(13) && mod(max(0,time-parameters(13)),parameters(14))<parameters(15);
    deploying = parameters(18)~=0 && time>=parameters(20) && time<parameters(20)+parameters(21);
    firing = parameters(22)~=0 && time>=parameters(24) && time<parameters(24)+parameters(25);
    % 【枝順序】CDH, ADCS, TTC, Thermal, Structure, Propulsion, Payload。
    requested = [parameters(1);parameters(2)+parameters(3)+mechanicalW+driveLoss+coilW; ...
        parameters(11)+parameters(12)*double(tx);parameters(26)*nextHeater; ...
        parameters(19)*double(deploying);parameters(23)*double(firing); ...
        parameters(16)*double(time>=parameters(17))];
end
