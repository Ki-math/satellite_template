function network=buildSimscapePowerNetwork(parent)
%BUILDSIMSCAPEPOWERNETWORK Native PV, battery and seven-load DC bus.
% Uses public Simulink/Simscape library APIs because model_edit cannot attach
% to this MATLAB session. The caller supplies cfg through the data dictionary
% or SimulationInput. Creates a new network; never replaces an existing one.
%
% Inputs: irradiance [W/m^2], seven branch power commands [W], averaged
% converter fraction [1], PV clamp voltage [V].
% Output: [PV power W; bus V; battery discharge A; native SOC; seven load A;
% converter A; capacitor charging A; battery ohmic loss W].
load_system('fl_lib');
load_system('ee_lib');
load_system('nesl_utility');
network=add_block('built-in/Subsystem',[parent '/ElectricalNetwork']);
scope=getfullname(network);
inputs={'Irradiance','BranchPowerCommand','ConverterFraction','PVVoltageCommand'};
for k=1:numel(inputs)
    add_block('simulink/Sources/In1',[scope '/' inputs{k}],'Port',num2str(k));
end
add_block('simulink/Sinks/Out1',[scope '/Measurements'],'Port','1','PortDimensions','14');
add_block('simulink/Signal Routing/Mux',[scope '/MeasurementVector'],'Inputs','14');
add_block('simulink/Signal Routing/Demux',[scope '/BranchCommands'],'Outputs','7');
signal(scope,'BranchPowerCommand/1','BranchCommands/1');
signal(scope,'MeasurementVector/1','Measurements/1');

solver=find_system('nesl_utility','SearchDepth',1,'Regexp','on','Name','Solver');
psToSl=find_system('nesl_utility','SearchDepth',1,'Regexp','on','Name','PS-Simulink');
slToPs=find_system('nesl_utility','SearchDepth',1,'Regexp','on','Name','Simulink-PS');
solver=solver{1}; psToSl=psToSl{1}; slToPs=slToPs{1};
add_block(solver,[scope '/LocalSolver'],'UseLocalSolver','on', ...
    'LocalSolverChoice','NE_BACKWARD_EULER_ADVANCER','LocalSolverSampleTime','cfg.step');
add_block('fl_lib/Electrical/Electrical Elements/Electrical Reference',[scope '/ElectricalReference']);
ground=port(scope,'ElectricalReference','LConn',1);
join(scope,ground,port(scope,'LocalSolver','RConn',1));

add_block('ee_lib/Sources/Battery',[scope '/Battery'], ...
    'Vnom','cfg.power.nominalVoltage','R1','cfg.power.batteryResistance', ...
    'prm_AH','simscape.enum.battery.prm_AH.finite', ...
    'AH','cfg.power.capacityWh/cfg.power.nominalVoltage', ...
    'V1','cfg.power.nominalVoltage-2', ...
    'AH1','0.5*cfg.power.capacityWh/cfg.power.nominalVoltage', ...
    'charge_measurement_port','simscape.enum.battery.enable.yes', ...
    'charge_specify','on','charge_priority','High', ...
    'charge','cfg.power.initialSOC*cfg.power.capacityWh/cfg.power.nominalVoltage', ...
    'charge_unit','A*hr');
add_block('fl_lib/Electrical/Electrical Sensors/Current Sensor',[scope '/BatteryCurrentSensor']);
join(scope,port(scope,'Battery','LConn',1),port(scope,'BatteryCurrentSensor','LConn',1));
join(scope,port(scope,'Battery','RConn',1),ground);
bus=port(scope,'BatteryCurrentSensor','RConn',2);
convertOutput(scope,'BatteryCurrentSensor','RConn',1,'BatteryCurrent','A',3,psToSl);
add_block(psToSl,[scope '/NativeCharge'],'Unit','A*hr');
join(scope,port(scope,'Battery','LConn',2),port(scope,'NativeCharge','LConn',1));
add_block('simulink/Math Operations/Gain',[scope '/NativeSOC'], ...
    'Gain','cfg.power.nominalVoltage/cfg.power.capacityWh');
signal(scope,'NativeCharge/1','NativeSOC/1');
signal(scope,'NativeSOC/1','MeasurementVector/4');

add_block('fl_lib/Electrical/Electrical Sensors/Voltage Sensor',[scope '/BusVoltageSensor']);
join(scope,bus,port(scope,'BusVoltageSensor','LConn',1));
join(scope,ground,port(scope,'BusVoltageSensor','RConn',2));
convertOutput(scope,'BusVoltageSensor','RConn',1,'BusVoltage','V',2,psToSl);
add_block('fl_lib/Physical Signals/Nonlinear Operators/PS Saturation', ...
    [scope '/VoltageForDrivers'],'lower_limit','cfg.power.minimumLoadVoltage', ...
    'lower_limit_unit','V','upper_limit','100','upper_limit_unit','V');
join(scope,port(scope,'BusVoltageSensor','RConn',1),port(scope,'VoltageForDrivers','LConn',1));
driverVoltage=port(scope,'VoltageForDrivers','RConn',1);

add_block('fl_lib/Electrical/Electrical Elements/Capacitor',[scope '/BusCapacitor'], ...
    'c','cfg.power.busCapacitance','vc_specify','on','vc_priority','High', ...
    'vc','cfg.power.nominalVoltage','vc_unit','V');
add_block('fl_lib/Electrical/Electrical Sensors/Current Sensor',[scope '/CapacitorCurrentSensor']);
join(scope,bus,port(scope,'CapacitorCurrentSensor','LConn',1));
join(scope,port(scope,'CapacitorCurrentSensor','RConn',2),port(scope,'BusCapacitor','LConn',1));
join(scope,port(scope,'BusCapacitor','RConn',1),ground);
convertOutput(scope,'CapacitorCurrentSensor','RConn',1,'CapacitorCurrent','A',13,psToSl);

% The native PV array feeds an averaged converter input voltage clamp.
add_block('ee_lib/Sources/Solar Cell',[scope '/SolarArray'], ...
    'Isc','PowerBusAlgorithms.panelShortCircuitCurrent(cfg)', ...
    'Ir0','cfg.power.pvReferenceIrradiance','Voc','cfg.power.pvCellOpenCircuitVoltage', ...
    'ec','cfg.power.pvQualityFactor','N_series','cfg.power.pvSeriesCells', ...
    'N_parallel','1','Rs','0','Rp','inf');
add_block(slToPs,[scope '/IrradiancePS'],'Unit','W/m^2','FilteringAndDerivatives','zero');
signal(scope,'Irradiance/1','IrradiancePS/1');
join(scope,port(scope,'IrradiancePS','RConn',1),port(scope,'SolarArray','LConn',1));
add_block('fl_lib/Electrical/Electrical Sensors/Current Sensor',[scope '/PVCurrentSensor']);
add_block('fl_lib/Electrical/Electrical Sensors/Voltage Sensor',[scope '/PVVoltageSensor']);
voltageSource=['fl_lib/Electrical/Electrical Sources/Controlled Voltage' newline 'Source'];
currentSource=['fl_lib/Electrical/Electrical Sources/Controlled Current' newline 'Source'];
add_block(voltageSource,[scope '/ConverterInputClamp']);
add_block(slToPs,[scope '/PVVoltagePS'],'Unit','V','FilteringAndDerivatives','zero');
signal(scope,'PVVoltageCommand/1','PVVoltagePS/1');
join(scope,port(scope,'PVVoltagePS','RConn',1),port(scope,'ConverterInputClamp','RConn',1));
join(scope,port(scope,'SolarArray','LConn',2),port(scope,'PVCurrentSensor','LConn',1));
join(scope,port(scope,'PVCurrentSensor','RConn',2),port(scope,'ConverterInputClamp','LConn',1));
join(scope,port(scope,'ConverterInputClamp','LConn',1),port(scope,'PVVoltageSensor','LConn',1));
join(scope,port(scope,'SolarArray','RConn',1),ground);
join(scope,port(scope,'ConverterInputClamp','RConn',2),ground);
join(scope,port(scope,'PVVoltageSensor','RConn',2),ground);

add_block('fl_lib/Physical Signals/Functions/PS Product',[scope '/PVPower']);
join(scope,port(scope,'PVVoltageSensor','RConn',1),port(scope,'PVPower','LConn',1));
join(scope,port(scope,'PVCurrentSensor','RConn',1),port(scope,'PVPower','LConn',2));
add_block('fl_lib/Physical Signals/Nonlinear Operators/PS Saturation', ...
    [scope '/PositivePVPower'],'lower_limit','0','upper_limit','1e6', ...
    'lower_limit_unit','W','upper_limit_unit','W');
join(scope,port(scope,'PVPower','RConn',1),port(scope,'PositivePVPower','LConn',1));
convertOutput(scope,'PositivePVPower','RConn',1,'PVPowerMeasured','W',1,psToSl);
add_block('fl_lib/Physical Signals/Functions/PS Gain',[scope '/ConverterEfficiency'], ...
    'gain','cfg.power.pcduEfficiency','gain_unit','1');
join(scope,port(scope,'PositivePVPower','RConn',1),port(scope,'ConverterEfficiency','LConn',1));
add_block(slToPs,[scope '/ConverterFractionPS'],'Unit','1','FilteringAndDerivatives','zero');
signal(scope,'ConverterFraction/1','ConverterFractionPS/1');
add_block('fl_lib/Physical Signals/Functions/PS Product',[scope '/ConverterPower']);
join(scope,port(scope,'ConverterEfficiency','RConn',1),port(scope,'ConverterPower','LConn',1));
join(scope,port(scope,'ConverterFractionPS','RConn',1),port(scope,'ConverterPower','LConn',2));
add_block('fl_lib/Physical Signals/Functions/PS Divide',[scope '/ConverterCurrentDemand']);
join(scope,port(scope,'ConverterPower','RConn',1),port(scope,'ConverterCurrentDemand','LConn',1));
join(scope,driverVoltage,port(scope,'ConverterCurrentDemand','LConn',2));
add_block(currentSource,[scope '/BusConverter']);
add_block('fl_lib/Electrical/Electrical Sensors/Current Sensor',[scope '/ConverterCurrentSensor']);
join(scope,port(scope,'ConverterCurrentDemand','RConn',1),port(scope,'BusConverter','RConn',1));
join(scope,port(scope,'BusConverter','LConn',1),port(scope,'ConverterCurrentSensor','LConn',1));
join(scope,port(scope,'ConverterCurrentSensor','RConn',2),bus);
join(scope,port(scope,'BusConverter','RConn',2),ground);
convertOutput(scope,'ConverterCurrentSensor','RConn',1,'ConverterCurrent','A',12,psToSl);

% Load power/current conversion stays inside Simscape physical signals, so
% voltage sag reduces actual supplied power below the constant-power range.
branches={'CDH','ADCS','TTC','Thermal','Structure','Propulsion','Payload'};
for k=1:numel(branches)
    name=branches{k};
    add_block(slToPs,[scope '/' name 'PowerPS'],'Unit','W','FilteringAndDerivatives','zero');
    signal(scope,['BranchCommands/' num2str(k)],[name 'PowerPS/1']);
    add_block('fl_lib/Physical Signals/Functions/PS Divide',[scope '/' name 'CurrentDemand']);
    join(scope,port(scope,[name 'PowerPS'],'RConn',1),port(scope,[name 'CurrentDemand'],'LConn',1));
    join(scope,driverVoltage,port(scope,[name 'CurrentDemand'],'LConn',2));
    add_block(currentSource,[scope '/' name 'Load']);
    add_block('fl_lib/Electrical/Electrical Sensors/Current Sensor',[scope '/' name 'CurrentSensor']);
    join(scope,port(scope,[name 'CurrentDemand'],'RConn',1),port(scope,[name 'Load'],'RConn',1));
    join(scope,bus,port(scope,[name 'CurrentSensor'],'LConn',1));
    join(scope,port(scope,[name 'CurrentSensor'],'RConn',2),port(scope,[name 'Load'],'RConn',2));
    join(scope,port(scope,[name 'Load'],'LConn',1),ground);
    convertOutput(scope,[name 'CurrentSensor'],'RConn',1,[name 'Current'],'A',k+4,psToSl);
end
add_block('fl_lib/Physical Signals/Functions/PS Product',[scope '/BatteryCurrentSquared']);
join(scope,port(scope,'BatteryCurrentSensor','RConn',1),port(scope,'BatteryCurrentSquared','LConn',1));
join(scope,port(scope,'BatteryCurrentSensor','RConn',1),port(scope,'BatteryCurrentSquared','LConn',2));
add_block('fl_lib/Physical Signals/Functions/PS Gain',[scope '/BatteryOhmicLoss'], ...
    'gain','cfg.power.batteryResistance','gain_unit','Ohm');
join(scope,port(scope,'BatteryCurrentSquared','RConn',1),port(scope,'BatteryOhmicLoss','LConn',1));
convertOutput(scope,'BatteryOhmicLoss','RConn',1,'BatteryLoss','W',14,psToSl);
layoutSimscapePowerNetwork(scope);
end

function handle=port(scope,name,side,index)
handles=get_param([scope '/' name],'PortHandles');
handle=handles.(side)(index);
end

function join(scope,a,b)
% Simscape connections are bidirectional conserving/physical-signal lines.
add_line(scope,a,b,'autorouting','on');
end

function signal(scope,source,destination)
add_line(scope,source,destination,'autorouting','on');
end

function convertOutput(scope,name,side,index,converter,unit,muxPort,library)
add_block(library,[scope '/' converter],'Unit',unit);
join(scope,port(scope,name,side,index),port(scope,converter,'LConn',1));
signal(scope,[converter '/1'],['MeasurementVector/' num2str(muxPort)]);
end
