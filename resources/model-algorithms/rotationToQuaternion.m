function q=rotationToQuaternion(rotation)
%#codegen
% 3軸回転ベクトルを四元数へ変換
%
% 入力:
% rotation(3) 軸方向×回転角 [rad]
%
% 出力:
% q(4) スカラー先頭の単位四元数
%
% 処理の流れ:
% theta=norm(rotation)。通常は[cos(theta/2);sin(theta/2)*rotation/theta]、theta<1e-12では[1;rotation/2]を計算し、正規化する。
%
% 状態:
% 状態保持なし。
%
% 実装範囲・注意:
% 入力はオイラー角ではなく回転ベクトル。小角分岐は0割りを避ける。
% Scalar-first unit quaternion from a three-axis rotation vector [rad].
    % 【角度と軸】ノルムが回転角、正規化した方向が回転軸。
    angle=norm(rotation);
    % 【微小角】sin(theta/2)/thetaの0割りを小角近似で避ける。
    if angle<1e-12
        q=[1;rotation/2];
    else
        q=[cos(angle/2);sin(angle/2)*rotation/angle];
    end
    % 【出力】近似・丸めによるノルムずれを正規化する。
    q=q/norm(q);
end
