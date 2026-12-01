function next = orbitStateTransition(state,parameters)
%ORBITSTATETRANSITION RK4 two-body prediction for the library EKF block.
%#codegen
Ts=parameters(1);
mu=parameters(2);
r=state(1:3);
k1=[state(4:6);-mu*r/(norm(r)^3)];
stage2=state+Ts*k1/2;
r=stage2(1:3);
k2=[stage2(4:6);-mu*r/(norm(r)^3)];
stage3=state+Ts*k2/2;
r=stage3(1:3);
k3=[stage3(4:6);-mu*r/(norm(r)^3)];
stage4=state+Ts*k3;
r=stage4(1:3);
k4=[stage4(4:6);-mu*r/(norm(r)^3)];
next = state+Ts*(k1+2*k2+2*k3+k4)/6;
end
