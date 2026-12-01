% RUN_REGRESSION Headless validation using the current dictionary parameters.
% Configure the mission in SatelliteMILSWorkbench.m before running this suite.
cfg=MILSWorkflow.configuration();
in=Simulink.SimulationInput('SatelliteMILS');
in=in.setModelParameter('StopTime','300');
in=in.setVariable('showSatelliteScenario',false);
out=sim(in);
cfg.stopTime=300;
out=out.setUserData(cfg);
MILSWorkflow.verifySuite(out);
run_unloading_component_tests;
run_power_bus_regression;
b2b=MILSWorkflow.verifySILB2B(out);
disp('MILS regression suite: PASS');
