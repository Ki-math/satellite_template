function [nextH,reaction,rpm,saturated]=wheelMomentumStep(command,h,parameters)
%#codegen
% ホイール容量を守るトルクと角運動量更新
%
% 入力:
% command(3) 機体への反作用トルク [N m]、h(3) 現在のロータ角運動量 [N m s]
%
% 出力:
% nextH(3) 次状態、reaction(3) 実現トルク、rpm(3) 現在のロータ速度、saturated(3) 制限状態
%
% 処理の流れ:
% 指令をトルク上限へ制限する。さらに次のhが±hmaxを越えないトルク範囲へ制限し、hNext=h-dt*reactionで更新する。現在hからrpmを求める。
%
% 状態:
% この関数は状態を保持せず、外側の遅延ブロックがhを保存する。
%
% 実装範囲・注意:
% 機体への正の反作用トルクはロータhを減らす。rpmはnextHではなく現在hの値。
% mode 3以外は直接トルク近似へ戻し、nextH/rpm/飽和を0にする。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 1: dt / 積分周期 / s
% 2: hmax / 各軸の角運動量容量 / N m s
% 3: tmax / 各軸トルク上限 / N m
% 4: rotor inertia / 各ロータの慣性 / kg m^2
% 5: mode / 3でホイール更新を使用 / 0/1/2/3
% parameters=[step s; capacity N*m*s; max torque N*m; rotor kg*m^2; mode].
% Exact constant-torque momentum increment over one plant sample.
% Limit torque BEFORE integration; never discard stored momentum.
    dt=parameters(1); hmax=parameters(2); tmax=parameters(3);
    % 【方式】ホイール状態を使用するのはmode 3。
    if parameters(5)~=3
        nextH=zeros(3,1); reaction=command;
        rpm=zeros(3,1); saturated=false(3,1);
        return
    end
    % 【能力制限】まず駆動トルク上限を適用する。
    reaction=min(max(command,-tmax),tmax);
    % 【容量制限】-hmax<=h-dt*tau<=hmaxからtauの下限/上限を求める。
    lower=(h-hmax)/dt; upper=(h+hmax)/dt;
    reaction=min(max(reaction,lower),upper);
    % 【反作用の符号】機体に加えたトルクとロータへのトルクは逆向き。
    nextH=h-dt*reaction;
    % 【速度】omega=h/J、rpm=omega*60/(2*pi)。
    rpm=h/parameters(4)*60/(2*pi);
    % 【状態】指令が制限された軸、または容量端近傍をtrueにする。
    saturated=abs(command-reaction)>1e-12 | abs(h)>=hmax-1e-10;
end
