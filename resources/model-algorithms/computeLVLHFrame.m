function [C,omegaI]=computeLVLHFrame(state)
%#codegen
% 基準軌道からLVLH指向目標を生成
%
% 入力:
% state(6)=[慣性系位置 r(3) [m]; 速度 v(3) [m/s]]
%
% 出力:
% C(3,3) 慣性系ベクトルをLVLH成分へ写す行列、omegaI(3) 基準角速度 [rad/s]
%
% 処理の流れ:
% h=r×v。Z=-r/|r|を地心方向、Y=-h/|h|を軌道法線の反対、X=Y×Zとする。軸をCの行へ並べ、omegaI=h/(r・r)を求める。
%
% 状態:
% 状態保持なし。
%
% 実装範囲・注意:
% rとhが0ではない軌道状態を前提とする。近ゼロの軌道角運動量や位置に対する退避は実装しない。
% ICRF position/velocity -> body-pointing LVLH axes and orbital rate.
% 【入力分割】位置と速度は同じ慣性系・同じ時刻。
r=state(1:3); v=state(4:6);
% 【軌道面】hは比角運動量。大きさはrとvに依存する。
h=cross(r,v);
z=-r/norm(r); y=-h/norm(h); x=cross(y,z);
% 【行列規約】各行が慣性系で表したLVLHのX/Y/Z軸。
C=[x';y';z'];
% 【基準角速度】円軌道では軌道角速度に対応する。
omegaI=h/dot(r,r);
end
