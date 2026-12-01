function valid=trackerValidity(rate,time,parameters)
%#codegen
% 星姿勢の取得可否判定
%
% 入力:
% rate(3) 機体角速度 [rad/s]、time 現在時刻 [s]
%
% 出力:
% valid 星姿勢を取得可能な条件が成立
%
% 処理の流れ:
% 欠測区間は開始を含み終了を含まない。enabled、角速度上限以下、欠測区間外の3条件をANDで判定する。
%
% 状態:
% 状態保持なし。
%
% 実装範囲・注意:
% 星画像、視野遮蔽、太陽迷光は扱わず、取得可否の簡略判定。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 1: maximum rate / 有効な角速度ノルム上限 / rad/s
% 2: dropout start / 指定欠測開始。負値で無効 / s
% 3: dropout end / 指定欠測終了 / s
% 4: enabled / 取得の有効化 / 0/1
% parameters=[maximum rate; dropout start; dropout end; enabled].
    % 【境界】start<=time<end。開始が負なら指定欠測を使わない。
    inDropout=parameters(2)>=0 && time>=parameters(2) && time<parameters(3);
    % 【全条件】レート上限は等号を含む。
    valid=logical(parameters(4)) && norm(rate)<=parameters(1) && ~inDropout;
end
