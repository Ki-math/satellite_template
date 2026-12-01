function [C,omegaI] = lvlhFrame(state)
%LVLHFRAME Mission-specific LVLH frame construction for standard transforms.
%#codegen
r=state(1:3); v=state(4:6);
h=cross(r,v);
z=-r/norm(r); y=-h/norm(h); x=cross(y,z);
C=[x';y';z'];
omegaI=h/dot(r,r);
end
