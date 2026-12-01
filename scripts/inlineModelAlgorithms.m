function inlineModelAlgorithms()
%INLINEMODELALGORITHMS Embed complete algorithms in MATLAB Function blocks.
% Editable source files live in resources/model-algorithms. They are copied
% into chart Script; the simulation does not call those files at runtime.
% Block IDs, interfaces, scheduling, diagrams and requirements are retained.
root=fileparts(fileparts(mfilename('fullpath')));
folder=fullfile(root,'resources','model-algorithms');
manifest=jsondecode(fileread(fullfile(folder,'manifest.json')));
models={'MagnetorquerControl','SatelliteGNC','SatelliteMILS'};
for k=1:numel(models), open_system(models{k}); end
for k=1:numel(manifest)
    path=Simulink.ID.getFullName(manifest(k).SID);
    chart=find(sfroot,'-isa','Stateflow.EMChart','Path',path);
    assert(isscalar(chart),'Satellite:InlineChart','Missing/ambiguous chart %s.',path);
    code=fileread(fullfile(folder,manifest(k).File));
    assert(isempty(regexp(code,'(?:SpacecraftAlgorithms|WheelAlgorithms|PowerBusAlgorithms)\.','once')), ...
        'Satellite:InlineDependency','Block source still calls an external algorithm helper.');
    chart.Script=code;
    description=get_param(path,'Description');
    marker='[Inline algorithm implementation]';
    location=strfind(description,marker);
    if ~isempty(location), description=strtrim(description(1:location(1)-1)); end
    description=sprintf('%s\n\n%s\n処理・式・分岐・状態保持は、このブロックのコード内で説明しています。\n詳細解説: docs/matlab-function-implementation.md\n編集用コード: resources/model-algorithms/%s', ...
        description,marker,manifest(k).File);
    set_param(path,'Description',description);
end
for k=1:numel(models), save_system(models{k}); end
fprintf('Embedded %d complete MATLAB Function algorithms.\n',numel(manifest));
end
