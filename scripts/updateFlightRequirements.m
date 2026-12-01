function updateFlightRequirements()
%UPDATEFLIGHTREQUIREMENTS Define real-spacecraft functions and behavior.
% Allocations/analysis links use Relate: a model link is not evidence that
% flight hardware or all acceptance criteria have been implemented/verified.
root=fileparts(fileparts(mfilename('fullpath')));
catalog=jsondecode(fileread(fullfile(root,'requirements','functional-requirements.json')));
models={'MagnetorquerControl','SatelliteGNC','SatelliteMILS'};
for k=1:numel(models), open_system(models{k}); end
bus=systemcomposer.openModel('SatelliteBusArchitecture');
architecture=systemcomposer.openModel('SatelliteArchitecture');
file=fullfile(root,'requirements','SatelliteRequirements.slreqx');
if isfile(file), rs=slreq.load(file); else, rs=slreq.new(file); end
rs.Description='衛星の機能と期待動作を定義する要求。';
alias=slreq.load(fullfile(root,'requirements','SatelliteFlightRequirements.slreqx'));
alias.Description='SatelliteRequirements.slreqxに統合した機能要求の旧FR識別子参照。';
for set={rs,alias}
    for attribute={'Equipment','OperatingMode','Trigger','AcceptanceCriteria'}
        if ~any(strcmp(set{1}.CustomAttributeNames,attribute{1}))
            addAttribute(set{1},attribute{1},'Edit');
        end
    end
    if any(strcmp(set{1}.CustomAttributeNames,'MILS_Coverage'))
        deleteAttribute(set{1},'MILS_Coverage','Force',true);
    end
end
for k=1:numel(catalog)
    item=catalog(k);
    req=find(rs,'Type','Requirement','Id',item.Id);
    if isempty(req), req=add(rs,'Id',item.Id,'Summary',item.Summary); end
    req.Type='Functional';
    req.Summary=item.Summary;
    req.Description=item.ExpectedBehavior;
    req.Rationale=item.Rationale;
    req.Keywords={'draft','flight-functional',lower(item.Group)};
    setAttribute(req,'Equipment',item.Equipment);
    setAttribute(req,'OperatingMode',item.Mode);
    setAttribute(req,'Trigger',item.Trigger);
    setAttribute(req,'AcceptanceCriteria',item.AcceptanceCriteria);
    previous=find(alias,'Type','Requirement','Id',item.FlightAlias);
    if ~isempty(previous)
        previous.Type='Informational';
        previous.Summary=req.Summary;
        previous.Description=req.Description;
        previous.Keywords={'functional-alias'};
        setAttribute(previous,'Equipment',item.Equipment);
        setAttribute(previous,'OperatingMode',item.Mode);
        setAttribute(previous,'Trigger',item.Trigger);
        setAttribute(previous,'AcceptanceCriteria',item.AcceptanceCriteria);
        relate(previous,req,['Functional ID mapping: ' item.FlightAlias ' / ' item.Id]);
    end
    for j=1:numel(item.BusComponents)
        component=resolveComponent(bus.Architecture,item.BusComponents{j});
        relate(component,req,['Flight function allocation: ' item.Id ' / ' item.BusComponents{j}]);
    end
    for j=1:numel(item.ModelSIDs)
        h=Simulink.ID.getHandle(item.ModelSIDs{j});
        relate(h,req,['Flight analysis scope: ' item.Id ' / ' item.ModelSIDs{j}]);
    end
end
save(rs);
save(alias);
sets=slreq.find('Type','LinkSet');
for k=1:numel(sets), save(sets(k)); end
% Replace only our previous generated requirement text. Keep user notes,
% inline algorithm source, diagrams and all existing requirement IDs/links.
for k=1:numel(models)
    blocks=find_system(models{k},'LookUnderMasks','all','FollowLinks','off','Type','Block');
    for j=1:numel(blocks)
        if ~strcmp(get_param(blocks{j},'LinkStatus'),'none'), continue; end
        set_param(blocks{j},'Description',cleanGenerated(get_param(blocks{j},'Description')));
    end
    clearOldNotes(models{k});
end
clearArchitectureDescriptions(bus.Architecture);
clearArchitectureDescriptions(architecture.Architecture);
clearOldNotes('SatelliteBusArchitecture');
clearOldNotes('SatelliteArchitecture');
descriptions=containers.Map('KeyType','char','ValueType','char');
notes=containers.Map('KeyType','char','ValueType','char');
for k=1:numel(catalog)
    item=catalog(k);
    targets={};
    for j=1:numel(item.BusComponents)
        c=resolveComponent(bus.Architecture,item.BusComponents{j});
        targets{end+1}=getfullname(c.SimulinkHandle); %#ok<AGROW>
    end
    for j=1:numel(targets)
        target=targets{j};
        if ~isKey(descriptions,target), descriptions(target)=''; notes(target)=''; end
        descriptions(target)=[descriptions(target) sprintf('%s [実機機能 / Draft]\n%s\n期待動作: %s\n判定: %s\nMILS対応: %s（実機検証未完了）\n\n', ...
            item.Id,item.Summary,item.ExpectedBehavior,item.AcceptanceCriteria,item.Coverage)];
        notes(target)=[notes(target) item.Id ': ' item.Summary newline];
    end
end
keys=descriptions.keys;
for k=1:numel(keys)
    target=keys{k};
    previous=cleanGenerated(get_param(target,'Description'));
    set_param(target,'Description',sprintf('%s\n\n[Spacecraft flight functional requirements]\n%s',previous,descriptions(target)));
    if strcmp(get_param(target,'BlockType'),'SubSystem') && ...
            any(strcmp(get_param(target,'SFBlockType'),{'','NONE'}))
        addNote(target,sprintf('実機の機能・期待動作 / Draft\n%s詳細: Descriptionと要求リンク。分析モデルは部分対応。',notes(target)));
    end
end
for k=1:numel(models)
    save_system(models{k});
end
addNote('SatelliteBusArchitecture',['実機機能構成と要求割当 / Draft' newline ...
    sprintf('正本: SatelliteRequirements.slreqx。%d件の機能・制御・期待動作。',numel(catalog)) newline ...
    '各コンポーネントから要求を参照。TBD/暫定値と未実装・部分対応を明記。']);
addNote('SatelliteArchitecture',['MILS実装対応アーキテクチャ / 分析用' newline ...
    '実機機能構成: SatelliteBusArchitecture。機能要求: SatelliteRequirements.slreqx。' newline ...
    '実装・検証資料: SatelliteMILSVerification.slreqx。']);
save_system('SatelliteBusArchitecture');
save_system('SatelliteArchitecture');
trace=cell(numel(catalog),7);
for k=1:numel(catalog)
    item=catalog(k);
    trace(k,:)={item.Id,item.Group,item.Equipment,item.Mode,item.Coverage, ...
        strjoin(string(item.BusComponents),';'),strjoin(string(item.ModelSIDs),';')};
end
writetable(cell2table(trace,'VariableNames',{'Id','Subsystem','Equipment','Mode', ...
    'MILS_Coverage','FunctionAllocation','RelatedModelSIDs'}), ...
    fullfile(root,'requirements','flight-traceability.csv'));
fprintf('Updated %d real-spacecraft functional requirements; legacy model specs retained.\n',numel(catalog));
updateImplementedFunctionComments();
end

function relate(sourceElement,req,marker)
existing=inLinks(req);
if ~isempty(existing) && any(strcmp({existing.Description},marker)), return; end
link=slreq.createLink(sourceElement,req);
link.Type='Relate';
link.Description=marker;
end

function component=resolveComponent(architecture,path)
parts=strsplit(path,'/');
for k=1:numel(parts)
    component=architecture.getComponent(parts{k});
    architecture=component.Architecture;
end
end

function text=cleanGenerated(text)
for marker={'[Satellite functional requirements]','[Spacecraft flight functional requirements]'}
    start=strfind(text,marker{1});
    if isempty(start), continue; end
    first=start(1);
    tail=text(first+numel(marker{1}):end);
    next=regexp(tail,'\n\[[^\]\n]+\]','once');
    if isempty(next), text=strtrim(text(1:first-1));
    else, text=[strtrim(text(1:first-1)) newline tail(next+1:end)];
    end
end
end

function clearOldNotes(model)
handles=find_system(model,'LookUnderMasks','all','FollowLinks','off', ...
    'FindAll','on','Type','annotation');
for k=1:numel(handles)
    note=get_param(handles(k),'Object');
    if strcmp(note.Tag,'SatelliteFunctionalRequirements'), delete(note); end
end
end

function clearArchitectureDescriptions(architecture)
for c=architecture.Components
    set_param(c.SimulinkHandle,'Description',cleanGenerated(get_param(c.SimulinkHandle,'Description')));
    if ~c.isReference, clearArchitectureDescriptions(c.Architecture); end
end
end

function addNote(scope,text)
note=Simulink.Annotation(scope,text);
note.Tag='SatelliteFunctionalRequirements';
note.Interpreter='off';
blocks=find_system(scope,'SearchDepth',1,'Type','Block');
bottom=0;
for k=2:numel(blocks), p=get_param(blocks{k},'Position'); bottom=max(bottom,p(4)); end
note.Position=[25 bottom+70];
end
