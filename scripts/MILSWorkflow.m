classdef MILSWorkflow
%MILSWORKFLOW Shared implementation for the Live Script and regression suite.
methods (Static)
    function poles = rateLoopPoles(cfg)
    %RATELOOPPOLES Continuous approximation of the three inner rate loops.
    % A function workspace keeps tf/pid/feedback/pole calls independent of
    % variables left in the Live Editor workspace by earlier sections.
    % Plant: second-order torque actuator followed by 1/(inertia*s).
    % Controller: PI with unity negative feedback; four poles per axis.
    poles=zeros(4,3);
    controller=pid(cfg.rateP,cfg.rateI);
    naturalFrequency=cfg.actuatorNaturalFrequency;
    for axisIndex=1:3
        axisInertia=cfg.inertia(axisIndex,axisIndex);
        ratePlant=tf(naturalFrequency^2,[axisInertia ...
            2*cfg.actuatorDamping*naturalFrequency*axisInertia ...
            axisInertia*naturalFrequency^2 0]);
        poles(:,axisIndex)=pole(feedback(controller*ratePlant,1));
    end
    end

    function cfg = configuration(out)
    % Use the configuration saved with this run; otherwise read the model dictionary.
    if nargin>0
        cfg=out.SimulationMetadata.UserData;
        if ~isempty(cfg)
            assert(isstruct(cfg) && isscalar(cfg) && isfield(cfg,'mu'), ...
                'Satellite:Configuration','Simulation UserData is not a MILS configuration.');
            return
        end
    end
    dict=Simulink.data.dictionary.open('SatelliteData.sldd');
    cfg=getValue(getEntry(getSection(dict,'Design Data'),'cfg'));
    end

    function applyConfiguration(cfg,showScenario)
    % The Live Script is the editable source of configuration values.
    PowerBusAlgorithms.validate(cfg);
    validateattributes(cfg.mass,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.step,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.Ts,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.stopTime,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.scenarioSampleTime,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.inertia,{'double'},{'size',[3 3],'real','finite'});
    assert(norm(cfg.inertia-cfg.inertia','fro')<1e-12 && all(eig(cfg.inertia)>0), ...
        'Satellite:Inertia','Inertia must be symmetric positive definite.');
    ratios=[cfg.Ts cfg.scenarioSampleTime]/cfg.step;
    assert(all(abs(ratios-round(ratios))<1e-9), ...
        'Satellite:Timing','GNC and display sample periods must be integer multiples of the plant step.');
    trackerRatios=[cfg.trackerPeriod cfg.trackerLatency]/cfg.Ts;
    assert(cfg.trackerPeriod>=cfg.Ts && cfg.trackerLatency>=0 && ...
        all(abs(trackerRatios-round(trackerRatios))<1e-9), ...
        'Satellite:TrackerTiming','Tracker period/latency must be integer multiples of the GNC period.');
    assert(isscalar(cfg.mtqMode) && any(cfg.mtqMode==[0 1 2 3]),'Satellite:MagneticMode','Magnetic mode must be 0, 1, 2 or 3.');
    validateattributes(cfg.wheelMomentumMax,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.wheelInertia,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.wheelInitialMomentum,{'double'},{'size',[3 1],'real','finite'});
    validateattributes(cfg.unloadTarget,{'double'},{'size',[3 1],'real','finite'});
    validateattributes(cfg.unloadGain,{'double'},{'scalar','nonnegative','finite'});
    validateattributes(cfg.unloadOn,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.unloadOff,{'double'},{'scalar','nonnegative','finite'});
    assert(cfg.unloadOff<cfg.unloadOn && ...
        all(abs(cfg.wheelInitialMomentum)<=cfg.wheelMomentumMax) && ...
        all(abs(cfg.unloadTarget)<cfg.wheelMomentumMax), ...
        'Satellite:WheelConfiguration','Invalid momentum limits or unloading hysteresis.');
    validateattributes(cfg.dipoleMax,{'double'},{'scalar','nonnegative','finite'});
    validateattributes(cfg.minimumMagneticField,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.bdotGain,{'double'},{'scalar','nonnegative','finite'});
    validateattributes(cfg.bdotFilterTime,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.coilTimeConstant,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.trackerSigmaRad,{'double'},{'vector','numel',3,'nonnegative','finite'});
    validateattributes(cfg.trackerBiasRad,{'double'},{'vector','numel',3,'finite','real'});
    validateattributes(cfg.trackerMaxRate,{'double'},{'scalar','positive','finite'});
    validateattributes(cfg.trackerEnabled,{'double','logical'},{'scalar','binary'});
    assert(cfg.stopTime>=max(cfg.Ts,cfg.scenarioSampleTime), ...
        'Satellite:Duration','Stop time must include at least two display samples.');
    dict=Simulink.data.dictionary.open('SatelliteData.sldd');
    section=getSection(dict,'Design Data');
    setValue(getEntry(section,'cfg'),cfg);
    setValue(getEntry(section,'showSatelliteScenario'),logical(showScenario));
    saveChanges(dict);
    end

    function values = timeRows(signal)
    if signal.IsTimeFirst
        values=reshape(signal.Data,numel(signal.Time),[]);
    else
        values=reshape(signal.Data,[],numel(signal.Time))';
    end
    end

    function verifySuite(out)
    MILSWorkflow.verifyBaseline(out);
    MILSWorkflow.verifyArchitecture();
    MILSWorkflow.verifySpecialCases();
    MILSWorkflow.verifySensorsAndMagnetics(out);
    end

    function results = verifySensorsAndMagnetics(sourceOut)
        cfg=MILSWorkflow.configuration(sourceOut);
        measurement=sourceOut.logsout.get('measurement').Values;
        fresh=sourceOut.logsout.get('starTrackerUpdate').Values;
        delivered=logical(fresh.Data(:)) & fresh.Time>1;
        acquisition=fresh.Time(delivered)-cfg.trackerLatency;
        truthQ=interp1(sourceOut.logsout.get('truth').Values.Time, ...
            sourceOut.logsout.get('truth').Values.Data(:,7:10),acquisition);
        measuredQ=interp1(measurement.Time,measurement.Data(:,7:10),fresh.Time(delivered));
        errors=zeros(size(truthQ,1),3);
        for k=1:size(truthQ,1)
            q=SpacecraftAlgorithms.multiply([truthQ(k,1);-truthQ(k,2:4)'],measuredQ(k,:)');
            if q(1)<0, q=-q; end
            errors(k,:)=2*q(2:4)';
        end
        results.TrackerStdArcsec=std(errors,0,1)*180*3600/pi;
        results.TrackerBiasArcsec=mean(errors,1)*180*3600/pi;
        assert(all(abs(std(errors,0,1)'./cfg.trackerSigmaRad-1)<0.15),'Tracker angle-noise scale is incorrect.');
        assert(max(abs(vecnorm(measurement.Data(:,7:10),2,2)-1))<1e-10,'Tracker quaternion norm is incorrect.');
        in=Simulink.SimulationInput('SatelliteMILS');
        in=in.setModelParameter('StopTime','25');
        in=in.setVariable('showSatelliteScenario',false);
        in=in.setBlockParameter(Simulink.ID.getFullName('SatelliteMILS:189'),'Value', ...
            '[cfg.trackerMaxRate;5;15;cfg.trackerEnabled]');
        dropout=sim(in);
        updates=dropout.logsout.get('starTrackerUpdate').Values;
        interval=updates.Time>=5+cfg.trackerLatency & updates.Time<15+cfg.trackerLatency;
        assert(~any(updates.Data(interval)),'Tracker emitted a fresh measurement during dropout.');
        assert(any(updates.Data(updates.Time>15+cfg.trackerLatency)),'Tracker did not reacquire.');
        q=dropout.logsout.get('navigation').Values.Data(:,7:10);
        assert(all(isfinite(q),'all') && max(abs(vecnorm(q,2,2)-1))<1e-10,'Gyro propagation failed during dropout.');
        results.DropoutAndReacquisitionPassed=true;
        magneticCfg=cfg; magneticCfg.mtqMode=1;
        in=Simulink.SimulationInput('SatelliteMILS');
        in=in.setModelParameter('StopTime','10');
        in=in.setVariable('cfg',magneticCfg);
        in=in.setVariable('cfg',magneticCfg,'Workspace','MagnetorquerControl');
        in=in.setVariable('showSatelliteScenario',false);
        allocated=sim(in);
        moment=allocated.logsout.get('magneticMoment').Values;
        torque=allocated.logsout.get('magneticTorque').Values;
        field=allocated.logsout.get('magneticField').Values;
        m=MILSWorkflow.timeRows(moment); tau=MILSWorkflow.timeRows(torque);
        % Compare at shared magnetic-field epochs; avoid floating-point edge
        % ambiguity when applying a previous-sample interpolation at a hit.
        B=MILSWorkflow.timeRows(field);
        tauAtField=interp1(torque.Time,tau,field.Time,'nearest');
        assert(max(abs(m),[],'all')<=cfg.dipoleMax+1e-8,'Magnetic moment saturation failed.');
        assert(max(abs(sum(tauAtField.*B,2)))<1e-16,'Magnetic torque is not perpendicular to B.');
        assert(max(abs(tau),[],'all')>1e-8,'Magnetic allocation produced no torque.');
        results.MaxMagneticMoment=max(abs(m),[],'all');
        results.MaxMagneticTorque=max(abs(tau),[],'all');
        magneticCfg.mtqMode=2;
        in=Simulink.SimulationInput('SatelliteMILS');
        in=in.setModelParameter('StopTime','600');
        in=in.setVariable('cfg',magneticCfg);
        in=in.setVariable('cfg',magneticCfg,'Workspace','MagnetorquerControl');
        in=in.setVariable('showSatelliteScenario',false);
        in=in.setBlockParameter(Simulink.ID.getFullName('SatelliteMILS:47'),'attitudeRate','[0.01 -0.015 0.008]');
        detumble=sim(in);
        rates=detumble.logsout.get('truth').Values.Data(:,11:13);
        energy=sum((rates*cfg.inertia).*rates,2)/2;
        results.DetumbleEnergyRatio=energy(end)/energy(1);
        assert(results.DetumbleEnergyRatio<0.8,'B-dot did not reduce rotational energy in the reference test.');
        root=fileparts(fileparts(mfilename('fullpath')));
        save(fullfile(root,'work','sensor_magnetic_validation.mat'),'results','dropout','allocated','detumble');
        disp(results);
    end

    function settings = b2bCase(sourceOut)
    %B2BCASE Configure two fresh closed-loop runs of SatelliteMILS.
        settings=B2BRunner.defaults('SatelliteMILS');
        if nargin>0
            cfg=MILSWorkflow.configuration(sourceOut);
            settings.Variables.cfg=cfg;
            settings.StopTime=sourceOut.logsout.get('truth').Values.Time(end);
        end
        settings.Variables.showSatelliteScenario=false;
    end

    function app = openB2BApp(sourceOut)
        if nargin==0
            app=ModelB2BApp('SatelliteMILS');
        else
            settings=MILSWorkflow.b2bCase(sourceOut);
            root=fileparts(fileparts(mfilename('fullpath')));
            caseFile=fullfile(root,'work','satellite_b2b_case.mat');
            save(caseFile,'settings');
            app=ModelB2BApp(caseFile);
        end
    end

    function report = verifySILB2B(sourceOut,absoluteTolerance,relativeTolerance)
    %VERIFYSILB2B Compare every logged signal of the same closed-loop model.
        if nargin==0, settings=MILSWorkflow.b2bCase();
        else, settings=MILSWorkflow.b2bCase(sourceOut); end
        if nargin>=2, settings.AbsoluteTolerance=absoluteTolerance; end
        if nargin>=3, settings.RelativeTolerance=relativeTolerance; end
        report=B2BRunner.run(settings,@disp);
        root=fileparts(fileparts(mfilename('fullpath')));
        save(fullfile(root,'work','b2b','latest.mat'),'report','-v7.3');
        disp(report.Summary);
        assert(report.Passed,'Satellite:SILB2B','Closed-loop B2B failed. See %s.',report.ArtifactFolder);
    end

    function metrics = assess(out)
    %ASSESS Quantitative checks using truth and independently logged data.
    cfg=MILSWorkflow.configuration(out);
    t=out.logsout.get('truth').Values.Time;
    x=out.logsout.get('truth').Values.Data;
    assert(all(isfinite(x),'all'),'Satellite:Nonfinite','Nonfinite plant state.');
    metrics.initialPointingDeg=out.logsout.get('pointingError').Values.Data(1);
    metrics.finalPointingDeg=out.logsout.get('pointingError').Values.Data(end);
    metrics.maxTorqueNm=max(abs(out.logsout.get('torque').Values.Data),[],'all');
    applied=reshape(out.logsout.get('appliedTorque').Values.Data,[],3);
    metrics.maxAppliedTorqueNm=max(abs(applied),[],'all');
    metrics.maxAppliedSlewNmPerSec=max(abs(diff(applied)./diff(out.logsout.get('appliedTorque').Values.Time)),[],'all');
    metrics.quaternionNormError=max(abs(vecnorm(x(:,7:10),2,2)-1));
    energy=sum(x(:,4:6).^2,2)/2-cfg.mu./vecnorm(x(:,1:3),2,2);
    metrics.relativeEnergyDrift=max(abs(energy-energy(1)))/abs(energy(1));
    measTruth=interp1(t,x(:,1:6),out.logsout.get('measurement').Values.Time);
    mi=out.logsout.get('measurement').Values.Time>30;
    % Compare at measurement epochs. The logged discrete estimate is held between
    % epochs while the spacecraft moves about 760 m per 0.1 s sample.
    nav=interp1(out.logsout.get('navigation').Values.Time,out.logsout.get('navigation').Values.Data,out.logsout.get('measurement').Values.Time);
    metrics.positionEstimateRmsM=sqrt(mean(sum((nav(mi,1:3)-measTruth(mi,1:3)).^2,2)));
    metrics.positionMeasurementRmsM=sqrt(mean(sum((out.logsout.get('measurement').Values.Data(mi,1:3)-measTruth(mi,1:3)).^2,2)));
    refTruth=interp1(t,x(:,1:3),out.logsout.get('referenceOrbit').Values.Time);
    metrics.referenceOrbitMaxDifferenceM=max(vecnorm(out.logsout.get('referenceOrbit').Values.Data(:,1:3)-refTruth,2,2));
    end

    function metrics = verifyBaseline(out)
    %VERIFYBASELINE Regression checks on the actual closed-loop model.
    % The MILS root has no external inports; tests exercise the integrated model.
    root=fileparts(fileparts(mfilename('fullpath')));
    if ~bdIsLoaded('SatelliteMILS')
        open_system('SatelliteMILS'); % Inspect the model before running the checks.
    end
    assert(isempty(find_system('SatelliteMILS','FollowLinks','on', ...
        'LookUnderMasks','all','BlockType','ToWorkspace')), ...
        'Satellite:Logging','MILS must use signal logging, not To Workspace blocks.');
    expected={'truth';'referenceOrbit';'measurement';'navigation';'torque';'appliedTorque';'pointingError'; ...
        'magneticField';'magneticMoment';'magneticTorque';'starTrackerUpdate';'starTrackerValid';'starTrackerAge'; ...
        'wheelReactionTorque';'wheelMomentum';'wheelSpeedRPM';'wheelSaturated';'unloadingActive'; ...
        'solarPowerW';'eclipse';'batterySOC';'batteryPowerW';'busPowerW';'branchPowerW'; ...
        'busMode';'actuatorPowerScale';'unservedPowerW';'curtailedPowerW'; ...
        'powerBalanceResidualW';'busTemperatureK';'capacitorPowerW';'busKCLResidualA'; ...
        'batteryCurrentA';'busVoltageV'};
    assert(isa(out.logsout,'Simulink.SimulationData.Dataset') && ...
        isequal(sort(out.logsout.getElementNames),sort(expected)), ...
        'Satellite:Logging','The expected thirty-four signals must be present in logsout.');
    assert(~any(ismember(out.who,expected)), ...
        'Satellite:Logging','Legacy standalone workspace outputs must not be produced.');
    cfg=MILSWorkflow.configuration(out);
    assert(any(cfg.mtqMode==[0 3]),'Satellite:Baseline','Pointing checks require mtqMode=0 or 3.');
    metrics=MILSWorkflow.assess(out);
    assert(metrics.finalPointingDeg<0.1,'Satellite:Pointing','Pointing did not converge.');
    assert(metrics.maxTorqueNm<=cfg.torqueMax+1e-9,'Satellite:Torque','Torque limit exceeded.');
    if cfg.mtqMode==0
        assert(metrics.maxAppliedTorqueNm<=cfg.torqueMax+1e-9,'Satellite:AppliedTorque','Applied torque limit exceeded.');
        assert(metrics.maxAppliedSlewNmPerSec<=cfg.torqueSlewMax+1e-6,'Satellite:Slew','Actuator slew limit exceeded.');
    else
        assert(max(abs(out.logsout.get('wheelReactionTorque').Values.Data),[],'all')<=cfg.torqueMax+1e-9, ...
            'Satellite:WheelTorque','Wheel reaction torque exceeded capacity.');
        assert(max(abs(out.logsout.get('wheelMomentum').Values.Data),[],'all')<=cfg.wheelMomentumMax+1e-10, ...
            'Satellite:WheelMomentum','Wheel momentum exceeded capacity.');
    end
    assert(metrics.quaternionNormError<1e-8,'Satellite:Quaternion','Quaternion norm drift.');
    pointMass=strcmp(get_param(Simulink.ID.getFullName('SatelliteMILS:47'),'gravityModel'),'Point-mass');
    if pointMass
        assert(metrics.relativeEnergyDrift<1e-7,'Satellite:Orbit','Orbit energy drift.');
    end
    assert(metrics.positionEstimateRmsM<metrics.positionMeasurementRmsM, ...
        'Satellite:Navigation','EKF did not improve position RMS.');
    if pointMass
        assert(metrics.referenceOrbitMaxDifferenceM<1,'Satellite:Reference','Orbit propagators disagree.');
    else
        disp('Perturbed gravity is enabled: Kepler agreement and two-body energy are diagnostics only.');
    end
    save(fullfile(root,'work','validation.mat'),'out','metrics');
    writetable(struct2table(metrics),fullfile(root,'work','validation.csv'));
    disp(metrics);
    end

    function scene = replay(out,showViewer)
    %REPLAY Build a scenario from an existing SimulationOutput.
    if nargin<2
        showViewer=true;
    end
    cfg=MILSWorkflow.configuration(out);
    t=out.logsout.get('truth').Values.Time;
    period=cfg.scenarioSampleTime;
    indices=unique([1;find(diff(floor((t-t(1))/period+1e-9))>0)+1;numel(t)]);
    time=t(indices);
    reference=interp1(out.logsout.get('referenceOrbit').Values.Time,out.logsout.get('referenceOrbit').Values.Data,time);
    scene=createMILSScenario(time,out.logsout.get('truth').Values.Data(indices,:),reference,cfg.epochJulianDate,showViewer);
    end

    function verifyArchitecture()
    %VERIFYARCHITECTURE Check MILS hierarchy, endpoints and traceability.
    open_system('SatelliteGNC'); % Resolve behavior-model shared port types before inspection.
    arch=systemcomposer.openModel('SatelliteArchitecture');
    assert(numel(arch.Architecture.Connectors)==10, ...
        'Satellite:Architecture','Expected ten top-level connectors; EPS is internal to dynamics.');
    open_system('SatelliteMILS');
    wiring=auditModelWiring('SatelliteMILS');
    assert(wiring.Passed,'Satellite:IncompleteWiring', ...
        'MILS has unconnected ports or dangling signal lines; inspect auditModelWiring.');
    assertHierarchy(arch.Architecture,'SatelliteMILS');
    dynamics=arch.Architecture.getComponent('Spacecraft dynamics');
    assert(numel(dynamics.Architecture.Connectors)==8, ...
        'Satellite:Architecture','Expected eight dynamics connectors including the internal EPS.');
    assertHierarchy(dynamics.Architecture,Simulink.ID.getFullName('SatelliteMILS:140'));
    power=dynamics.Architecture.getComponent('PowerSystem');
    powerScope=find_system(Simulink.ID.getFullName('SatelliteMILS:140'), ...
        'SearchDepth',1,'BlockType','SubSystem','Name','PowerSystem');
    assert(numel(powerScope)==1,'Satellite:PowerHierarchy','Expected EPS inside spacecraft dynamics.');
    assertHierarchy(power.Architecture,powerScope{1});
    checkEndpoints(arch.Architecture);
    assert(arch.Architecture.getComponent('FlightSoftwareGNC').isReference);
    rs=slreq.load('SatelliteRequirements.slreqx');
    requirements=find(rs,'Type','Requirement');
    root=fileparts(fileparts(mfilename('fullpath')));
    catalog=jsondecode(fileread(fullfile(root,'requirements','functional-requirements.json')));
    assert(all(ismember(string({catalog.Id}),string({requirements.Id}))), ...
        'Satellite:Requirements','A requirement from the catalog is missing.');
    for k=1:numel(requirements)
        links=inLinks(requirements(k));
        assert(strcmp(requirements(k).Type,'Functional') && any(strcmp({links.Type},'Relate')), ...
            'Satellite:Traceability','Missing functional allocation for %s.',requirements(k).Id);
    end
    disp('MILS hierarchy, architecture endpoints, interfaces, and requirement links: PASS');
    end

    function verifySpecialCases()
    % CHECK_REFERENCE_AND_GPS Check command authority and GPS frame conversions.
    cfg=MILSWorkflow.configuration();
    measurement=[cfg.r0;cfg.v0;cfg.q0;cfg.omega0];
    reference=[cfg.r0;cfg.v0];
    R=angle2dcm(0.2,0,0)';
    changedReference=[R*cfg.r0;R*cfg.v0];
    commandOutputs=cell(1,2);
    for k=1:2
        orbit=reference;
        if k==2
            orbit=changedReference;
        end
        inputs=Simulink.SimulationData.Dataset;
        inputs{1}=timeseries(repmat(measurement',2,1),[0;0.2]);
        inputs{2}=timeseries(repmat(orbit',2,1),[0;0.2]);
        inputs{3}=timeseries(true(2,1),[0;0.2]);
        in=Simulink.SimulationInput('SatelliteGNC');
        in=in.setExternalInput(inputs);
        in=in.setModelParameter('StopTime','0.2','SaveOutput','on', ...
            'OutputSaveName','yout','SaveFormat','Dataset');
        out=sim(in);
        out=out.setUserData(cfg);
        commandOutputs{k}=out.yout.getElement(1).Values.Data;
    end
    assert(max(abs(commandOutputs{1}-commandOutputs{2}),[],'all')>1e-4, ...
        'Reference orbit has no control authority.');

    in=Simulink.SimulationInput('SatelliteMILS');
    in=in.setModelParameter('StopTime','5');
    in=in.setVariable('showSatelliteScenario',false);
    gpsPath=Simulink.ID.getFullName('SatelliteMILS:117');
    for parameter={'HorizontalPositionAccuracy','VerticalPositionAccuracy','VelocityAccuracy'}
        in=in.setBlockParameter(gpsPath,parameter{1},'0');
    end
    out=sim(in);
        out=out.setUserData(cfg);
    truth=interp1(out.logsout.get('truth').Values.Time,out.logsout.get('truth').Values.Data(:,1:6),out.logsout.get('measurement').Values.Time);
    error=out.logsout.get('measurement').Values.Data(:,1:6)-truth;
    assert(max(vecnorm(error(:,1:3),2,2))<1e-5,'GPS position frame conversion error.');
    assert(max(vecnorm(error(:,4:6),2,2))<1e-6,'GPS velocity frame conversion error.');
    scene=MILSWorkflow.replay(out,false);
    for index=[1 numel(scene.Time)]
        date=scene.Scenario.StartTime+seconds(scene.Time(index)-scene.Time(1));
        [position,velocity]=states(scene.Spacecraft,date,'CoordinateFrame','inertial');
        expected=interp1(out.logsout.get('truth').Values.Time,out.logsout.get('truth').Values.Data(:,1:6),scene.Time(index));
        assert(norm(position(:)-expected(1:3)')<1e-5,'Scenario position differs from MILS.');
        assert(norm(velocity(:)-expected(4:6)')<1e-6,'Scenario velocity differs from MILS.');
    end
    expectedQ=interp1(out.logsout.get('truth').Values.Time,out.logsout.get('truth').Values.Data(:,7:10),scene.Time);
    assert(max(abs(abs(sum(scene.QuaternionBI.*expectedQ,2))-1))<1e-10);
    disp('Reference authority, zero-noise GPS frames, and scenario ephemeris: PASS');

    % RUN_SATURATION_RECOVERY Test a high-rate initial condition and PI recovery.
    % This existing test covers ideal direct-torque PI recovery. Wheel capacity
    % and magnetic unloading are exercised separately by run_unloading_component_tests
    % and runUnloadingComparison.
    directCfg=cfg; directCfg.mtqMode=0;
    in=Simulink.SimulationInput('SatelliteMILS');
    in=in.setModelParameter('StopTime','600');
    in=in.setVariable('cfg',directCfg);
    in=in.setVariable('cfg',directCfg,'Workspace','MagnetorquerControl');
    in=in.setBlockParameter(Simulink.ID.getFullName('SatelliteMILS:47'), ...
        'attitudeRate','[0.2 -0.2 0.15]');
    in=in.setVariable('showSatelliteScenario',false);
    out=sim(in);
    out=out.setUserData(cfg);
    out=out.setUserData(directCfg);
    stress=MILSWorkflow.assess(out);
    assert(stress.maxTorqueNm<=cfg.torqueMax+1e-9,'Torque bound exceeded.');
    assert(stress.maxTorqueNm>=cfg.torqueMax-1e-6,'Test did not exercise saturation.');
    assert(stress.maxAppliedTorqueNm<=cfg.torqueMax+1e-9,'Applied torque bound exceeded.');
    assert(stress.maxAppliedSlewNmPerSec<=cfg.torqueSlewMax+1e-6,'Actuator slew bound exceeded.');
    assert(stress.finalPointingDeg<0.1,'Saturation recovery did not settle by 600 s.');
    root=fileparts(fileparts(mfilename('fullpath')));
    save(fullfile(root,'work','saturation-recovery.mat'),'out','stress');
    disp(stress);
    disp('Saturation recovery: PASS');

    end
end
end

function assertHierarchy(architecture,modelScope)
blocks=find_system(modelScope,'SearchDepth',1,'Type','Block');
expected=strings(0,1);
for k=1:numel(blocks)
    if strcmp(blocks{k},modelScope)
        continue
    end
    if any(strcmp(get_param(blocks{k},'BlockType'),{'SubSystem','ModelReference'}))
        expected(end+1,1)=string(get_param(blocks{k},'Name')); %#ok<AGROW>
    end
end
actual=string({architecture.Components.Name});
assert(isequal(sort(actual(:)),sort(expected)), ...
    'Satellite:Hierarchy','Architecture hierarchy differs from MILS at %s.',modelScope);
end

function checkEndpoints(architecture)
connectors=architecture.Connectors;
connected=strings(0,1);
for k=1:numel(connectors)
    source=connectors(k).SourcePort;
    destination=connectors(k).DestinationPort;
    assert(~isempty(source.Interface) && ~isempty(destination.Interface), ...
        'Satellite:Interface','Unresolved interface on %s -> %s.',source.Name,destination.Name);
    assert(~isempty(source.Interface.Name) && ...
        strcmp(source.Interface.UUID,destination.Interface.UUID), ...
        'Satellite:InterfaceMismatch', ...
        'Connector interfaces differ: %s (%s) -> %s (%s).', ...
        source.Name,source.InterfaceName,destination.Name,destination.InterfaceName);
    connected(end+1)=string(connectors(k).SourcePort.UUID); %#ok<AGROW>
    connected(end+1)=string(connectors(k).DestinationPort.UUID); %#ok<AGROW>
end
for component=architecture.Components
    for port=component.Ports
        assert(any(connected==string(port.UUID)), ...
            'Satellite:Architecture','Unconnected component port: %s.%s',component.Name,port.Name);
    end
    if ~component.isReference
        for port=component.Architecture.Ports
            assert(~isempty(port.Interface),'Satellite:Interface','Missing interface type.');
        end
        if ~isempty(component.Architecture.Components)
            checkEndpoints(component.Architecture);
        end
    end
end
% Composite boundaries must also connect to their child architectures.
if ~isempty(architecture.Components)
    for port=architecture.Ports
        assert(any(connected==string(port.UUID)), ...
            'Satellite:Architecture','Unconnected composite boundary: %s.',port.Name);
    end
end
end
