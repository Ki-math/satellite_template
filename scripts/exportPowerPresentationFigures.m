function exportPowerPresentationFigures
%EXPORTPOWERPRESENTATIONFIGURES Capture current diagrams for teaching slides.
% Temporarily hide annotations during export; restore text and dirty state.
root=fileparts(fileparts(mfilename('fullpath')));
power='SatelliteMILS/Spacecraft dynamics/PowerSystem';
spec={ 'SatelliteMILS','mils-model'; ...
    'SatelliteMILS/Spacecraft dynamics','spacecraft-dynamics-power'; ...
    'SatelliteMILS/Spacecraft dynamics/Actuators','actuator-model'; ...
    power,'power-system-model'; ...
    [power '/ElectricalNetwork'],'simscape-electrical-network'; ...
    [power '/ElectricalNetwork/SolarPower'],'simscape-solar-power'; ...
    [power '/ElectricalNetwork/EnergyStorage'],'simscape-energy-storage'; ...
    [power '/ElectricalNetwork/BranchLoads'],'simscape-branch-loads'; ...
    'MagnetorquerControl','magnetic-control'};
load_system('SatelliteMILS');
for k=1:size(spec,1)
    scope=spec{k,1};
    load_system(strtok(scope,'/'));
    model=bdroot(scope); dirty=get_param(model,'Dirty');
    handles=find_system(scope,'SearchDepth',1,'FindAll','on','Type','annotation');
    notes=cell(numel(handles),1); texts=cell(numel(handles),1);
    for n=1:numel(handles)
        notes{n}=get_param(handles(n),'Object'); texts{n}=notes{n}.Text;
        notes{n}.Text=' ';
    end
    cleanup=onCleanup(@()restoreNotes(notes,texts,model,dirty));
    file=fullfile(root,'docs',[spec{k,2} '.png']);
    print(['-s' scope],'-dpng','-r200',file);
    pixels=imread(file); [rows,columns]=find(any(pixels(:,:,1:3)<245,3));
    assert(~isempty(rows),'Presentation:EmptyDiagram','Empty diagram: %s',scope);
    padding=16;
    pixels=pixels(max(1,min(rows)-padding):min(size(pixels,1),max(rows)+padding), ...
        max(1,min(columns)-padding):min(size(pixels,2),max(columns)+padding),:);
    imwrite(pixels,file);
    fprintf('Exported %s\n',spec{k,2});
    clear cleanup
end
end

function restoreNotes(notes,texts,model,dirty)
for k=1:numel(notes), notes{k}.Text=texts{k}; end
set_param(model,'Dirty',dirty);
end
