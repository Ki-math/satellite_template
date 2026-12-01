function updateImplementedFunctionComments()
%UPDATEIMPLEMENTEDFUNCTIONCOMMENTS Describe only behavior implemented here.
% Requirement management, implementation notes and validation belong in
% their own artifacts. This function changes comments only.
root=fileparts(fileparts(mfilename('fullpath')));
catalog=jsondecode(fileread(fullfile(root,'resources','implemented-functions.json')));
models={'MagnetorquerControl','SatelliteGNC','SatelliteMILS'};
for k=1:numel(models), open_system(models{k}); end
for k=1:numel(models)
    notes=find_system(models{k},'LookUnderMasks','all','FollowLinks','off', ...
        'FindAll','on','Type','annotation');
    for j=1:numel(notes)
        note=get_param(notes(j),'Object');
        if any(strcmp(note.Tag,{'SatelliteFunctionalRequirements', ...
                'SatelliteMILSVerification','ImplementedFunctionComment'}))
            delete(note);
        end
    end
end
for k=1:numel(catalog)
    item=catalog(k);
    if contains(item.SID,':'), scope=Simulink.ID.getFullName(item.SID);
    else, scope=item.SID;
    end
    previous=get_param(scope,'Description');
    previous=removeGeneratedSections(previous);
    text=sprintf('%s\n入力: %s\n処理: %s\n出力: %s', ...
        item.Title,item.Input,item.Processing,item.Output);
    set_param(scope,'Description',sprintf('%s\n\n[Implemented function]\n%s',strtrim(previous),text));
    isModel=any(strcmp(scope,models));
    isSubsystem=strcmp(get_param(scope,'Type'),'block') && ...
        strcmp(get_param(scope,'BlockType'),'SubSystem');
    if isSubsystem
        isSubsystem=strcmp(get_param(scope,'LinkStatus'),'none') && ...
            any(strcmp(get_param(scope,'SFBlockType'),{'','NONE'}));
    end
    if isModel || isSubsystem
        note=Simulink.Annotation(scope,text);
        note.Tag='ImplementedFunctionComment';
        note.Interpreter='off';
        blocks=find_system(scope,'SearchDepth',1,'Type','Block');
        bottom=0;
        for j=2:numel(blocks)
            p=get_param(blocks{j},'Position'); bottom=max(bottom,p(4));
        end
        note.Position=[25 bottom+70];
    end
end
for k=1:numel(models), save_system(models{k}); end
fprintf('Updated %d descriptions of implemented functions.\n',numel(catalog));
end

function text=removeGeneratedSections(text)
for marker={'[Satellite functional requirements]', ...
        '[Spacecraft flight functional requirements]', ...
        '[MILS verification specifications]','[Implemented function]'}
    location=strfind(text,marker{1});
    if isempty(location), continue; end
    start=location(1);
    tail=text(start+numel(marker{1}):end);
    following=regexp(tail,'\n\[[^\]\n]+\]','once');
    if isempty(following)
        text=text(1:start-1);
    else
        text=[text(1:start-1) tail(following+1:end)];
    end
end
end
