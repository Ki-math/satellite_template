classdef PowerBusAlgorithms
%POWERBUSALGORITHMS Geometry, loads, thermal state and Simscape supervision.
% Branch order: CDH, ADCS, TTC, Thermal, Structure, Propulsion, Payload.
% Electrical powers are nonnegative W; battery bus power is positive on
% discharge and negative on charge. Battery charge/SOC lives in Simscape.
methods (Static)
    function power = defaults()
        power.enabled = true;
        power.solarFlux = 1361;          % W/m^2
        power.panelArea = 0.24;         % m^2
        power.panelEfficiency = 0.28;
        power.panelNormalBody = [0;-1;0];
        power.solarScale = 1;           % 0 models array failure
        power.capacityWh = 80;
        power.initialSOC = 0.8;
        % Retain the stored cfg schema; native Battery uses I^2 R loss.
        power.chargeEfficiency = 0.95;    % legacy field, unused by Simscape
        power.dischargeEfficiency = 0.95; % legacy field, unused by Simscape
        power.pcduEfficiency = 0.95;
        power.maxChargeW = 40;
        power.maxDischargeW = 40;
        power.shedSOC = 0.25;
        power.restoreSOC = 0.35;
        power.criticalSOC = 0.10;
        power.recoverSOC = 0.25;
        power.safeActuatorScale = 0.35;
        power.cdhW = 6;
        power.adcsSensorW = 3;
        power.wheelIdleW = 1.5;
        power.wheelEfficiency = 0.7;
        power.wheelDriveLossW = 0.5;     % per axis at maximum torque
        power.coilAxisMaxW = 1.5;       % each coil at cfg.dipoleMax
        power.ttcStandbyW = 2;
        power.ttcTransmitW = 8;         % incremental above standby
        power.ttcStart = 120;           % s
        power.ttcPeriod = 600;          % s
        power.ttcDuration = 60;         % s
        power.payloadW = 12;
        power.payloadStart = 0;         % s
        power.deploymentEnabled = false;
        power.deploymentW = 5;
        power.deploymentStart = 0;      % s
        power.deploymentDuration = 5;   % s
        power.propulsionEnabled = false;
        power.propulsionW = 25;
        power.propulsionStart = 300;    % s
        power.propulsionDuration = 10;  % s
        power.thermalCapacity = 1200;   % J/K
        power.radiatorConductance = 1.2;% W/K, effective linearized radiation
        power.backgroundTemperature = 270; % K, effective equilibrium
        power.initialTemperature = 293;    % K
        power.heaterOnTemperature = 285;   % K
        power.heaterOffTemperature = 290;  % K
        power.heaterW = 8;
        power.heatFraction = 0.9;
        power.nominalVoltage = 28;      % V, full-charge battery OCV
        power.batteryResistance = 0.08; % ohm
        power.busCapacitance = 0.005;   % F
        power.minimumLoadVoltage = 20; % V, constant-current transition
        power.brownoutVoltage = 20;    % V, actuator inhibit
        power.batteryReserveSOC = 0.02;
        power.chargeCeilingSOC = 0.999;
        power.pvOperatingVoltage = 28;  % V, averaged converter input clamp
        power.pvSeriesCells = 60;
        power.pvCellOpenCircuitVoltage = 0.6; % V
        power.pvQualityFactor = 1.5;
        power.pvReferenceIrradiance = 1000; % W/m^2
    end

    function p = solarParameters(cfg)
        s = cfg.power;
        p = [cfg.epochJulianDate;cfg.earthRadius;s.solarFlux; ...
            s.panelArea;s.panelEfficiency;s.panelNormalBody;s.solarScale];
    end

    function current=panelShortCircuitCurrent(cfg)
    % Fit the native Solar Cell datasheet model at its 25 C reference point.
        s=cfg.power;
        thermalVoltage=1.380649e-23*298.15/1.602176634e-19;
        diodeFraction=expm1(s.pvOperatingVoltage/s.pvSeriesCells/ ...
            (s.pvQualityFactor*thermalVoltage))/ ...
            expm1(s.pvCellOpenCircuitVoltage/(s.pvQualityFactor*thermalVoltage));
        current=s.pvReferenceIrradiance*s.panelArea*s.panelEfficiency/ ...
            (s.pvOperatingVoltage*(1-diodeFraction));
    end

    function p=physicalParameters(cfg)
        s=cfg.power;
        p=[cfg.Ts;s.nominalVoltage;s.capacityWh/s.nominalVoltage; ...
            s.maxChargeW;s.maxDischargeW;s.pcduEfficiency;s.shedSOC; ...
            s.restoreSOC;s.criticalSOC;s.recoverSOC;s.safeActuatorScale; ...
            double(s.enabled);s.ttcStandbyW;s.batteryReserveSOC; ...
            s.chargeCeilingSOC;s.minimumLoadVoltage;s.brownoutVoltage; ...
            s.pvOperatingVoltage];
    end

    function [commands,fraction,mode,scale]=controlPhysical(requested,measure,previousMode,p)
    %#codegen
        requested=reshape(requested,7,1);
        measure=reshape(measure,14,1);
        p=reshape(p,18,1);
        soc=measure(4); voltage=max(measure(2),p(16));
        solarBusW=max(0,measure(1))*p(6);
        mode=previousMode;
        if mode==0
            if soc<=p(9), mode=2;
            elseif soc<=p(7), mode=1;
            end
        elseif mode==1
            if soc<=p(9), mode=2;
            elseif soc>=p(8), mode=0;
            end
        elseif soc>=p(10)
            mode=1;
        end
        desired=requested;
        scale=1;
        if mode~=0
            desired(3)=min(requested(3),p(13));
            desired(5:7)=0;
            scale=p(11);
        end
        if mode==2, scale=0; end
        % Available coulombs are measured by the Simscape Battery. No
        % separate simulated battery energy or SOC integrator is used.
        dischargeW=min(p(5),max(0,soc-p(14))*p(3)*3600*voltage/p(1));
        availableW=solarBusW+dischargeW;
        commands=zeros(7,1);
        for k=1:7
            commands(k)=min(max(0,desired(k)),availableW);
            availableW=availableW-commands(k);
        end
        chargeA=min(p(4)/voltage,max(0,p(15)-soc)*p(3)*3600/p(1));
        fraction=0;
        if solarBusW>0
            fraction=min(1,(sum(commands)+chargeA*voltage)/solarBusW);
        end
        if commands(2)+1e-10<desired(2) || measure(2)<p(17), scale=0; end
        if p(12)==0, scale=1; end
    end

    function [monitor,branch,solarW,capW,kclA,current,voltage,lossW]= ...
            observePhysical(measure,requested,p)
    %#codegen
        measure=reshape(measure,14,1);
        requested=reshape(requested,7,1);
        p=reshape(p,18,1);
        solarW=max(0,measure(1)); voltage=measure(2); current=measure(3);
        branch=max(0,voltage*measure(5:11));
        batteryW=voltage*current;
        converterW=voltage*measure(12);
        capW=voltage*measure(13);
        kclA=current+measure(12)-sum(measure(5:11))-measure(13);
        curtailedW=max(0,solarW*p(6)-converterW);
        unservedW=max(0,sum(requested)-sum(branch));
        residualW=voltage*kclA;
        monitor=[measure(4);batteryW;sum(branch);unservedW;curtailedW;residualW];
        % Includes converter losses and deliberately dumped PV power,
        % plus the native battery's fixed-resistance I^2 R dissipation.
        lossW=max(0,solarW-converterW)+max(0,measure(14));
    end

    function validate(cfg)
    %VALIDATE Fail before changing the model dictionary on invalid settings.
        s=cfg.power;
        positive={'capacityWh', ...
            'pcduEfficiency','wheelEfficiency','ttcPeriod', ...
            'thermalCapacity','initialTemperature','backgroundTemperature', ...
            'panelArea','panelEfficiency','nominalVoltage','batteryResistance', ...
            'busCapacitance','minimumLoadVoltage','brownoutVoltage', ...
            'pvOperatingVoltage','pvSeriesCells','pvCellOpenCircuitVoltage', ...
            'pvQualityFactor','pvReferenceIrradiance'};
        for k=1:numel(positive)
            validateattributes(s.(positive{k}),{'double'}, ...
                {'scalar','real','finite','positive'},'PowerBusAlgorithms',positive{k});
        end
        nonnegative={'solarFlux','panelArea','panelEfficiency','solarScale', ...
            'maxChargeW','maxDischargeW','cdhW','adcsSensorW','wheelIdleW', ...
            'wheelDriveLossW','coilAxisMaxW','ttcStandbyW','ttcTransmitW', ...
            'ttcStart','ttcDuration','payloadW','payloadStart','deploymentW', ...
            'deploymentStart','deploymentDuration','propulsionW', ...
            'propulsionStart','propulsionDuration','radiatorConductance', ...
            'heaterW','heatFraction','safeActuatorScale','initialSOC', ...
            'criticalSOC','shedSOC','restoreSOC','recoverSOC'};
        for k=1:numel(nonnegative)
            validateattributes(s.(nonnegative{k}),{'double'}, ...
                {'scalar','real','finite','nonnegative'},'PowerBusAlgorithms',nonnegative{k});
        end
        validateattributes(s.panelNormalBody,{'double'},{'size',[3 1],'real','finite'});
        assert(abs(norm(s.panelNormalBody)-1)<1e-10, ...
            'Satellite:PanelNormal','Panel normal must be a unit column vector.');
        assert(all([s.panelEfficiency, ...
            s.pcduEfficiency,s.wheelEfficiency,s.solarScale,s.heatFraction, ...
            s.safeActuatorScale,s.initialSOC,s.restoreSOC,s.recoverSOC]<=1), ...
            'Satellite:PowerRatio','Efficiencies, scale factors and SOC must not exceed one.');
        assert(s.criticalSOC<s.shedSOC && s.shedSOC<s.restoreSOC && ...
            s.criticalSOC<s.recoverSOC && s.recoverSOC<=s.shedSOC, ...
            'Satellite:PowerHysteresis','Invalid SOC shedding/recovery thresholds.');
        assert(s.heaterOnTemperature>0 && ...
            s.heaterOnTemperature<s.heaterOffTemperature && ...
            isfinite(s.heaterOffTemperature), ...
            'Satellite:HeaterHysteresis','Heater temperature thresholds must be finite and ordered.');
        assert(s.ttcDuration<=s.ttcPeriod, ...
            'Satellite:TTCSchedule','Transmit duration must not exceed its period.');
        assert(cfg.Ts*s.radiatorConductance/s.thermalCapacity<=1, ...
            'Satellite:ThermalStep','Thermal time constant must not be smaller than cfg.Ts.');
        assert(s.batteryReserveSOC>=0 && s.batteryReserveSOC<s.criticalSOC && ...
            s.chargeCeilingSOC>s.restoreSOC && s.chargeCeilingSOC<1, ...
            'Satellite:BatteryReserve','Invalid physical battery reserve/charge ceiling.');
        assert(s.pvSeriesCells==round(s.pvSeriesCells) && ...
            s.pvOperatingVoltage<s.pvSeriesCells*s.pvCellOpenCircuitVoltage && ...
            s.minimumLoadVoltage<=s.nominalVoltage && s.brownoutVoltage<=s.nominalVoltage, ...
            'Satellite:PhysicalVoltage','Invalid PV cell count or bus voltage limits.');
        validateattributes(s.enabled,{'logical','double'},{'scalar','binary'});
        validateattributes(s.deploymentEnabled,{'logical','double'},{'scalar','binary'});
        validateattributes(s.propulsionEnabled,{'logical','double'},{'scalar','binary'});
    end

    function metrics=assess(out)
    %ASSESS Electrical/thermal indicators from the recorded simulation.
        metrics.minimumSOC=min(out.logsout.get('batterySOC').Values.Data);
        metrics.finalSOC=out.logsout.get('batterySOC').Values.Data(end);
        metrics.maximumSolarW=max(out.logsout.get('solarPowerW').Values.Data);
        metrics.maximumServedW=max(out.logsout.get('busPowerW').Values.Data);
        metrics.maximumUnservedW=max(out.logsout.get('unservedPowerW').Values.Data);
        metrics.maximumPowerMode=max(out.logsout.get('busMode').Values.Data);
        metrics.maximumBalanceResidualW=max(abs(out.logsout.get('powerBalanceResidualW').Values.Data));
        metrics.minimumTemperatureK=min(out.logsout.get('busTemperatureK').Values.Data);
        metrics.maximumTemperatureK=max(out.logsout.get('busTemperatureK').Values.Data);
        metrics.minimumBusVoltageV=min(out.logsout.get('busVoltageV').Values.Data,[],'all');
        metrics.maximumBatteryCurrentA=max(abs(out.logsout.get('batteryCurrentA').Values.Data),[],'all');
        metrics.maximumKCLResidualA=max(abs(out.logsout.get('busKCLResidualA').Values.Data),[],'all');
    end

    function p = loadParameters(cfg)
        s = cfg.power;
        p = [s.cdhW;s.adcsSensorW;s.wheelIdleW;s.wheelEfficiency; ...
            s.wheelDriveLossW;s.coilAxisMaxW;cfg.torqueMax; ...
            cfg.dipoleMax;cfg.wheelInertia;double(cfg.mtqMode); ...
            s.ttcStandbyW;s.ttcTransmitW;s.ttcStart;s.ttcPeriod; ...
            s.ttcDuration;s.payloadW;s.payloadStart; ...
            double(s.deploymentEnabled);s.deploymentW; ...
            s.deploymentStart;s.deploymentDuration; ...
            double(s.propulsionEnabled);s.propulsionW; ...
            s.propulsionStart;s.propulsionDuration;s.heaterW; ...
            s.heaterOnTemperature;s.heaterOffTemperature];
    end

    function p = thermalParameters(cfg)
        s = cfg.power;
        p = [cfg.Ts;s.thermalCapacity;s.radiatorConductance; ...
            s.backgroundTemperature;s.heatFraction];
    end

    function [solarW,eclipse] = solar(truth,time,p)
    %#codegen
        truth=reshape(truth,13,1);
        p=reshape(p,9,1);
        % Low-precision geocentric Sun direction in mean equatorial axes.
        % Adequate for the template's cylindrical Earth shadow; not a
        % precision ICRF ephemeris, penumbra, albedo, or lunar-shadow model.
        days = p(1) + time/86400 - 2451545;
        anomaly = (357.529 + 0.98560028*days)*pi/180;
        longitude = (280.459 + 0.98564736*days + ...
            1.915*sin(anomaly) + 0.020*sin(2*anomaly))*pi/180;
        obliquity = (23.439 - 0.00000036*days)*pi/180;
        sun = [cos(longitude);cos(obliquity)*sin(longitude); ...
            sin(obliquity)*sin(longitude)];
        along = dot(truth(1:3),sun);
        transverse = truth(1:3) - along*sun;
        eclipse = double(along < 0 && dot(transverse,transverse) < p(2)^2);
        q = truth(7:10)/max(norm(truth(7:10)),eps);
        w=q(1); x=q(2); y=q(3); z=q(4);
        cBI = [w*w+x*x-y*y-z*z, 2*(x*y+w*z), 2*(x*z-w*y); ...
            2*(x*y-w*z), w*w-x*x+y*y-z*z, 2*(y*z+w*x); ...
            2*(x*z+w*y), 2*(y*z-w*x), w*w-x*x-y*y+z*z];
        incidence = max(0,dot(p(6:8),cBI*sun));
        solarW = p(3)*p(4)*p(5)*p(9)*incidence*(1-eclipse);
    end

    function [requested,nextHeater] = loads(feedback,time,temperature,heater,p)
    %#codegen
        feedback=reshape(feedback,9,1);
        p=reshape(p,28,1);
        % Feedback is sampled at the preceding control epoch: realized
        % motor reaction torque, coil moment and stored rotor momentum.
        torque=feedback(1:3); moment=feedback(4:6); h=feedback(7:9);
        mechanicalW = sum(abs(torque.*h/p(9)))/p(4);
        driveLoss = p(5)*sum((torque/max(p(7),eps)).^2);
        if p(10)~=3
            mechanicalW=0; % legacy ideal torque actuator has no rotor
        end
        coilW = p(6)*sum((moment/max(p(8),eps)).^2);
        nextHeater = heater;
        if temperature<=p(27), nextHeater=1;
        elseif temperature>=p(28), nextHeater=0;
        end
        tx = time>=p(13) && mod(max(0,time-p(13)),p(14))<p(15);
        deploying = p(18)~=0 && time>=p(20) && time<p(20)+p(21);
        firing = p(22)~=0 && time>=p(24) && time<p(24)+p(25);
        requested = [p(1);p(2)+p(3)+mechanicalW+driveLoss+coilW; ...
            p(11)+p(12)*double(tx);p(26)*nextHeater; ...
            p(19)*double(deploying);p(23)*double(firing); ...
            p(16)*double(time>=p(17))];
    end

    function nextTemperature = thermal(temperature,served,lossW,p)
    %#codegen
        served=reshape(served,7,1);
        p=reshape(p,5,1);
        heatW=p(5)*sum(served)+lossW;
        rejectionW=p(3)*(temperature-p(4));
        nextTemperature=temperature+p(1)*(heatW-rejectionW)/p(2);
    end
end
end
