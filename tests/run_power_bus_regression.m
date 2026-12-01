function results=run_power_bus_regression(resume)
%RUN_POWER_BUS_REGRESSION Simscape bus nominal, failure and boundary tests.
% Block overrides avoid changing the shared dictionary between cases.
root=fileparts(fileparts(mfilename('fullpath')));
if nargin<1, resume=false; end
folder=fullfile(root,'work','simscape-power-validation');
if ~isfolder(folder), mkdir(folder); end
cfg=MILSWorkflow.configuration();
PowerBusAlgorithms.validate(cfg);
if resume && isfile(fullfile(folder,'results.mat'))
    checkpoint=load(fullfile(folder,'results.mat'));
    assert(isequaln(checkpoint.cfg,cfg),'Satellite:PowerCheckpoint','Configuration changed since checkpoint.');
    unit=checkpoint.unit;
else
    unit=runtests(fullfile(root,'tests','PowerBusAlgorithmsTest.m'));
end
assert(all([unit.Passed]));
open_system('SatelliteMILS');
power=find_system(Simulink.ID.getFullName('SatelliteMILS:140'), ...
    'SearchDepth',1,'BlockType','SubSystem','Name','PowerSystem');
assert(isscalar(power),'Satellite:PowerHierarchy','EPS must be inside dynamics.');
assert(isempty(find_system('SatelliteMILS','SearchDepth',1,'Name','PowerSystem')));
battery=resolve(power{1},'ElectricalNetwork/Battery');
solar=resolve(power{1},'Illumination/SolarParameters');
pcdu=resolve(power{1},'PCDU/PhysicalParameters');
socGain=resolve(power{1},'ElectricalNetwork/NativeSOC');
memory=resolve(power{1},'PCDU/MeasurementMemory');
loadParameters=resolve(power{1},'BusLoads/LoadParameters');
assert(strcmp(get_param(battery,'BlockType'),'SimscapeBlock'));
assert(strcmp(get_param(battery,'prm_AH'),'simscape.enum.battery.prm_AH.finite'));
assert(strcmp(get_param(resolve(power{1},'ElectricalNetwork/SolarArray'),'BlockType'),'SimscapeBlock'));
results=table('Size',[0 6],'VariableTypes',{'string','double','double','double','double','double'}, ...
    'VariableNames',{'Case','MinimumSOC','MaximumSOC','MaximumResidualW','MaximumKCLResidualA','MaximumMode'});
timer=tic;
if resume && exist('checkpoint','var')
    nominal=checkpoint.nominal;
    fprintf('Resuming after completed nominal 100 s simulation.\n');
else
    fprintf('Simscape MILS 1/5: nominal 100 s\n');
    in=baseInput(100);
    out=sim(in);
    out=out.setUserData(cfg);
    nominal=out;
    checkPower(out);
    assert(out.logsout.numElements==34,'Satellite:PowerLogs','Expected 34 signals.');
    assert(all(out.logsout.get('busMode').Values.Data==0));
    assert(out.logsout.get('batterySOC').Values.Data(end)>cfg.power.initialSOC);
end
results=[results;summary(nominal,"nominal")];
save(fullfile(folder,'results.mat'),'nominal','results','cfg','unit');
fprintf('Checkpoint 1/5, elapsed %.1f s\n',toc(timer));

fprintf('Simscape MILS 2/5: native small battery and array failure\n');
solarValues=PowerBusAlgorithms.solarParameters(cfg); solarValues(9)=0;
control=PowerBusAlgorithms.physicalParameters(cfg); control(3)=0.05/cfg.power.nominalVoltage;
in=baseInput(10);
in=in.setBlockParameter(solar,'Value',mat2str(solarValues,17));
in=in.setBlockParameter(pcdu,'Value',mat2str(control,17));
in=in.setBlockParameter(battery,'AH',num2str(control(3),17));
in=in.setBlockParameter(battery,'AH1',num2str(0.5*control(3),17));
in=in.setBlockParameter(battery,'charge',num2str(0.3*control(3),17));
in=in.setBlockParameter(socGain,'Gain',num2str(1/control(3),17));
in=in.setBlockParameter(memory,'InitialCondition','[0;28;0;0.3;zeros(10,1)]');
out=sim(in);
failure=out;
checkPower(out);
assert(all(ismember([0;1;2],unique(out.logsout.get('busMode').Values.Data))));
assert(all(out.logsout.get('solarPowerW').Values.Data==0));
mode=out.logsout.get('busMode').Values;
safeTime=mode.Time(find(mode.Data(:)>0,1));
branch=out.logsout.get('branchPowerW').Values;
branches=MILSWorkflow.timeRows(branch);
% Native local solver responds within one plant sample after a control hit.
assert(max(abs(branches(branch.Time>=safeTime+2*cfg.step,5:7)),[],'all')<1e-9);
assert(any(out.logsout.get('unservedPowerW').Values.Data>0));
scale=out.logsout.get('actuatorPowerScale').Values;
assert(all(scale.Data(mode.Data(:)==2)==0));
motor=out.logsout.get('wheelReactionTorque').Values;
motorRows=MILSWorkflow.timeRows(motor);
assert(max(abs(motorRows(motor.Time>=5,:)),[],'all')<1e-12);
h=out.logsout.get('wheelMomentum').Values;
hRows=MILSWorkflow.timeRows(h); retained=hRows(h.Time>=5,:);
assert(max(abs(retained-retained(1,:)),[],'all')<1e-10);
results=[results;summary(out,"arrayFailure")];
save(fullfile(folder,'results.mat'),'nominal','failure','results','cfg','unit');
fprintf('Checkpoint 2/5, elapsed %.1f s\n',toc(timer));

fprintf('Simscape MILS 3/5: full-charge initial battery\n');
in=baseInput(10);
in=in.setBlockParameter(battery,'charge', ...
    num2str(cfg.power.capacityWh/cfg.power.nominalVoltage,17));
in=in.setBlockParameter(memory,'InitialCondition','[0;28;0;1;zeros(10,1)]');
out=sim(in);
full=out;
checkPower(out);
assert(any(out.logsout.get('curtailedPowerW').Values.Data>0));
results=[results;summary(out,"fullBattery")];
save(fullfile(folder,'results.mat'),'nominal','failure','full','results','cfg','unit');
fprintf('Checkpoint 3/5, elapsed %.1f s\n',toc(timer));

fprintf('Simscape MILS 4/5: TTC load step and voltage recovery\n');
parameters=PowerBusAlgorithms.loadParameters(cfg);
parameters(13)=5; parameters(15)=2;
in=baseInput(10);
in=in.setBlockParameter(loadParameters,'Value',mat2str(parameters,17));
out=sim(in);
transmit=out;
checkPower(out);
v=out.logsout.get('busVoltageV').Values;
rows=MILSWorkflow.timeRows(v);
before=interp1(v.Time,rows,4.9);
loaded=interp1(v.Time,rows,6);
recovered=interp1(v.Time,rows,7.2);
assert(loaded<before-0.005,'Satellite:VoltageSag','TTC load step did not lower bus voltage.');
assert(recovered>loaded+0.005,'Satellite:VoltageRecovery','Bus voltage did not recover.');
results=[results;summary(out,"ttcLoadStep")];
save(fullfile(folder,'results.mat'),'nominal','failure','full','transmit','results','cfg','unit');
fprintf('Checkpoint 4/5, elapsed %.1f s\n',toc(timer));

fprintf('Simscape MILS 5/5: supervisor drive bypass\n');
control(12)=0;
in=baseInput(2);
in=in.setBlockParameter(solar,'Value',mat2str(solarValues,17));
in=in.setBlockParameter(pcdu,'Value',mat2str(control,17));
in=in.setBlockParameter(battery,'AH',num2str(control(3),17));
in=in.setBlockParameter(battery,'AH1',num2str(0.5*control(3),17));
in=in.setBlockParameter(battery,'charge',num2str(0.03*control(3),17));
in=in.setBlockParameter(socGain,'Gain',num2str(1/control(3),17));
in=in.setBlockParameter(memory,'InitialCondition','[0;28;0;0.03;zeros(10,1)]');
out=sim(in);
bypass=out;
checkPower(out);
assert(any(out.logsout.get('busMode').Values.Data==2));
assert(all(out.logsout.get('actuatorPowerScale').Values.Data==1));
results=[results;summary(out,"driveBypass")];
save(fullfile(folder,'results.mat'),'nominal','failure','full','transmit','bypass','results','cfg','unit');
writetable(results,fullfile(root,'docs','power-bus-validation.csv'));
MILSWorkflow.verifyArchitecture();
disp(results);
fprintf('Simscape MILS 5/5: PASS, %.1f s\n',toc(timer));
end

function in=baseInput(stopTime)
in=Simulink.SimulationInput('SatelliteMILS');
in=in.setModelParameter('StopTime',num2str(stopTime));
in=in.setVariable('showSatelliteScenario',false);
end

function path=resolve(scope,relative)
parts=strsplit(relative,'/');
for k=1:numel(parts)
    blocks=find_system(scope,'SearchDepth',1,'Name',parts{k});
    if isempty(blocks)
        blocks=find_system(scope,'Name',parts{k});
    end
    assert(isscalar(blocks),'Satellite:PowerBlock','Missing/ambiguous EPS block %s.',relative);
    scope=Simulink.ID.getFullName(Simulink.ID.getSID(blocks{1}));
end
path=scope;
end

function checkPower(out)
soc=out.logsout.get('batterySOC').Values.Data;
assert(all(isfinite(soc),'all') && min(soc,[],'all')>=-1e-6 && max(soc,[],'all')<=1+1e-6);
assert(max(abs(out.logsout.get('powerBalanceResidualW').Values.Data),[],'all')<1e-6);
assert(max(abs(out.logsout.get('busKCLResidualA').Values.Data),[],'all')<1e-8);
assert(all(out.logsout.get('branchPowerW').Values.Data>=-1e-9,'all'));
assert(all(isfinite(out.logsout.get('busTemperatureK').Values.Data),'all') && ...
    all(out.logsout.get('busTemperatureK').Values.Data>0,'all'));
end

function row=summary(out,name)
row=table(name,min(out.logsout.get('batterySOC').Values.Data,[],'all'), ...
    max(out.logsout.get('batterySOC').Values.Data,[],'all'), ...
    max(abs(out.logsout.get('powerBalanceResidualW').Values.Data),[],'all'), ...
    max(abs(out.logsout.get('busKCLResidualA').Values.Data),[],'all'), ...
    max(out.logsout.get('busMode').Values.Data,[],'all'), ...
    'VariableNames',{'Case','MinimumSOC','MaximumSOC','MaximumResidualW','MaximumKCLResidualA','MaximumMode'});
end
