function layoutSimscapePowerNetwork(network)
%LAYOUTSIMSCAPEPOWERNETWORK Organize electrical paths and measurement lanes.
% Layout grouping preserves block SIDs. Conserving ports remain wired.
% Only converted Simulink measurements use local, explicitly named tags.
solar={'IrradiancePS','SolarArray','PVCurrentSensor','PVVoltageSensor', ...
    'ConverterInputClamp','PVVoltagePS','PVPower','PositivePVPower', ...
    'PVPowerMeasured','ConverterEfficiency','ConverterFractionPS', ...
    'ConverterPower','ConverterCurrentDemand','BusConverter', ...
    'ConverterCurrentSensor','ConverterCurrent'};
energy={'Battery','BatteryCurrentSensor','BatteryCurrent','NativeCharge', ...
    'NativeSOC','BusVoltageSensor','BusVoltage','VoltageForDrivers', ...
    'BusCapacitor','CapacitorCurrentSensor','CapacitorCurrent', ...
    'BatteryCurrentSquared','BatteryOhmicLoss','BatteryLoss', ...
    'ElectricalReference','LocalSolver'};
branches={'CDH','ADCS','TTC','Thermal','Structure','Propulsion','Payload'};
loads={'BranchCommands'};
for k=1:numel(branches)
    for suffix={'PowerPS','CurrentDemand','Load','CurrentSensor','Current'}
        loads{end+1}=[branches{k} suffix{1}]; %#ok<AGROW>
    end
end
groups={'SolarPower',solar;'EnergyStorage',energy;'BranchLoads',loads};
for k=1:size(groups,1)
    if isempty(find_system(network,'SearchDepth',1,'Name',groups{k,1}))
        handles=cellfun(@(n)get_param(resolve(network,n),'Handle'),groups{k,2});
        Simulink.BlockDiagram.createSubsystem(handles,'Name',groups{k,1});
    end
end
channels={'PVPower_W','BusVoltage_V','BatteryCurrent_A','SOC', ...
    'CDHCurrent_A','ADCSCurrent_A','TTCCurrent_A','ThermalCurrent_A', ...
    'StructureCurrent_A','PropulsionCurrent_A','PayloadCurrent_A', ...
    'ConverterCurrent_A','CapacitorCurrent_A','BatteryLoss_W'};
mux=resolve(network,'MeasurementVector');
muxPorts=get_param(mux,'PortHandles');
for k=1:size(groups,1)
    scope=resolve(network,groups{k,1});
    ports=get_param(scope,'PortHandles');
    ins=find_system(scope,'SearchDepth',1,'BlockType','Inport');
    for j=1:numel(ins)
        index=str2double(get_param(ins{j},'Port'));
        line=get_param(ports.Inport(index),'Line');
        source=get_param(line,'SrcBlockHandle');
        set_param(ins{j},'Name',get_param(source,'Name'));
    end
    outs=find_system(scope,'SearchDepth',1,'BlockType','Outport');
    for j=1:numel(outs)
        index=str2double(get_param(outs{j},'Port'));
        line=get_param(ports.Outport(index),'Line');
        destination=get_param(line,'DstPortHandle');
        existingFrom=get_param(get_param(destination,'Parent'),'BlockType');
        if strcmp(existingFrom,'Goto'), continue; end
        channel=find(muxPorts.Inport==destination,1);
        assert(~isempty(channel),'Satellite:Layout','Unexpected measurement destination.');
        name=channels{channel};
        set_param(outs{j},'Name',name);
        delete_line(line);
        tag=name;
        add_block('simulink/Signal Routing/Goto',[network '/To_' name], ...
            'GotoTag',tag,'TagVisibility','local');
        add_block('simulink/Signal Routing/From',[network '/Read_' name],'GotoTag',tag);
        target=get_param(resolve(network,['To_' name]),'PortHandles');
        add_line(network,ports.Outport(index),target.Inport,'autorouting','on');
        source=get_param(resolve(network,['Read_' name]),'PortHandles');
        add_line(network,source.Outport,muxPorts.Inport(channel),'autorouting','on');
    end
end
% Keep physical boundary identities; align conserving/PS ports on one side.
for k=1:size(groups,1)
    scope=resolve(network,groups{k,1});
    physical=find_system(scope,'SearchDepth',1,'BlockType','PMIOPort');
    if strcmp(groups{k,1},'SolarPower'), side='Right'; else, side='Left'; end
    for j=1:numel(physical), set_param(physical{j},'Side',side); end
end
for k=1:size(groups,1)
    scope=resolve(network,groups{k,1});
    Simulink.BlockDiagram.arrangeSystem(scope);
end
% One row per load. Drivers sit above the electrical sensor/load path.
scope=resolve(network,'BranchLoads');
for k=1:numel(branches)
    y=100+(k-1)*160;
    place(scope,[branches{k} 'PowerPS'],[190 y-50 220 y-20]);
    place(scope,[branches{k} 'CurrentDemand'],[380 y-50 415 y-15]);
    place(scope,[branches{k} 'CurrentSensor'],[520 y+15 570 y+55]);
    place(scope,[branches{k} 'Load'],[700 y+15 750 y+55]);
    place(scope,[branches{k} 'Current'],[870 y+15 900 y+45]);
    out=find_system(scope,'SearchDepth',1,'BlockType','Outport','Port',num2str(k));
    set_param(out{1},'Position',[1040 y+18 1070 y+32]);
end
place(scope,'BranchCommands',[95 90 100 1060]);
physical=find_system(scope,'SearchDepth',1,'BlockType','PMIOPort');
for k=1:numel(physical)
    port=str2double(get_param(physical{k},'Port'));
    if port==3, xy=[300 5 330 21]; else, xy=[470+port*90 5 500+port*90 21]; end
    set_param(physical{k},'Position',xy);
end
in=find_system(scope,'SearchDepth',1,'BlockType','Inport');
set_param(in{1},'Position',[20 40 50 54]);
place(resolve(network,'EnergyStorage'),'NativeSOC',[650 50 750 85]);
% Outer view: power paths between three groups; readings in a right lane.
place(network,'SolarPower',[150 50 490 340]);
place(network,'EnergyStorage',[480 440 820 800]);
set_param(resolve(network,'EnergyStorage'),'Orientation','left');
place(network,'BranchLoads',[1100 440 1440 840]);
place(network,'Irradiance',[25 68 55 82]);
place(network,'ConverterFraction',[25 153 55 167]);
place(network,'PVVoltageCommand',[25 238 55 252]);
place(network,'BranchPowerCommand',[1000 375 1030 389]);
place(network,'MeasurementVector',[2020 60 2025 620]);
place(network,'Measurements',[2110 333 2140 347]);
for k=1:size(groups,1)
    scope=resolve(network,groups{k,1});
    mask=Simulink.Mask.get(scope);
    if isempty(mask), mask=Simulink.Mask.create(scope); end
    display=sprintf('disp(''%s'');\n',groups{k,1});
    ins=find_system(scope,'SearchDepth',1,'BlockType','Inport');
    outs=find_system(scope,'SearchDepth',1,'BlockType','Outport');
    for p=1:numel(ins)
        display=[display sprintf('port_label(''input'',%s,''%s'');\n', ...
            get_param(ins{p},'Port'),get_param(ins{p},'Name'))]; %#ok<AGROW>
    end
    for p=1:numel(outs)
        display=[display sprintf('port_label(''output'',%s,''%s'');\n', ...
            get_param(outs{p},'Port'),get_param(outs{p},'Name'))]; %#ok<AGROW>
        index=str2double(get_param(outs{p},'Port'));
        ports=get_param(scope,'PortHandles');
        xy=get_param(ports.Outport(index),'Position');
        tagBlock=resolve(network,['To_' get_param(outs{p},'Name')]);
        if strcmp(groups{k,1},'EnergyStorage')
            set_param(tagBlock,'Orientation','left','Position',[xy(1)-200 xy(2)-12 xy(1)-50 xy(2)+12]);
        else
            set_param(tagBlock,'Orientation','right','Position',[xy(1)+50 xy(2)-12 xy(1)+200 xy(2)+12]);
        end
    end
    physical=find_system(scope,'SearchDepth',1,'BlockType','PMIOPort');
    for p=1:numel(physical)
        side=get_param(physical{p},'Side');
        if strcmp(side,'Left'), type='lconn'; else, type='rconn'; end
        display=[display sprintf('port_label(''%s'',%s,''%s'');\n', ...
            type,get_param(physical{p},'Port'),get_param(physical{p},'Name'))]; %#ok<AGROW>
    end
    mask.Display=display;
end
muxPorts=get_param(mux,'PortHandles');
solarScope=resolve(network,'SolarPower');
solarInputs=find_system(solarScope,'SearchDepth',1,'BlockType','Inport');
solarPorts=get_param(solarScope,'PortHandles');
for k=1:numel(solarInputs)
    index=str2double(get_param(solarInputs{k},'Port'));
    xy=get_param(solarPorts.Inport(index),'Position');
    place(network,get_param(solarInputs{k},'Name'),[25 xy(2)-7 55 xy(2)+7]);
end
loadPorts=get_param(resolve(network,'BranchLoads'),'PortHandles');
xy=get_param(loadPorts.Inport(1),'Position');
place(network,'BranchPowerCommand',[xy(1)-70 xy(2)-7 xy(1)-40 xy(2)+7]);
for k=1:numel(channels)
    set_param(resolve(network,['To_' channels{k}]),'GotoTag',channels{k},'IconDisplay','Tag');
    set_param(resolve(network,['Read_' channels{k}]),'GotoTag',channels{k},'IconDisplay','Tag');
    xy=get_param(muxPorts.Inport(k),'Position');
    place(network,['Read_' channels{k}],[xy(1)-200 xy(2)-12 xy(1)-50 xy(2)+12]);
end
scopes={network,resolve(network,'SolarPower'),resolve(network,'EnergyStorage'),resolve(network,'BranchLoads')};
for k=1:numel(scopes)
    lines=find_system(scopes{k},'SearchDepth',1,'FindAll','on','Type','line');
    Simulink.BlockDiagram.routeLine(lines);
    annotations=find_system(scopes{k},'SearchDepth',1,'FindAll','on','Type','annotation');
    blocks=find_system(scopes{k},'SearchDepth',1,'Type','Block');
    bottom=0;
    for j=2:numel(blocks), xy=get_param(blocks{j},'Position'); bottom=max(bottom,xy(4)); end
    for j=1:numel(annotations)
        note=get_param(annotations(j),'Object');
        if strcmp(note.Tag,'SatelliteFunctionalRequirements'), note.Position=[20 bottom+70]; end
    end
end
end

function path=resolve(scope,name)
blocks=find_system(scope,'SearchDepth',1,'Name',name);
assert(isscalar(blocks),'Satellite:LayoutBlock','Missing/ambiguous block %s.',name);
path=Simulink.ID.getFullName(Simulink.ID.getSID(blocks{1}));
end

function place(scope,name,position)
set_param(resolve(scope,name),'Position',position);
end
