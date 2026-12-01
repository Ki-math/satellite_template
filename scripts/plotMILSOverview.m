function fig=plotMILSOverview(out)
%PLOTMILSOVERVIEW Earth-context orbit and readable attitude/control results.
% Uses recorded results only. The grey full orbit is an initial-state
% two-body shape for context, not additional simulated ephemeris.
cfg=MILSWorkflow.configuration(out);
truth=out.logsout.get('truth').Values;
reference=out.logsout.get('referenceOrbit').Values;
state=MILSWorkflow.timeRows(truth);
ref=MILSWorkflow.timeRows(reference);
position=state(:,1:3)/1000;
refPosition=ref(:,1:3)/1000;
radius=cfg.earthRadius/1000;
elapsed=truth.Time(end)-truth.Time(1);
altitude=vecnorm(position,2,2)-radius;
fig=figure('Name','衛星MILS：地球・軌道と制御結果', ...
    'Color','w','Position',[60 60 1350 880]);
layout=tiledlayout(fig,3,2,'TileSpacing','compact','Padding','compact');
ax=nexttile(layout,1,[3 1]);
hold(ax,'on');
% Land/ocean texture is MATLAB's shipped global topography. Rotate with the
% epoch GMST; geography is context at the first sample, not a terrain model.
texture=load('topo.mat','topo');
height=double(texture.topo);
land=height>=0;
depth=min(1,max(0,-height/9000));
elevation=min(1,max(0,height/6500));
rgb=zeros([size(height) 3]);
rgb(:,:,1)=0.10-0.04*depth;
rgb(:,:,2)=0.43-0.15*depth;
rgb(:,:,3)=0.70-0.16*depth;
landColors={0.25+0.58*elevation,0.56+0.28*elevation,0.23+0.60*elevation};
for color=1:3
    plane=rgb(:,:,color);
    plane(land)=landColors{color}(land);
    rgb(:,:,color)=plane;
end
[x,y,z]=sphere(100);
jd=cfg.epochJulianDate+truth.Time(1)/86400;
centuries=(jd-2451545)/36525;
angle=deg2rad(mod(280.46061837+360.98564736629*(jd-2451545)+ ...
    0.000387933*centuries^2-centuries^3/38710000,360));
earthX=radius*(cos(angle)*x-sin(angle)*y);
earthY=radius*(sin(angle)*x+cos(angle)*y);
surf(ax,earthX,earthY,radius*z,'CData',rgb, ...
    'FaceColor','texturemap','EdgeColor','none','FaceLighting','gouraud', ...
    'AmbientStrength',0.8,'DiffuseStrength',0.25,'SpecularStrength',0.02, ...
    'HandleVisibility','off');
% Draw only the geometric initial elliptic orbit as a grey reference.
r=ref(1,1:3)'; v=ref(1,4:6)';
h=cross(r,v); normal=h/norm(h);
eccentricity=cross(v,h)/cfg.mu-r/norm(r);
e=norm(eccentricity);
context=[];
if e<1 && norm(h)>0
    if e>1e-6, pAxis=eccentricity/e; else, pAxis=r/norm(r); end
    qAxis=cross(normal,pAxis);
    anomaly=linspace(0,2*pi,721);
    orbitRadius=dot(h,h)/cfg.mu./(1+e*cos(anomaly));
    ring=(pAxis*(orbitRadius.*cos(anomaly))+qAxis*(orbitRadius.*sin(anomaly)))/1000;
    context=plot3(ax,ring(1,:),ring(2,:),ring(3,:), ...
        'Color',[0.65 0.69 0.74],'LineStyle',':','LineWidth',1.2, ...
        'DisplayName','初期軌道の1周形状（参考）');
end
refLine=plot3(ax,refPosition(:,1),refPosition(:,2),refPosition(:,3), ...
    '--','Color',[0.95 0.42 0.10],'LineWidth',2,'DisplayName','基準軌道（実軌道とほぼ重なる）');
actual=plot3(ax,position(:,1),position(:,2),position(:,3), ...
    'Color',[0.05 0.35 0.90],'LineWidth',3.5,'DisplayName','実際の計算軌道');
start=scatter3(ax,position(1,1),position(1,2),position(1,3),65, ...
    [0.05 0.65 0.32],'filled','MarkerEdgeColor','w','DisplayName','開始');
finish=scatter3(ax,position(end,1),position(end,2),position(end,3),65, ...
    [0.80 0.15 0.50],'filled','MarkerEdgeColor','w','DisplayName','終了');
surfacePoint=position(1,:)/norm(position(1,:))*radius;
plot3(ax,[surfacePoint(1) position(1,1)],[surfacePoint(2) position(1,2)], ...
    [surfacePoint(3) position(1,3)],'k-','LineWidth',1.5,'HandleVisibility','off');
text(ax,position(1,1)*1.10,position(1,2)*1.10,position(1,3)*1.10, ...
    sprintf('開始 %.0f s',truth.Time(1)),'Color',[0.02 0.45 0.20],'FontWeight','bold');
text(ax,position(end,1)*1.10,position(end,2)*1.10,position(end,3)*1.10, ...
    sprintf('終了 %.0f s',truth.Time(end)),'Color',[0.65 0.08 0.40],'FontWeight','bold');
limit=max([radius;vecnorm(position,2,2);vecnorm(refPosition,2,2)])*1.22;
axis(ax,'equal'); pbaspect(ax,[1 1 1]);
xlim(ax,[-limit limit]); ylim(ax,[-limit limit]); zlim(ax,[-limit limit]);
axis(ax,'off');
xlabel(ax,'地心慣性系 X [km]'); ylabel(ax,'Y [km]'); zlabel(ax,'Z [km]');
title(ax,{'地球と衛星軌道',sprintf('計算区間 %.0f s ／ 高度 %.0f〜%.0f km', ...
    elapsed,min(altitude),max(altitude))});
camera=normal;
campos(ax,(camera/norm(camera)*limit*3.8)');
camtarget(ax,[0 0 0]); camup(ax,[0 0 1]);
camproj(ax,'orthographic');
camzoom(ax,0.85);
camlight(ax,'headlight');
legend(ax,[context refLine actual start finish],'Location','southoutside','NumColumns',1);
set(ax,'FontSize',11);
nexttile(layout,2);
error=out.logsout.get('pointingError').Values;
semilogy(error.Time,max(MILSWorkflow.timeRows(error),1e-6),'LineWidth',1.3);
grid on; xlabel('経過時間 [s]'); ylabel('姿勢誤差 [deg]');
title('目標姿勢への収束'); set(gca,'FontSize',11);
nexttile(layout,4);
torque=out.logsout.get('torque').Values;
plot(torque.Time,MILSWorkflow.timeRows(torque),'LineWidth',1.1);
grid on; xlabel('経過時間 [s]'); ylabel('機体系トルク指令 [N m]');
title('姿勢制御の3軸駆動指令'); legend('X軸','Y軸','Z軸','Location','northeast');
set(gca,'FontSize',11);
nexttile(layout,6);
nav=out.logsout.get('navigation').Values;
navigation=MILSWorkflow.timeRows(nav);
sampleTime=out.logsout.get('measurement').Values.Time;
truePosition=interp1(truth.Time,state(:,1:3),sampleTime);
estimatedPosition=interp1(nav.Time,navigation(:,1:3),sampleTime);
referenceAtTruth=interp1(reference.Time,ref(:,1:3),truth.Time);
referenceDifference=vecnorm(state(:,1:3)-referenceAtTruth,2,2);
plot(sampleTime,estimatedPosition-truePosition,'LineWidth',1.1);
grid on; xlabel('経過時間 [s]'); ylabel('位置推定誤差 [m]');
title({'GNSS測定を用いた軌道位置推定', ...
    sprintf('実軌道と基準の位置差：最大 %.1f m',max(referenceDifference))});
legend('X成分','Y成分','Z成分','Location','northeast'); set(gca,'FontSize',11);
title(layout,'衛星MILS：地球との位置関係と制御結果','FontWeight','bold','FontSize',14);
end
