function results = runUnloadingComparison(resume)
%RUNUNLOADINGCOMPARISON Compare loaded wheels with unloading enabled/disabled.
% Results and raw SimulationOutput checkpoints are saved in work/unloading.
root=fileparts(fileparts(mfilename('fullpath')));
randomState=rng;
restoreRandom=onCleanup(@()rng(randomState));
if nargin==0, resume=false; end
folder=fullfile(root,'work','unloading');
if ~isfolder(folder), mkdir(folder); end
cfg=MILSWorkflow.configuration();
cfg.mtqMode=3;
cfg.wheelInitialMomentum=[0.03;-0.02;0.01];
cfg.stopTime=1200;
outputs=cell(1,2);
names=["enabled","disabled"];
runTimer=tic;
for k=1:2
    caseCfg=cfg;
    if k==2, caseCfg.unloadGain=0; end
    checkpoint=fullfile(folder,names(k)+".mat");
    if resume && isfile(checkpoint)
        saved=load(checkpoint,'out','caseCfg');
        assert(isequaln(saved.caseCfg,caseCfg),'Satellite:Checkpoint', ...
            'Checkpoint configuration differs. Run with resume=false.');
        outputs{k}=saved.out;
        fprintf('Resumed %s checkpoint (use only with unchanged model/code).\n',names(k));
        continue
    end
    in=Simulink.SimulationInput('SatelliteMILS');
    in=in.setModelParameter('StopTime',num2str(caseCfg.stopTime),'SimulationMode','accelerator');
    in=in.setVariable('cfg',caseCfg);
    % Global overrides alone do not update inlined cfg in accelerator
    % referenced models. Bind the same case explicitly in each workspace.
    in=in.setVariable('cfg',caseCfg,'Workspace','MagnetorquerControl');
    in=in.setVariable('cfg',caseCfg,'Workspace','SatelliteGNC');
    in=in.setVariable('showSatelliteScenario',false);
    rng(42,'twister');
    out=sim(in);
    out=out.setUserData(caseCfg);
    if k==2
        assert(max(abs(out.logsout.get('magneticMoment').Values.Data),[],'all')<1e-12, ...
            'Satellite:DisabledUnloading','Disabled case still produces a magnetic dipole.');
    end
    outputs{k}=out;
    save(fullfile(folder,names(k)+".mat"),'out','caseCfg','-v7.3');
    fprintf('Progress %d/2: unloading %s, saved %g-second run; elapsed %.1f s.\n', ...
        k,names(k),caseCfg.stopTime,toc(runTimer));
    if k==1, fprintf('Estimated remaining simulation time: %.1f s.\n',toc(runTimer)); end
end
results=table;
for k=1:2
    out=outputs{k};
    h=MILSWorkflow.timeRows(out.logsout.get('wheelMomentum').Values);
    metrics=MILSWorkflow.assess(out);
    results.Case(k)=names(k);
    results.InitialMomentum(k)=norm(h(1,:));
    results.FinalMomentum(k)=norm(h(end,:));
    results.FinalAttitudeErrorDeg(k)=metrics.finalPointingDeg;
    results.MaxAxisMomentum(k)=max(abs(h),[],'all');
end
writetable(results,fullfile(folder,'comparison.csv'));
f=figure('Name','Reaction wheel momentum unloading','Color','w');
tiledlayout(f,2,1);
nexttile; hold on;
for k=1:2
    signal=outputs{k}.logsout.get('wheelMomentum').Values;
    plot(signal.Time,vecnorm(MILSWorkflow.timeRows(signal),2,2),'LineWidth',1.5);
end
ylabel('Rotor momentum norm [N m s]'); grid on;
legend('Unloading enabled','Unloading disabled','Location','best');
nexttile; hold on;
for k=1:2
    signal=outputs{k}.logsout.get('pointingError').Values;
    plot(signal.Time,signal.Data,'LineWidth',1.2);
end
xlabel('Time [s]'); ylabel('Attitude error [deg]'); grid on;
exportgraphics(f,fullfile(root,'docs','unloading-comparison.png'),'Resolution',180);
assert(results.FinalMomentum(1)<0.7*results.FinalMomentum(2), ...
    'Satellite:Unloading','Unloading must reduce stored momentum versus the disabled case.');
assert(all(results.MaxAxisMomentum<=cfg.wheelMomentumMax+1e-10), ...
    'Satellite:WheelLimit','Rotor momentum exceeded capacity.');
assert(results.FinalAttitudeErrorDeg(1)<0.1, ...
    'Satellite:UnloadingAttitude','Unloading failed to retain pointing accuracy.');
disp(results);
end
