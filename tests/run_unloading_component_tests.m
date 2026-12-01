function results = run_unloading_component_tests
%RUN_UNLOADING_COMPONENT_TESTS Verify the implemented Simulink components.
% Uses native Simulink Test harness inputs and SimulationInput datasets.
% The agentic Gherkin runner currently misbinds these compiled vector signals.
root=fileparts(fileparts(mfilename('fullpath')));
folder=fullfile(root,'work','unloading');
open_system('SatelliteMILS'); open_system('MagnetorquerControl');
configuration=MILSWorkflow.configuration();
assert(configuration.mtqMode==3 && configuration.wheelMomentumMax==0.05 && ...
    all(configuration.wheelInitialMomentum==0), ...
    'Satellite:TestConfiguration','Use mode 3, zero initial momentum and 0.05 N m s capacity.');
owner=Simulink.ID.getFullName('SatelliteMILS:229');
harness='UnloadingWheelRegression';
assert(isempty(sltest.harness.find(owner,'Name',harness)), ...
    'Satellite:HarnessExists','A harness with this test name already exists.');
sltest.harness.create(owner,'Name',harness,'Source','Inport','Sink','Outport', ...
    'SaveExternally',true,'HarnessPath',folder);
cleanup=onCleanup(@()closeHarness(owner,harness));
sltest.harness.open(owner,harness);
for scenario=1:2
    t=(0:configuration.step:10)';
    torque=zeros(numel(t),3); torque(:,1)=0.01;
    if scenario==2, torque(t>=7,1)=-0.01; end
    inputs=Simulink.SimulationData.Dataset;
    inputs{1}=timeseries(torque,t);
    inputs{2}=timeseries(zeros(numel(t),3),t);
    in=Simulink.SimulationInput(harness);
    in=in.setExternalInput(inputs);
    in=in.setModelParameter('StopTime','10','SaveOutput','on','OutputSaveName','yout','SaveFormat','Dataset');
    out=sim(in);
    h=MILSWorkflow.timeRows(out.yout.getElement(2).Values);
    reaction=MILSWorkflow.timeRows(out.yout.getElement(1).Values);
    epoch=out.yout.getElement(2).Values.Time;
    assert(max(abs(h),[],'all')<=0.05+1e-10,'Wheel capacity exceeded.');
    if scenario==1
        assert(abs(h(end,1)+0.05)<1e-10 && max(abs(reaction(epoch>5.1,1)))<1e-10, ...
            'Wheel must stop storing momentum at capacity.');
    else
        assert(h(end,1)>-0.021 && all(reaction(epoch>7.1,1)<-0.0099), ...
            'Wheel must recover when the torque reverses.');
    end
    save(fullfile(folder,sprintf('wheel-native-%d.mat',scenario)),'out');
end
clear cleanup
for scenario=1:4
    t=(0:configuration.Ts:3)';
    zero=zeros(numel(t),3); field=zero; field(:,3)=3e-5;
    momentum=zero; momentum(:,1)=0.02; magnetic=zero;
    if scenario==1
        momentum(t>=1,1)=0.005; magnetic(:,1)=-6e-5;
    elseif scenario==2
        momentum(t>=1,1)=0.002;
    elseif scenario==3
        field(:,3)=1e-7;
    else
        momentum(:,1)=0; momentum(:,3)=0.02;
    end
    inputs=Simulink.SimulationData.Dataset;
    inputs{1}=timeseries(zero,t); inputs{2}=timeseries(field,t);
    inputs{3}=timeseries(momentum,t); inputs{4}=timeseries(zero,t);
    inputs{5}=timeseries(magnetic,t);
    in=Simulink.SimulationInput('MagnetorquerControl');
    in=in.setExternalInput(inputs);
    in=in.setModelParameter('StopTime','3','SaveOutput','on','OutputSaveName','yout','SaveFormat','Dataset');
    out=sim(in);
    reaction=MILSWorkflow.timeRows(out.yout.getElement(1).Values);
    dipole=MILSWorkflow.timeRows(out.yout.getElement(2).Values);
    active=out.yout.getElement(3).Values.Data(:);
    epoch=out.yout.getElement(3).Values.Time;
    assert(max(abs(dipole),[],'all')<=2+1e-10,'Magnetic dipole limit exceeded.');
    if scenario==1
        assert(all(active) && all(dipole(:,2)<0),'Unloading hysteresis or sign is wrong.');
        assert(max(abs(reaction(:,1)-6e-5))<1e-12,'Actual magnetic torque is not compensated.');
    elseif scenario==2
        assert(all(active(epoch<0.9)) && ~any(active(epoch>1.1)), ...
            'Unloading must stop below the lower threshold.');
        assert(max(abs(dipole(epoch>1.1,:)),[],'all')<1e-12,'Stopped unloading still commands a dipole.');
    else
        assert(max(abs(dipole),[],'all')<1e-12,'Weak/parallel field case must not generate dipole.');
    end
    save(fullfile(folder,sprintf('controller-native-%d.mat',scenario)),'out');
end
results=table(["Wheel capacity";"Wheel recovery";"Unloading hysteresis and compensation"; ...
    "Unloading stop";"Weak field inhibition";"Parallel momentum"],true(6,1), ...
    'VariableNames',{'Case','Passed'});
writetable(results,fullfile(folder,'component-tests.csv'));
disp(results);
end

function closeHarness(owner,name)
sltest.harness.close(owner,name);
sltest.harness.delete(owner,name);
end
