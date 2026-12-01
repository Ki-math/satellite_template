classdef SpacecraftAlgorithms
%SPACECRAFTALGORITHMS Code-generation-compatible magnetic and attitude helpers.
methods (Static)
    function [directTorque,dipole]=magneticControl(torque,field,mode,parameters)
    %#codegen
        persistent previous derivative
        if isempty(previous), previous=field; derivative=zeros(3,1); end
        Ts=parameters(1); maximum=parameters(2); minimumField=parameters(3);
        alpha=exp(-Ts/max(parameters(5),Ts));
        derivative=alpha*derivative+(1-alpha)*(field-previous)/Ts;
        previous=field;
        directTorque=zeros(3,1); dipole=zeros(3,1);
        if mode==0
            directTorque=torque;
        elseif dot(field,field)>=minimumField^2
            if mode==1
                dipole=cross(field,torque)/dot(field,field);
            elseif mode==2
                dipole=-parameters(4)*derivative;
            end
            dipole=min(max(dipole,-maximum),maximum);
        end
    end

    function q=rotationQuaternion(rotation)
    %#codegen
        angle=norm(rotation);
        if angle<1e-12
            q=[1;rotation/2];
        else
            q=[cos(angle/2);sin(angle/2)*rotation/angle];
        end
        q=q/norm(q);
    end

    function valid=trackerHealth(rate,time,parameters)
    %#codegen
        inDropout=parameters(2)>=0 && time>=parameters(2) && time<parameters(3);
        valid=logical(parameters(4)) && norm(rate)<=parameters(1) && ~inDropout;
    end

    function [fresh,valid,age]=trackerTiming(available,time,parameters)
    %#codegen
        persistent lastAcquisition
        if isempty(lastAcquisition), lastAcquisition=-1; end
        Ts=parameters(1); period=round(parameters(2)/Ts); latency=round(parameters(3)/Ts);
        tick=round(time/Ts);
        valid=logical(available) && tick>=latency;
        fresh=valid && mod(tick-latency,period)==0;
        if fresh, lastAcquisition=time-parameters(3); end
        age=-1;
        if lastAcquisition>=0, age=max(0,time-lastAcquisition); end
    end

    function estimate=attitudeEstimate(measured,rate,fresh,parameters,initial)
    %#codegen
        persistent state
        first=false;
        if isempty(state)
            state=initial/norm(initial);
            first=true;
        end
        if fresh
            % Constant-rate compensation for the known measurement latency.
            state=SpacecraftAlgorithms.multiply(measured, ...
                SpacecraftAlgorithms.rotationQuaternion(rate*parameters(2)));
        elseif ~first
            state=SpacecraftAlgorithms.multiply(state, ...
                SpacecraftAlgorithms.rotationQuaternion(rate*parameters(1)));
        end
        state=state/max(norm(state),1e-12);
        estimate=state;
    end

    function q=multiply(a,b)
    %#codegen
        q=[a(1)*b(1)-dot(a(2:4),b(2:4)); ...
            a(1)*b(2:4)+b(1)*a(2:4)+cross(a(2:4),b(2:4))];
    end
end
end
