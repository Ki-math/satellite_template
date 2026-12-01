classdef WheelAlgorithms
%WHEELALGORITHMS Orthogonal reaction wheels and magnetic momentum unloading.
% h is rotor angular momentum in body axes [N m s]. Positive reaction torque
% on the spacecraft reduces rotor momentum: dh/dt = -reactionTorque.
methods (Static)
    function [reaction,dipole,active] = control(torque,field,mode,parameters,h,rate,magneticTorque)
    %#codegen
        persistent unloading
        if isempty(unloading), unloading=false; end
        [reaction,dipole]=SpacecraftAlgorithms.magneticControl(torque,field,mode,parameters(1:5));
        active=false;
        if mode==3
            error=h-parameters(9:11);
            if norm(error)>=parameters(7), unloading=true;
            elseif norm(error)<=parameters(8), unloading=false;
            end
            active=unloading;
            if unloading && dot(field,field)>=parameters(3)^2
                desired=-parameters(6)*error;
                dipole=cross(field,desired)/dot(field,field);
                % Uniform scaling preserves the unloading direction.
                scale=max(1,max(abs(dipole))/max(parameters(2),eps));
                dipole=dipole/scale;
                if parameters(2)==0, dipole=zeros(3,1); end
            end
            % Cancel actual coil torque, including its lag, while unloading.
            reaction=torque-magneticTorque+cross(rate,h);
        else
            unloading=false;
        end
    end

    function [nextH,reaction,rpm,saturated] = step(command,h,parameters)
    %#codegen
    % Exact constant-torque momentum increment over one plant sample.
    % Limit torque BEFORE integration; never discard stored momentum.
        dt=parameters(1); hmax=parameters(2); tmax=parameters(3);
        if parameters(5)~=3
            nextH=zeros(3,1); reaction=command;
            rpm=zeros(3,1); saturated=false(3,1);
            return
        end
        reaction=min(max(command,-tmax),tmax);
        lower=(h-hmax)/dt; upper=(h+hmax)/dt;
        reaction=min(max(reaction,lower),upper);
        nextH=h-dt*reaction;
        rpm=h/parameters(4)*60/(2*pi);
        saturated=abs(command-reaction)>1e-12 | abs(h)>=hmax-1e-10;
    end
end
end
