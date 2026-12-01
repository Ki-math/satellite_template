function residual = verifyUnloadingMomentum(out)
%VERIFYUNLOADINGMOMENTUM Check logged rotor momentum against delivered torque.
% This checks the connected model, including state timing and saturation.
hSignal=out.logsout.get('wheelMomentum').Values;
tauSignal=out.logsout.get('wheelReactionTorque').Values;
assert(isequal(hSignal.Time,tauSignal.Time), ...
    'Satellite:WheelTiming','Momentum and reaction torque epochs differ.');
h=MILSWorkflow.timeRows(hSignal);
tau=MILSWorkflow.timeRows(tauSignal);
balance=diff(h)+diff(hSignal.Time).*tau(1:end-1,:);
residual=max(abs(balance),[],'all');
assert(residual<1e-12,'Satellite:MomentumBalance', ...
    'Logged rotor momentum and delivered reaction torque do not balance.');
end
