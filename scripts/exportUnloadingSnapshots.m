function exportUnloadingSnapshots
%EXPORTUNLOADINGSNAPSHOTS Export the implemented blocks for documentation.
root=fileparts(fileparts(mfilename('fullpath')));
folder=fullfile(root,'docs','presentation-snapshots');
spec={ 'SatelliteMILS',140,'dynamics-unloading'; ...
       'SatelliteMILS',30,'actuators-unloading'; ...
       'SatelliteMILS',229,'reaction-wheels'; ...
       'MagnetorquerControl',0,'controller-unloading'};
for k=1:size(spec,1)
    model=spec{k,1};
    open_system(model);
    if spec{k,2}==0
        scope=model;
    else
        scope=Simulink.ID.getFullName([model ':' num2str(spec{k,2})]);
    end
    % Export the block diagram without the explanatory sidebar notes.
    handles=find_system(scope,'SearchDepth',1,'FindAll','on','Type','annotation');
    notes=cell(numel(handles),1); texts=cell(numel(handles),1);
    dirty=get_param(model,'Dirty');
    for n=1:numel(handles)
        notes{n}=get_param(handles(n),'Object'); texts{n}=notes{n}.Text;
        notes{n}.Text=' ';
    end
    cleanup=onCleanup(@()restoreNotes(notes,texts,model,dirty));
    file=fullfile(folder,[spec{k,3} '.png']);
    print(['-s' scope],'-dpng','-r180',file);
    pixels=imread(file);
    [rows,columns]=find(any(pixels(:,:,1:3)<245,3));
    if ~isempty(rows)
        pixels=pixels(max(1,min(rows)-10):min(size(pixels,1),max(rows)+10), ...
            max(1,min(columns)-10):min(size(pixels,2),max(columns)+10),:);
        imwrite(pixels,file);
    end
    clear cleanup
end
end

function restoreNotes(notes,texts,model,dirty)
for k=1:numel(notes), notes{k}.Text=texts{k}; end
set_param(model,'Dirty',dirty);
end
