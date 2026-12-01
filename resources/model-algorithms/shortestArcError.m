function [errorVector,errorDeg]=shortestArcError(q)
%#codegen
% 最短回転の姿勢誤差ベクトルと角度
%
% 入力:
% q(4) 姿勢差の単位四元数。スカラー先頭。
%
% 出力:
% errorVector(3) 制御用誤差ベクトル、errorDeg 誤差角 [deg]
%
% 処理の流れ:
% q0<0ならq全体の符号を反転する。errorVector=-2*qV、角度=2*atan2(|qV|,|q0|)を度へ変換する。
%
% 状態:
% 状態保持なし。
%
% 実装範囲・注意:
% -2*qVは制御に使う表現で、有限角の厳密な回転ベクトルではない。単位四元数を入力する。
% Select the shortest rotation; q and -q describe the same attitude.
% 【最短回転】qと-qは同じ姿勢。q0を非負へそろえる。
if q(1)<0
    q=-q;
end
% 【制御誤差】小角では回転誤差に対応する-2*qVを返す。
errorVector=-2*q(2:4);
% 【角度】atan2は小角・180度近傍でも角度を取り出せる。
errorDeg=2*atan2(norm(q(2:4)),abs(q(1)))*180/pi;
end
