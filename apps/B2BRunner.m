classdef B2BRunner
%B2BRUNNER Compare all logs from sequential closed-loop MILS and SILS runs.
% Reference blocks in the host model (including its subsystems) are detected
% automatically. SimulationInput applies temporary modes without saving models.
methods (Static)
    function info=inspect(model)
        open_system(model);
        [~,name]=fileparts(model);
        info.Model=name;
        info.ReferenceBlocks=find_system(name,'LookUnderMasks','all', ...
            'FollowLinks','off','BlockType','ModelReference');
        assert(~isempty(info.ReferenceBlocks),'B2B:NoReference','No Model Reference block was found.');
    end
    function settings=defaults(model)
        info=B2BRunner.inspect(model);
        duration=slResolve(get_param(info.Model,'StopTime'),info.Model);
        root=fileparts(fileparts(mfilename('fullpath')));
        settings=struct('Model',get_param(info.Model,'FileName'), ...
            'StopTime',double(duration),'AbsoluteTolerance',1e-9,'RelativeTolerance',1e-8, ...
            'TimeTolerance',0,'Inputs',[],'Variables',struct, ...
            'OutputDirectory',fullfile(root,'work','b2b'));
        if strcmp(info.Model,'SatelliteMILS')
            settings.Variables.showSatelliteScenario=false;
            settings.Variables.cfg=MILSWorkflow.configuration();
        end
    end
    function report=run(settings,status)
        if nargin<2, status=@(~)[]; end
        info=B2BRunner.inspect(settings.Model);
        base=B2BRunner.defaults(settings.Model);
        fields=fieldnames(base);
        for k=1:numel(fields)
            if ~isfield(settings,fields{k}), settings.(fields{k})=base.(fields{k}); end
        end
        validateattributes(settings.StopTime,{'double'},{'scalar','positive','finite'});
        validateattributes(settings.AbsoluteTolerance,{'double'},{'scalar','nonnegative','finite'});
        validateattributes(settings.RelativeTolerance,{'double'},{'scalar','nonnegative','finite'});
        assert(settings.TimeTolerance==0,'B2B:TimeTolerance','Closed-loop B2B uses identical timestamps (TimeTolerance=0).');
        assert(isstruct(settings.Variables) && isscalar(settings.Variables),'B2B:Variables','Variables must be a scalar struct.');
        assert(isempty(settings.Inputs) || isa(settings.Inputs,'Simulink.SimulationData.Dataset'), ...
            'B2B:Inputs','Inputs must be a Dataset or empty.');
        blocks=info.ReferenceBlocks;
        % An explicit subset is useful to isolate one flight-software component.
        if isfield(settings,'ReferenceBlocks') && ~isempty(settings.ReferenceBlocks)
            blocks=cellstr(settings.ReferenceBlocks);
            assert(all(ismember(blocks,info.ReferenceBlocks)),'B2B:Reference','Invalid reference block selection.');
        end
        settings.ReferenceBlocks=blocks;
        stamp=char(datetime('now','Format','yyyyMMdd_HHmmss_SSS'));
        folder=fullfile(settings.OutputDirectory,stamp); mkdir(folder);
        if ~isfield(settings,'RandomState'), settings.RandomState=rng; end
        save(fullfile(folder,'case.mat'),'settings');
        randomState=rng; clean=onCleanup(@()rng(randomState));
        in=Simulink.SimulationInput(info.Model);
        in=in.setModelParameter('StopTime',sprintf('%.17g',settings.StopTime), ...
            'SimulationMode','normal','SignalLogging','on', ...
            'SignalLoggingName','logsout','SignalLoggingSaveFormat','Dataset');
        if ~isempty(settings.Inputs), in=in.setExternalInput(settings.Inputs); end
        fields=fieldnames(settings.Variables);
        for k=1:numel(fields), in=in.setVariable(fields{k},settings.Variables.(fields{k})); end
        mils=in; sils=in;
        for k=1:numel(blocks)
            mils=mils.setBlockParameter(blocks{k},'SimulationMode','Normal');
            sils=sils.setBlockParameter(blocks{k},'SimulationMode','Software-in-the-loop (SIL)');
        end
        try
            status('1/3 MILS: running the closed-loop model');
            rng(settings.RandomState); normalOut=sim(mils);
            if isfield(settings.Variables,'cfg'), normalOut=normalOut.setUserData(settings.Variables.cfg); end
            assert(ismember('logsout',normalOut.who),'B2B:NoLogs','Enable signal logging in the MILS model.');
            % Save the completed stage, even if SIL compilation later fails.
            save(fullfile(folder,'mils.mat'),'normalOut','-v7.3');
            status('2/3 SILS: building and running referenced flight software');
            rng(settings.RandomState); silOut=sim(sils);
            if isfield(settings.Variables,'cfg'), silOut=silOut.setUserData(settings.Variables.cfg); end
            status('3/3 Comparing all logged signals');
            report=B2BRunner.compare(normalOut.logsout,silOut.logsout,settings);
            report.NormalOutput=normalOut; report.SILOutput=silOut;
            report.Settings=settings; report.ArtifactFolder=folder;
            report.ReferenceModel=cellfun(@(b)get_param(b,'ModelName'),blocks,'UniformOutput',false);
            report.SDIRunIDs=[Simulink.sdi.createRun([info.Model ' MILS ' stamp],'vars',normalOut.logsout), ...
                Simulink.sdi.createRun([info.Model ' SILS ' stamp],'vars',silOut.logsout)];
            diffResult=B2BRunner.compareSDI(report);
            report.SDIStatus=string(diffResult.Status);
            report.SDISummary=diffResult.Summary;
            counts=struct2array(report.SDISummary);
            report.Passed=report.Passed && strcmpi(report.SDIStatus,"Completed") && ...
                report.SDISummary.WithinTolerance>0 && ...
                sum(counts)==report.SDISummary.WithinTolerance;
            report.Summary=table(string(info.Model),settings.StopTime,height(report.Channels), ...
                sum(report.Channels.Passed),report.Passed,report.SDIStatus, ...
                'VariableNames',{'Model','Duration_s','Channels','PassedChannels','Passed','SDIStatus'});
            save(fullfile(folder,'results.mat'),'report','-v7.3');
            writetable(report.Channels,fullfile(folder,'channels.csv'));
            writetable(report.Summary,fullfile(folder,'summary.csv'));
            result='FAIL'; if report.Passed, result='PASS'; end
            status(sprintf('%s: %d/%d channels within tolerance. Results: %s', ...
                result,sum(report.Channels.Passed),height(report.Channels),folder));
        catch exception
            fid=fopen(fullfile(folder,'error.txt'),'w');
            if fid~=-1, fprintf(fid,'%s',getReport(exception,'extended','hyperlinks','off')); fclose(fid); end
            rethrow(exception)
        end
        clear clean
    end
    function report=compare(normal,sil,settings)
        % Strict matching prevents absent, renamed, or differently shaped logs
        % from silently disappearing through an intersection of signal names.
        assert(isa(normal,'Simulink.SimulationData.Dataset') && isa(sil,'Simulink.SimulationData.Dataset'), ...
            'B2B:Dataset','Both runs must produce a logged Dataset.');
        names=normal.getElementNames; other=sil.getElementNames;
        assert(~isempty(names),'B2B:EmptyLogs','No logged signals were produced.');
        assert(all(~cellfun(@isempty,names)) && numel(unique(names))==numel(names), ...
            'B2B:Names','Logged signals need unique, nonempty names.');
        assert(isequal(sort(names),sort(other)),'B2B:MissingSignal','MILS and SILS logged signal sets differ.');
        rows=table; traces=struct('Time',{},'Normal',{},'SIL',{},'Limit',{},'Channel',{});
        for signalIndex=1:numel(names)
            a=flatten(normal.get(names{signalIndex}),names{signalIndex});
            b=flatten(sil.get(names{signalIndex}),names{signalIndex});
            assert(~isempty(a) && isequal({a.Name},{b.Name}),'B2B:Structure','Signal structures differ.');
            for leaf=1:numel(a)
                assert(isequal(size(a(leaf).Data),size(b(leaf).Data)) && ...
                    isequal(a(leaf).ChannelShape,b(leaf).ChannelShape) && strcmp(a(leaf).DataType,b(leaf).DataType), ...
                    'B2B:Dimensions','Signal dimensions or data types differ: %s.',a(leaf).Name);
                assert(isequal(a(leaf).Time,b(leaf).Time),'B2B:Time', ...
                    'Timestamps differ: %s. No time shift or interpolation is allowed.',a(leaf).Name);
                for col=1:size(a(leaf).Data,2)
                    av=a(leaf).Data(:,col); bv=b(leaf).Data(:,col);
                    at=settings.AbsoluteTolerance; rt=settings.RelativeTolerance;
                    if a(leaf).Logical, at=0; rt=0; end
                    limit=max(at,rt*abs(av)); delta=abs(bv-av);
                    finite=isfinite(av)&isfinite(bv);
                    delta(~finite)=Inf;
                    matched=finite & delta<=limit;
                    ratio=delta./limit; ratio(delta==0 & limit==0)=0; ratio(~finite)=Inf;
                    failed=find(~matched,1); first=NaN;
                    if ~isempty(failed), first=a(leaf).Time(failed); end
                    channel=string(sprintf('%s[%d]',a(leaf).Name,col));
                    row=table(channel,numel(av),100*mean(matched),at,rt,max(delta), ...
                        sqrt(mean(delta.^2)),max(ratio),first,all(matched), ...
                        'VariableNames',{'Channel','Samples','MatchPercent','AbsTolerance','RelTolerance', ...
                        'MaxAbsDifference','RMSDifference','MaxToleranceRatio','FirstFailureTime','Passed'});
                    rows=[rows;row]; %#ok<AGROW>
                    traces(end+1)=struct('Time',a(leaf).Time,'Normal',av,'SIL',bv,'Limit',limit,'Channel',channel); %#ok<AGROW>
                end
            end
        end
        assert(height(rows)>0,'B2B:EmptyLogs','No numeric channels were logged.');
        report=struct('Channels',rows,'Traces',traces,'Passed',all(rows.Passed));
    end
    function result=compareSDI(report)
        result=Simulink.sdi.compareRuns(report.SDIRunIDs(1),report.SDIRunIDs(2), ...
            'Align',Simulink.sdi.AlignType.SignalName, ...
            'AbsTol',report.Settings.AbsoluteTolerance,'RelTol',report.Settings.RelativeTolerance, ...
            'TimeTol',0,'Time','MustMatch','DataType','MustMatch','StartStop','MustMatch');
    end
    function openSDI(report)
        % Reimport saved logs so that a saved report also works in a new session.
        report.SDIRunIDs=[Simulink.sdi.createRun('MILS baseline','vars',report.NormalOutput.logsout), ...
            Simulink.sdi.createRun('SILS comparison','vars',report.SILOutput.logsout)];
        B2BRunner.compareSDI(report);
        Simulink.sdi.view(Simulink.sdi.GUITabType.CompareRuns);
    end
end
end

function leaves=flatten(value,name)
leaves=struct('Name',{},'Time',{},'Data',{},'Logical',{},'DataType',{},'ChannelShape',{});
if isa(value,'Simulink.SimulationData.Signal')
    leaves=flatten(value.Values,name);
elseif isa(value,'timeseries')
    assert((isnumeric(value.Data)||islogical(value.Data)) && isreal(value.Data), ...
        'B2B:UnsupportedType','Only real numeric/logical timeseries and buses thereof are supported.');
    if isa(value.Data,'uint64') || isa(value.Data,'int64')
        assert(all(abs(double(value.Data))<flintmax,'all'),'B2B:IntegerRange', ...
            '64-bit integer values outside the exact double range are not supported.');
    end
    assert(~isempty(value.Data) && ~isempty(value.Time) && all(isfinite(value.Time)) && all(diff(value.Time)>0), ...
        'B2B:Time','Empty, nonfinite or non-increasing output time.');
    shape=size(value.Data);
    if value.IsTimeFirst
        data=reshape(value.Data,numel(value.Time),[]); shape=shape(2:end);
    else
        data=reshape(value.Data,[],numel(value.Time))'; shape=shape(1:end-1);
    end
    leaves=struct('Name',name,'Time',value.Time(:),'Data',double(data), ...
        'Logical',~isfloat(value.Data),'DataType',class(value.Data),'ChannelShape',shape);
elseif isstruct(value)
    fields=sort(fieldnames(value));
    for j=1:numel(value)
        for k=1:numel(fields)
            child=flatten(value(j).(fields{k}),sprintf('%s.%s{%d}',name,fields{k},j));
            leaves=[leaves child]; %#ok<AGROW>
        end
    end
else
    error('B2B:UnsupportedType','Unsupported logged output type: %s.',class(value));
end
end
