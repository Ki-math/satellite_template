function estimate=propagateAttitude(measured,rate,fresh,parameters,initial)
%#codegen
% ジャイロ姿勢伝播と星姿勢の遅延補償
%
% 入力:
% measured(4) 新規星姿勢四元数、rate(3) 機体系角速度 [rad/s]
% fresh 新規有効測定フラグ、initial(4) 初期姿勢
%
% 出力:
% estimate(4) 推定姿勢。スカラー先頭、単位四元数。
%
% 処理の流れ:
% 1. 初回はinitialを正規化して状態にする。
% 2. fresh=trueでは星姿勢を基準に、遅延期間分の回転を右から乗算する。
% 3. fresh=falseでは保持姿勢に1周期分のジャイロ回転を乗算する。
% 4. 最後に正規化して状態と出力を更新する。
%
% 状態:
% persistent stateが前周期の姿勢を保持する。
% 初回でfresh=falseのときは追加伝播を行わない。
%
% 実装範囲・注意:
% 一定角速度による遅延補償。姿勢のMEKF/共分散更新やジャイロバイアス推定は行わない。
% 角速度が途中で変化する場合、遅延区間の積分誤差が残る。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 1: sample period / 伝播に用いる周期 / s
% 2: tracker latency / 補償する配送遅延 / s
% parameters=[sample period; known tracker latency] in seconds.
% Measurement correction and gyro-only propagation use the same scalar-first
% quaternion product. The first sample does not propagate the initial state.
% 【初期化】初回はinitial/norm(initial)。firstで初回伝播を抑える。
persistent state
first=false;
if isempty(state)
    state=initial/norm(initial);
    first=true;
end
% 【更新元と時間】新規測定なら遅延分、通常伝播ならサンプル周期分。
if fresh || ~first
    if fresh
        rotation=rate*parameters(2);
        attitude=measured;
    else
        rotation=rate*parameters(1);
        attitude=state;
    end
    % 【回転増分】theta=|omega*dt|。微小角は[1;rotation/2]を使う。
    angle=norm(rotation);
    if angle<1e-12
        increment=[1;rotation/2];
    else
        increment=[cos(angle/2);sin(angle/2)*rotation/angle];
    end
    increment=increment/norm(increment);
    % Quaternion product: attitude * increment.
    % 【四元数積】a*b=[a0*b0-aV・bV; a0*bV+b0*aV+aV×bV]。
    state=[attitude(1)*increment(1)-dot(attitude(2:4),increment(2:4)); ...
        attitude(1)*increment(2:4)+increment(1)*attitude(2:4)+ ...
        cross(attitude(2:4),increment(2:4))];
end
% 【正規化】丸めによるノルムずれを抑える。
state=state/max(norm(state),1e-12);
estimate=state;
end
