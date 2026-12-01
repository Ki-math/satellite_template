function [errorVector,errorDeg] = attitudeErrorVector(q)
%ATTITUDEERRORVECTOR Shortest-arc vector and angle from an error quaternion.
%#codegen
if q(1)<0
    q=-q;
end
errorVector=-2*q(2:4);
errorDeg=2*atan2(norm(q(2:4)),abs(q(1)))*180/pi;
end
