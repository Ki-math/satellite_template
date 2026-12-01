classdef PowerBusAlgorithmsTest < matlab.unittest.TestCase
%POWERBUSALGORITHMSTEST Physical telemetry and sampled supervisor contracts.
methods (Test)
    function physicalMeasurementsIncludeCapacitorPower(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        % 50 W PV, 47.5 W converted, 24.5 W load, 2 W capacitor charging.
        request=[6;4.5;2;0;0;0;12];
        measure=[50;28;-21/28;0.8;request/28;47.5/28;2/28;0.045];
        [monitor,branch,~,capW,kclA]=PowerBusAlgorithms.observePhysical( ...
            measure,request,PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(branch,request,'AbsTol',1e-12);
        test.verifyEqual(monitor,[0.8;-21;24.5;0;0;0],'AbsTol',1e-10);
        test.verifyEqual(capW,2,'AbsTol',1e-12);
        test.verifyEqual(kclA,0,'AbsTol',1e-12);
    end

    function converterCurtailmentAndBatteryLossAreReported(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        measure=[50;28;0;1;[6;4.5;2;0;0;0;12]/28;24.5/28;0;0];
        [monitor,~,~,~,~,~,~,lossW]=PowerBusAlgorithms.observePhysical( ...
            measure,[6;4.5;2;0;0;0;12],PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(monitor(5),23,'AbsTol',1e-10);
        test.verifyEqual(lossW,25.5,'AbsTol',1e-10);
    end

    function reserveBatteryCannotSupplyLoad(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        measure=[0;28;0;0.02;zeros(10,1)];
        [commands,fraction,mode,scale]=PowerBusAlgorithms.controlPhysical( ...
            [6;4.5;2;0;0;0;12],measure,0,PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(commands,zeros(7,1));
        test.verifyEqual(fraction,0);
        test.verifyEqual(mode,2);
        test.verifyEqual(scale,0);
    end

    function dischargeTargetPrioritizesCDH(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        cfg.power.maxDischargeW=5;
        measure=[0;28;0;0.8;zeros(10,1)];
        [commands,~,~,scale]=PowerBusAlgorithms.controlPhysical( ...
            [6;4.5;2;0;0;0;12],measure,0,PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(commands,[5;0;0;0;0;0;0]);
        test.verifyEqual(scale,0);
    end

    function sheddingThresholdIncludesEquality(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        measure=[0;28;0;0.25;zeros(10,1)];
        [commands,~,mode,scale]=PowerBusAlgorithms.controlPhysical( ...
            [6;4.5;10;8;5;25;12],measure,0,PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(mode,1);
        test.verifyEqual(scale,0.35);
        test.verifyEqual(commands,[6;4.5;2;8;0;0;0]);
    end

    function nominalRecoveryUsesHigherThreshold(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        [~,~,mode]=PowerBusAlgorithms.controlPhysical(zeros(7,1), ...
            [0;28;0;0.35;zeros(10,1)],1,PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(mode,0);
    end

    function safeModeHoldsBetweenThresholds(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        [~,~,mode]=PowerBusAlgorithms.controlPhysical(zeros(7,1), ...
            [0;28;0;0.30;zeros(10,1)],1,PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(mode,1);
    end

    function criticalModeRecoversThroughSafeMode(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        [~,~,mode,scale]=PowerBusAlgorithms.controlPhysical(zeros(7,1), ...
            [0;28;0;0.25;zeros(10,1)],2,PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(mode,1);
        test.verifyEqual(scale,0.35);
    end

    function undervoltageInhibitsActuators(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        [~,~,~,scale]=PowerBusAlgorithms.controlPhysical(zeros(7,1), ...
            [0;19;0;0.8;zeros(10,1)],0,PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(scale,0);
    end

    function fullBatteryUsesSolarOnlyForLoads(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        [commands,fraction]=PowerBusAlgorithms.controlPhysical([6;4.5;2;0;0;0;12], ...
            [100;28;0;1;zeros(10,1)],0,PowerBusAlgorithms.physicalParameters(cfg));
        test.verifyEqual(sum(commands),24.5,'AbsTol',1e-12);
        test.verifyEqual(fraction,24.5/95,'AbsTol',1e-12);
    end

    function actuatorFeedbackChangesDemand(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        [requested,~]=PowerBusAlgorithms.loads([0.01;0;0;2;0;0;0.05;0;0], ...
            0,293,0,PowerBusAlgorithms.loadParameters(cfg));
        test.verifyEqual(requested(2),4.5+5/0.7+0.5+1.5,'AbsTol',1e-10);
        test.verifyEqual(requested([1 3 4 5 6 7]),[6;2;0;0;0;12]);
    end

    function heaterRetainsStateInsideTemperatureBand(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        [requested,heater]=PowerBusAlgorithms.loads(zeros(9,1),0,286,1, ...
            PowerBusAlgorithms.loadParameters(cfg));
        test.verifyEqual(heater,1);
        test.verifyEqual(requested(4),8);
    end

    function heaterTurnsOffAtUpperThreshold(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        [requested,heater]=PowerBusAlgorithms.loads(zeros(9,1),0,290,1, ...
            PowerBusAlgorithms.loadParameters(cfg));
        test.verifyEqual(heater,0);
        test.verifyEqual(requested(4),0);
    end

    function heaterTurnsOnAtLowerThreshold(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        [requested,heater]=PowerBusAlgorithms.loads(zeros(9,1),0,285,0, ...
            PowerBusAlgorithms.loadParameters(cfg));
        test.verifyEqual(heater,1);
        test.verifyEqual(requested(4),8);
    end

    function transmitIntervalStartsInclusively(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        requested=PowerBusAlgorithms.loads(zeros(9,1),120,293,0, ...
            PowerBusAlgorithms.loadParameters(cfg));
        test.verifyEqual(requested(3),10);
    end

    function transmitIntervalEndsExclusively(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        requested=PowerBusAlgorithms.loads(zeros(9,1),180,293,0, ...
            PowerBusAlgorithms.loadParameters(cfg));
        test.verifyEqual(requested(3),2);
    end

    function optionalElectricalLoadsRespectEnabledWindows(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        cfg.power.deploymentEnabled=true;
        cfg.power.deploymentStart=300;
        cfg.power.propulsionEnabled=true;
        requested=PowerBusAlgorithms.loads(zeros(9,1),300,293,0, ...
            PowerBusAlgorithms.loadParameters(cfg));
        test.verifyEqual(requested(5:6),[5;25]);
    end

    function thermalStateRejectsHeatByEffectiveConductance(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        temperature=PowerBusAlgorithms.thermal(293,zeros(7,1),0, ...
            PowerBusAlgorithms.thermalParameters(cfg));
        test.verifyEqual(temperature,292.9977,'AbsTol',1e-10);
    end

    function invalidSOCHysteresisFailsBeforeDictionaryWrite(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        cfg.power.restoreSOC=0.2;
        test.verifyError(@()PowerBusAlgorithms.validate(cfg),'Satellite:PowerHysteresis');
    end

    function earthShadowAndIlluminatedPanelAgree(test)
        cfg=PowerBusAlgorithmsTest.configuration();
        sun=[0.180;-0.902;-0.391]; sun=sun/norm(sun);
        cfg.power.panelNormalBody=sun;
        parameters=PowerBusAlgorithms.solarParameters(cfg);
        [dark,eclipse]=PowerBusAlgorithms.solar( ...
            [-2*cfg.earthRadius*sun;zeros(3,1);1;0;0;0;zeros(3,1)],0,parameters);
        [light,day]=PowerBusAlgorithms.solar( ...
            [2*cfg.earthRadius*sun;zeros(3,1);1;0;0;0;zeros(3,1)],0,parameters);
        test.verifyEqual(dark,0);
        test.verifyEqual(eclipse,1);
        test.verifyEqual(day,0);
        test.verifyEqual(light,1361*0.24*0.28,'RelTol',1e-5);
    end
end
methods (Static, Access=private)
    function cfg=configuration()
        cfg=struct('power',PowerBusAlgorithms.defaults(),'Ts',0.1,'step',0.02, ...
            'epochJulianDate',2451545,'earthRadius',6378137, ...
            'torqueMax',0.01,'dipoleMax',2,'wheelInertia',1e-4,'mtqMode',3);
    end
end
end
