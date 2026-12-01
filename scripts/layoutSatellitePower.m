function layoutSatellitePower()
%LAYOUTSATELLITEPOWER Space power modules, labels and feedback lanes.
% Position/mask-display changes only; algorithms and signal endpoints stay.
power=Simulink.ID.getFullName('SatelliteMILS:329');
layoutSimscapePowerNetwork(Simulink.ID.getFullName('SatelliteMILS:395'));
positions={
    'TruthState',[30 98 60 112];
    'TruthSampling',[125 90 165 120];
    'Time',[30 175 50 195];
    'TimeSampling',[125 170 165 200];
    'ActuatorFeedback',[30 338 60 352];
    'FeedbackDelay',[125 325 165 360];
    'Illumination',[265 65 535 220];
    'BusLoads',[265 300 535 470];
    'PCDU',[760 310 1060 500];
    'ElectricalNetwork',[1240 250 1550 470];
    'ElectricalTelemetry',[1740 260 2070 650];
    'ThermalState',[265 675 535 810];
    'ActuatorPowerScale',[1140 595 1170 609];
    'Log_eclipse',[620 165 640 185];
    'Log_busMode',[1130 520 1150 540];
    'Log_actuatorPowerScale',[1130 565 1150 585];
    'Log_busTemperatureK',[610 750 630 770];
    'TelemetryChannels',[2260 65 2265 395]
};
for k=1:size(positions,1)
    set_param(resolve(power,positions{k,1}),'Position',positions{k,2});
end
for name={'Illumination','BusLoads','PCDU','ElectricalNetwork','ElectricalTelemetry','ThermalState'}
    scope=resolve(power,name{1});
    mask=Simulink.Mask.get(scope);
    if isempty(mask), mask=Simulink.Mask.create(scope); end
    display=sprintf('disp(''%s'');\n',name{1});
    for type={'Inport','Outport'}
        ports=find_system(scope,'SearchDepth',1,'BlockType',type{1});
        if strcmp(type{1},'Inport'), label='input'; else, label='output'; end
        for k=1:numel(ports)
            display=[display sprintf('port_label(''%s'',%s,''%s'');\n', ...
                label,get_param(ports{k},'Port'),get_param(ports{k},'Name'))]; %#ok<AGROW>
        end
    end
    mask.Display=display;
end
channels={'batterySOC','batteryPowerW','busPowerW','unservedPowerW','curtailedPowerW','powerBalanceResidualW'};
for k=1:numel(channels)
    set_param(resolve(power,['Log_' channels{k}]),'Position',[2410 55+(k-1)*65 2430 75+(k-1)*65]);
end
direct={'branchPowerW','solarPowerW','capacitorPowerW','busKCLResidualA','batteryCurrentA','busVoltageV'};
for k=1:numel(direct)
    set_param(resolve(power,['Log_' direct{k}]),'Position',[2220 500+(k-1)*60 2240 520+(k-1)*60]);
end
lines=find_system(power,'SearchDepth',1,'FindAll','on','Type','line');
Simulink.BlockDiagram.routeLine(lines);
% Route the long measurement return along the outside of the module row.
controller=get_param(resolve(power,'PCDU'),'PortHandles');
returnLine=get_param(controller.Inport(2),'Line');
points=get_param(returnLine,'Points');
start=points(1,:); finish=points(end,:);
if start(1)>1100
    set_param(returnLine,'Points',[start;start(1) 880;700 880;700 finish(2);finish]);
end
notes=find_system(power,'SearchDepth',1,'FindAll','on','Type','annotation');
for k=1:numel(notes)
    note=get_param(notes(k),'Object');
    if strcmp(note.Tag,'SatelliteFunctionalRequirements'), note.Position=[25 980]; end
end
dynamics=Simulink.ID.getFullName('SatelliteMILS:140');
set_param(Simulink.ID.getFullName('SatelliteMILS:141'),'Position',[20 190 50 204]);
set_param(Simulink.ID.getFullName('SatelliteMILS:30'),'Position',[190 110 450 315]);
set_param(Simulink.ID.getFullName('SatelliteMILS:20'),'Position',[680 150 930 255]);
set_param(Simulink.ID.getFullName('SatelliteMILS:249'),'Position',[1110 155 1115 260]);
set_param(Simulink.ID.getFullName('SatelliteMILS:250'),'Position',[1190 158 1210 178]);
set_param(Simulink.ID.getFullName('SatelliteMILS:146'),'Position',[690 380 950 510]);
set_param(Simulink.ID.getFullName('SatelliteMILS:142'),'Position',[1150 85 1180 99]);
set_param(power,'Position',[175 545 455 720]);
mask=Simulink.Mask.get(power);
if isempty(mask), mask=Simulink.Mask.create(power); end
mask.Display=sprintf(['disp(''Simscape power system'');\n' ...
    'port_label(''input'',1,''TruthState'');\n' ...
    'port_label(''input'',2,''ActuatorFeedback'');\n' ...
    'port_label(''output'',1,''ActuatorPowerScale'');']);
actuator=Simulink.ID.getFullName('SatelliteMILS:30');
mask=Simulink.Mask.get(actuator);
display=mask.Display;
marker='% SatellitePowerLayoutPorts';
index=strfind(display,marker);
if ~isempty(index), display=display(1:index(1)-1); end
display=[display newline marker newline];
for type={'Inport','Outport'}
    ports=find_system(actuator,'SearchDepth',1,'BlockType',type{1});
    if strcmp(type{1},'Inport'), label='input'; else, label='output'; end
    for k=1:numel(ports)
        display=[display sprintf('port_label(''%s'',%s,''%s'');\n', ...
            label,get_param(ports{k},'Port'),get_param(ports{k},'Name'))]; %#ok<AGROW>
    end
end
mask.Display=display;
% Remove only disconnected leaf remnants, preserving shared valid branches.
while true
    lines=find_system(dynamics,'SearchDepth',1,'FindAll','on','Type','line');
    dangling=[];
    for k=1:numel(lines)
        if isempty(get_param(lines(k),'LineChildren')) && ...
                all(get_param(lines(k),'DstPortHandle')<0)
            dangling=lines(k); break;
        end
    end
    if isempty(dangling), break; end
    delete_line(dangling);
end
lines=find_system(dynamics,'SearchDepth',1,'FindAll','on','Type','line');
Simulink.BlockDiagram.routeLine(lines);
notes=find_system(dynamics,'SearchDepth',1,'FindAll','on','Type','annotation');
for k=1:numel(notes)
    note=get_param(notes(k),'Object');
    if strcmp(note.Tag,'SatelliteFunctionalRequirements'), note.Position=[25 820]; end
end
end

function path=resolve(scope,name)
blocks=find_system(scope,'SearchDepth',1,'Name',name);
assert(isscalar(blocks),'Satellite:PowerLayout','Missing/ambiguous block %s.',name);
path=Simulink.ID.getFullName(Simulink.ID.getSID(blocks{1}));
end
