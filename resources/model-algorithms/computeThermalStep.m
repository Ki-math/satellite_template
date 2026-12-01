function nextTemperature=computeThermalStep(temperature,served,lossW,parameters)
%#codegen
% 負荷発熱と電源損失から集中温度を更新
%
% 入力:
% temperature 現在温度 [K]、served(7) 実給電 [W]、lossW 電源損失/余剰散逸 [W]
%
% 出力:
% nextTemperature 次周期の集中温度 [K]
%
% 処理の流れ:
% 発熱=f*sum(served)+lossW。放熱=G*(T-Tbackground)。差を熱容量で割り、Tsで陽Euler更新する。
%
% 状態:
% 温度は外側の遅延ブロックで保持する。
%
% 実装範囲・注意:
% 単一温度の線形近似。T^4放射、多節点、直接日射は含まない。
% Tが背景より低いと放熱項は負になり、背景からの加熱を表す。
% heat fractionはヒータを含む全給電枝に一律適用する。
%
% parameters の対応（要素: 名前 / 意味 / 単位）:
% 1: Ts / 更新周期 / s
% 2: heat capacity / 熱容量 / J/K
% 3: conductance / 有効放熱係数 / W/K
% 4: background / 背景平衡温度 / K
% 5: heat fraction / 給電が発熱となる割合 / 1
% parameters=[Ts s; heat capacity J/K; conductance W/K; background K; heat fraction].
    served=reshape(served,7,1);
    parameters=reshape(parameters,5,1);
    % 【発熱】負荷の発熱率と電源側の損失を合算する。
    heatW=parameters(5)*sum(served)+lossW;
    % 【熱流】温度差に比例する有効な熱伝達。
    rejectionW=parameters(3)*(temperature-parameters(4));
    % 【離散化】dT/dt=(発熱-放熱)/Cを1周期進める。
    nextTemperature=temperature+parameters(1)*(heatW-rejectionW)/parameters(2);
end
