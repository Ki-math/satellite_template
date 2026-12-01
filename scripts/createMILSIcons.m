function createMILSIcons(kinds)
%CREATEMILSICONS Draw the five engineering illustrations used by the MILS masks.
% Raster assets are derived from these vector drawing commands, with no
% third-party artwork or runtime figure dependency.
root=fileparts(fileparts(mfilename('fullpath')));
if nargin==0
    kinds=["orbit","gnc","spacecraft","sensors","visualization"];
end
navy=[0.10 0.20 0.32]; teal=[0.06 0.48 0.56]; gold=[0.91 0.66 0.20];
blue=[0.20 0.43 0.68]; pale=[0.76 0.88 0.95];
for kind=kinds
    switch kind
        case "orbit", wh=[105 50]; bg=[0.94 0.91 0.98];
        case "gnc", wh=[205 106]; bg=[0.90 0.97 0.90];
        case "spacecraft", wh=[195 60]; bg=[0.88 0.93 1];
        case "sensors", wh=[115 50]; bg=[0.90 0.97 0.90];
        otherwise, wh=[105 130]; bg=[0.96 0.97 0.98];
    end
    fig=figure('Visible','off','Color',bg,'Position',[50 50 4*wh]);
    cleanup=onCleanup(@()close(fig));
    ax=axes('Parent',fig,'Position',[0 0 1 1],'XLim',[0 wh(1)], ...
        'YLim',[0 wh(2)],'Visible','off','DataAspectRatio',[1 1 1]);
    hold(ax,'on');
    % A background rectangle fixes the exported extent, including margins.
    patch([0 wh(1) wh(1) 0],[0 0 wh(2) wh(2)],bg,'EdgeColor','none');
    switch kind
        case "orbit"
            disk(25,26,11,pale,navy);
            curve(25+7*cos(linspace(0,2*pi,100)),26+11*sin(linspace(0,2*pi,100)),teal,0.7);
            curve([14 36],[26 26],teal,0.7);
            angle=linspace(0,2*pi,150);
            curve(25+19*cos(angle),26+8*sin(angle),blue,1.1);
            disk(41,30,2.8,gold,navy);
            label(75,30,'Kepler',9,navy);
            label(75,18,'orbit',9,navy);
        case "gnc"
            curvedArrow([102;64],[39;0],[0;28],teal,1.8,6,3);
            box(83,49,38,29,navy,navy);
            box(88,54,28,19,[0.96 0.99 0.98],teal);
            for x=89:8:113
                curve([x x],[78 84],gold,1.5);
                curve([x x],[43 49],gold,1.5);
            end
            for y=55:8:71
                curve([77 83],[y y],gold,1.5);
                curve([121 127],[y y],gold,1.5);
            end
            label(102,63,'G N C',5,navy);
            label(102,22,'GNC  |  0.1 s',11,navy);
        case "spacecraft"
            dynamicsDiagram;
            label(140,37,'Spacecraft',10,navy);
            label(140,23,'dynamics',10,navy);
        case "sensors"
            box(14,10,24,20,navy,navy);
            box(18,14,16,12,[0.97 0.99 0.97],teal);
            curve([26 26],[30 36],navy,1.2);
            angle=linspace(pi/5,4*pi/5,50);
            curve(26+9*cos(angle),31+8*sin(angle),teal,1.2);
            curve(26+14*cos(angle),31+12*sin(angle),teal,1);
            curve([21 24 27 30 33],[20 20 24 17 20],gold,1.1);
            label(78,29,'Sensors',9,navy);
            label(78,16,'GPS / gyro / star',5.5,navy);
        otherwise
            disk(52,83,26,pale,navy);
            angle=linspace(0,2*pi,150);
            curve(52+15*cos(angle),83+26*sin(angle),teal,0.9);
            curve(52+26*cos(angle),83+10*sin(angle),teal,0.9);
            curve([26 78],[83 83],teal,0.9);
            curve(52+36*cos(angle),83+17*sin(angle),blue,1.2);
            satellite(82,93,0.23,navy,blue,gold);
            label(52,43,'Orbit & attitude',7.7,navy);
            label(52,28,'satelliteScenario',7.5,teal);
            disk(52,13,5.5,teal,teal);
            shape([50 50 55],[10 16 13],[1 1 1],[1 1 1]);
    end
    xlim(ax,[0 wh(1)]);
    ylim(ax,[0 wh(2)]);
    set(fig,'PaperPositionMode','auto');
    print(fig,fullfile(root,'data',"mils_icon_"+kind+".png"),'-dpng','-r144');
    clear cleanup
end
end

function satellite(x,y,s,navy,blue,gold)
% One shared orthogonal basis for BOTH panels: no independent perspective.
u=[cosd(20);sind(20)];
v=[-sind(20);cosd(20)];
origin=[x;y];
ends=origin+s*u*[-29 29];
curve(ends(1,:),ends(2,:),navy,1.4);
for side=[-1 1]
    center=origin+s*side*20*u;
    points=center+s*(u*[-9 9 9 -9]+v*[-7 -7 7 7]);
    shape(points(1,:),points(2,:),blue,navy);
    for along=[-3 3]
        grid=center+s*(along*u+v*[-7 7]);
        curve(grid(1,:),grid(2,:),[0.65 0.81 0.97],0.6);
    end
end
points=origin+s*(u*[-7 7 7 -7]+v*[-9 -9 9 9]);
shape(points(1,:),points(2,:),gold,navy);
end

function dynamicsDiagram()
% Earth/orbit/body-axis schematic, following the user's reference image.
orbit=[0.65 0.68 0.71]; land=[0.59 0.62 0.65]; dark=[0.18 0.21 0.24];
angle=linspace(0,2*pi,200);
R=[cosd(25) -sind(25);sind(25) cosd(25)];
path=[48;29]+R*[43*cos(angle);10*sin(angle)];
curve(path(1,:),path(2,:),orbit,1.15);
disk(62,35,17,[0.92 0.94 0.95],orbit);
% Simplified continental silhouettes; geographic detail is decorative.
shape(62+[-12 -9 -4 -2 1 0 3 1 -3 -5 -7 -9], ...
    35+[8 11 10 12 10 6 4 1 0 3 3 6],land,land);
shape(62+[-2 2 6 7 4 3 0 -1 1], ...
    35+[0 -1 -3 -5 -8 -12 -14 -9 -5],land,land);
front=linspace(pi,2*pi,100);
path=[48;29]+R*[43*cos(front);10*sin(front)];
curve(path(1,:),path(2,:),orbit,1.15);
origin=[23;20]; u=[-0.45;0.893028554974588]; v=[u(2);-u(1)];
rail=origin+u*[-15 15];
curve(rail(1,:),rail(2,:),land,1.6);
for side=[-1 1]
    center=origin+side*11*u;
    panel=center+u*[-4 4 4 -4]+v*[-2.7 -2.7 2.7 2.7];
    shape(panel(1,:),panel(2,:),[0.69 0.72 0.75],land);
end
upperAxis=[28;42];
lowerAxis=[41;8];
arrow(origin,upperAxis,dark);
arrow(origin,[45;29],dark);
arrow(origin,lowerAxis,dark);
disk(origin(1),origin(2),3,[0.94 0.95 0.96],land);
disk(origin(1),origin(2),1.3,dark,dark);
% Each rotation glyph is centered ON its axis. Its wide direction is
% perpendicular to the shaft, and its arrowhead follows the ellipse tangent.
rotationMarker(origin,upperAxis,0.55,land);
rotationMarker(origin,lowerAxis,0.60,land);
end

function rotationMarker(origin,axisTip,fraction,color)
direction=axisTip-origin;
direction=direction/norm(direction);
normal=[-direction(2);direction(1)];
center=origin+fraction*(axisTip-origin);
curvedArrow(center,3.5*normal,1.5*direction,color,0.75,1.7,0.75);
end

function curvedArrow(center,major,minor,color,width,headLength,headHalfWidth)
theta=linspace(0.35,2*pi-0.35,150);
points=center+major*cos(theta)+minor*sin(theta);
tip=points(:,end);
tangent=-major*sin(theta(end))+minor*cos(theta(end));
tangent=tangent/norm(tangent);
normal=[-tangent(2);tangent(1)];
base=tip-headLength*tangent;
% Stop the thick stroke inside the head so its cap cannot protrude past it.
shaftEnd=find(vecnorm(points-tip,2,1)>=0.55*headLength,1,'last');
curve(points(1,1:shaftEnd),points(2,1:shaftEnd),color,width);
head=[tip base+headHalfWidth*normal base-headHalfWidth*normal];
shape(head(1,:),head(2,:),color,color);
end

function arrow(start,finish,color)
d=finish-start; d=d/norm(d); n=[-d(2);d(1)];
base=finish-4*d;
curve([start(1) base(1)],[start(2) base(2)],color,1.4);
head=[finish base+1.8*n base-1.8*n];
shape(head(1,:),head(2,:),color,color);
end

function disk(x,y,r,fill,edge)
a=linspace(0,2*pi,120);
shape(x+r*cos(a),y+r*sin(a),fill,edge);
end

function box(x,y,w,h,fill,edge)
shape([x x+w x+w x],[y y y+h y+h],fill,edge);
end

function shape(x,y,fill,edge)
patch(x,y,fill,'EdgeColor',edge,'LineWidth',3);
end

function curve(x,y,color,width)
plot(x,y,'Color',color,'LineWidth',4*width);
end

function label(x,y,value,size,color)
text(x,y,value,'FontName','Arial','FontSize',4*size,'Color',color, ...
    'HorizontalAlignment','center','VerticalAlignment','middle','Interpreter','none');
end
