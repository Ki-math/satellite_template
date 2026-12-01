function [irradiance,eclipse]=computeIllumination(truth,time,parameters)
%#codegen
% 太陽方向・食・機体姿勢から入射照度を求める
%
% 入力:
% truth(13)=[r(3);v(3);q(4);omega(3)]、time [s]。使用するのはrとq。
%
% 出力:
% irradiance パネル入射照度 [W/m^2]、eclipse 0=日照/1=円筒影
%
% 処理の流れ:
% Julian epochと経過秒から日数を求め、低精度太陽方向を計算する。地球後方で円筒半径内なら食とする。姿勢で太陽方向を機体系へ回し、パネル法線との正の内積を照度へ反映する。
%
% 状態:
% 状態保持なし。
%
% 実装範囲・注意:
% 平均赤道系による低精度方向、球形地球の円筒影。半影・反射光・距離による照度変化はない。
% 面積×効率を掛けてから割る演算順を維持する。実PV電力は別の電気回路で求める。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 1: epoch / Julian日付の初期時刻 / day
% 2: Earth radius / 球形影の半径 / m
% 3: solar flux / 正対時照度 / W/m^2
% 4: panel area / 等価電力換算に使う面積 / m^2
% 5: efficiency / 等価電力換算に使う効率 / 1
% 6:8: panel normal / 機体系単位法線 / 1
% 9: array scale / 照度の有効化/劣化係数 / 1
% parameters=[Julian epoch; Earth radius m; irradiance W/m^2; area m^2;
% efficiency; body panel normal (3); array availability scale].
    truth=reshape(truth,13,1);
    parameters=reshape(parameters,9,1);
    % Low-precision geocentric Sun direction in mean equatorial axes.
    % Adequate for the template's cylindrical Earth shadow; not a
    % precision ICRF ephemeris, penumbra, albedo, or lunar-shadow model.
    % 【時刻】秒を86400で日へ換算し、J2000からの日数を求める。
    days = parameters(1) + time/86400 - 2451545;
    anomaly = (357.529 + 0.98560028*days)*pi/180;
    longitude = (280.459 + 0.98564736*days + ...
        1.915*sin(anomaly) + 0.020*sin(2*anomaly))*pi/180;
    obliquity = (23.439 - 0.00000036*days)*pi/180;
    % 【太陽方向】黄経と黄道傾斜から平均赤道系の単位ベクトルへ。
    sun = [cos(longitude);cos(obliquity)*sin(longitude); ...
        sin(obliquity)*sin(longitude)];
    % 【食幾何】along<0が地球後方、transverseが影軸からの距離。
    along = dot(truth(1:3),sun);
    transverse = truth(1:3) - along*sun;
    % 【境界】半径と等しい点は、この厳密不等号では食に含めない。
    eclipse = double(along < 0 && dot(transverse,transverse) < parameters(2)^2);
    % 【座標変換】スカラー先頭qを正規化し、慣性系→機体系行列へ。
    q = truth(7:10)/max(norm(truth(7:10)),eps);
    w=q(1); x=q(2); y=q(3); z=q(4);
    cBI = [w*w+x*x-y*y-z*z, 2*(x*y+w*z), 2*(x*z-w*y); ...
        2*(x*y-w*z), w*w-x*x+y*y-z*z, 2*(y*z+w*x); ...
        2*(x*z+w*y), 2*(y*z-w*x), w*w-x*x-y*y+z*z];
    % 【入射】背面の負の内積を0へ制限する。
    incidence = max(0,dot(parameters(6:8),cBI*sun));
    availableW = parameters(3)*parameters(4)*parameters(5)*parameters(9)*incidence*(1-eclipse);
% 【出力】等価電力を面積・効率で戻し、回路へ照度を渡す。
irradiance=availableW/(parameters(4)*parameters(5));
end
