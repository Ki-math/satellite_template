function report=auditModelWiring(model,repair)
%AUDITMODELWIRING Check every subsystem for missing ports and signal stubs.
% repair=true removes destination-less leaves only. Physical junction
% segments are preserved; all conserving ports are checked for attachment.
if nargin<2, repair=false; end
scopes=unique([{char(model)};find_system(model,'LookUnderMasks','all', ...
    'FollowLinks','off','BlockType','SubSystem')],'stable');
missing={}; dangling={}; removed=0;
for k=1:numel(scopes)
    scope=scopes{k};
    blocks=find_system(scope,'SearchDepth',1,'Type','Block');
    physical=false;
    for j=2:numel(blocks)
        h=get_param(blocks{j},'PortHandles');
        physical=physical || ~isempty(h.LConn) || ~isempty(h.RConn);
        for type={'Inport','Outport','LConn','RConn'}
            ports=h.(type{1});
            for n=1:numel(ports)
                if get_param(ports(n),'Line')<0
                    missing(end+1,:)={Simulink.ID.getSID(blocks{j}), ...
                        get_param(blocks{j},'Name'),type{1},n}; %#ok<AGROW>
                end
            end
        end
    end
    if physical, continue; end
    while true
        lines=find_system(scope,'SearchDepth',1,'FindAll','on','Type','line');
        remove=[];
        for j=1:numel(lines)
            line=lines(j);
            noDestination=isempty(get_param(line,'LineChildren')) && ...
                all(get_param(line,'DstPortHandle')<0);
            noSource=get_param(line,'LineParent')<0 && get_param(line,'SrcPortHandle')<0;
            if noDestination
                if repair
                    remove=line; break
                else
                    dangling(end+1,:)={scope,line,'NoDestination'}; %#ok<AGROW>
                end
            elseif noSource
                dangling(end+1,:)={scope,line,'NoSource'}; %#ok<AGROW>
            end
        end
        if isempty(remove), break; end
        delete_line(remove);
        removed=removed+1;
    end
end
if isempty(missing)
    missing=cell(0,4);
end
if isempty(dangling)
    dangling=cell(0,3);
end
report.MissingPorts=cell2table(missing,'VariableNames',{'SID','Block','PortType','Port'});
report.DanglingLines=cell2table(dangling,'VariableNames',{'Scope','Line','Issue'});
report.RemovedLines=removed;
if repair
    final=auditModelWiring(model,false);
    report.MissingPorts=final.MissingPorts;
    report.DanglingLines=final.DanglingLines;
end
report.Passed=isempty(report.MissingPorts) && isempty(report.DanglingLines);
end
