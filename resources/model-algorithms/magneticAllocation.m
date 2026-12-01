function [directTorque,dipole,active]=magneticAllocation(torque,field,mode,parameters,h,rate,magneticTorque)
%#codegen
% 磁気駆動配分とホイール・アンローディング
%
% 入力:
% torque(3) 機体へ加えたいトルク [N m]
% field(3) 機体系磁場 [T]
% mode 駆動方式: 0=直接トルク, 1=磁気配分, 2=B-dot, 3=ホイール+磁気放出
% h(3) ホイール角運動量 [N m s], rate(3) 機体角速度 [rad/s]
% magneticTorque(3) コイル応答後の実トルク [N m]
%
% 出力:
% directTorque(3) 直接/ホイール反作用トルク [N m]
% dipole(3) 磁気モーメント指令 [A m^2], active アンローディング状態
%
% 処理の流れ:
% 1. 前回磁場と平滑化した磁場微分を保持し、毎周期更新する。
% 2. mode 0/1/2では直接トルク、磁気配分、B-dotを選ぶ。
% 3. mode 3ではh-targetのノルムに開始/停止ヒステリシスを適用する。
% 4. 放出トルクを磁気モーメントへ配分し、実コイルトルクとジャイロ結合を補償する。
%
% 状態:
% previous=前回のfield、derivative=平滑化dB/dt、unloading=開始/停止の保持状態。
% 初回dB/dtは0。方式変更だけでは磁場履歴をリセットしない。
% mode 3以外ではunloading=falseへ戻す。
%
% 実装範囲・注意:
% m×BではB方向のトルクを作れない。磁気配分は指令のB直交成分を実現する。
% mode 1/2の各軸クリップと、mode 3の一様縮小では方向保持の扱いが異なる。
% B-dotは観測した機体系磁場の変化を使い、純粋な機体回転成分を分離しない。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 1: Ts / サンプル周期 / s
% 2: maximum / 各軸磁気モーメント上限 / A m^2
% 3: minimumField / 磁場ノルムの下限 / T
% 4: B-dot gain / 磁場微分から駆動へのゲイン / A m^2 s/T
% 5: filter time / 磁場微分フィルタ時定数 / s
% 6: unload gain / 角運動量誤差の減衰ゲイン / 1/s
% 7: unload on / 開始する誤差ノルム / N m s
% 8: unload off / 停止する誤差ノルム / N m s
% 9:11: target h / 目標角運動量 / N m s
% parameters=[Ts; max dipole; minimum B; B-dot gain; B-dot filter time;
% unloading gain; unloading on/off momentum norms; target momentum (3)].
% Keep B-dot history and unloading hysteresis in this block.
% 【状態保持】磁場履歴とアンローディングのラッチをブロック内に持つ。
persistent previous derivative unloading
if isempty(previous)
    previous=field;
    derivative=zeros(3,1);
end
if isempty(unloading), unloading=false; end
Ts=parameters(1);
maximum=parameters(2);
minimumField=parameters(3);
% 【磁場微分】alpha=exp(-Ts/tau)。前回微分と今回の差分を混ぜる。
alpha=exp(-Ts/max(parameters(5),Ts));
derivative=alpha*derivative+(1-alpha)*(field-previous)/Ts;
previous=field;
directTorque=zeros(3,1);
dipole=zeros(3,1);
% 【方式選択】直接トルク、磁気配分、B-dot。低磁場時は磁気指令0。
if mode==0
    % 【協調補償】実コイルトルクを引き、omega×hを加えて機体の指令を保つ。
    directTorque=torque;
elseif dot(field,field)>=minimumField^2
    if mode==1
        dipole=cross(field,torque)/dot(field,field);
    elseif mode==2
        dipole=-parameters(4)*derivative;
    end
    dipole=min(max(dipole,-maximum),maximum);
end
active=false;
if mode==3
    % 【ヒステリシス】開始以上でON、停止以下でOFF、その間は前状態を保持。
    error=h-parameters(9:11);
    if norm(error)>=parameters(7)
        unloading=true;
    elseif norm(error)<=parameters(8)
        unloading=false;
    end
    active=unloading;
    if unloading && dot(field,field)>=parameters(3)^2
        % 【配分】desired=-gain*(h-target)。m=(B×desired)/|B|^2。
        desired=-parameters(6)*error;
        dipole=cross(field,desired)/dot(field,field);
        % Uniform limiting preserves the commanded unloading direction.
        scale=max(1,max(abs(dipole))/max(parameters(2),eps));
        dipole=dipole/scale;
        if parameters(2)==0, dipole=zeros(3,1); end
    end
    % Cancel actual coil torque (including lag) and rotor gyroscopic torque.
    directTorque=torque-magneticTorque+cross(rate,h);
else
    unloading=false;
end
end
