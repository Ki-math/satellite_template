function satelliteScenarioSink(block)
%SATELLITESCENARIOSINK Simulation-only Level-2 MATLAB S-function replay sink.
% Parameters: sample period [s], epoch [UTC Julian date], display enabled.
block.NumDialogPrms=3;
block.DialogPrmsTunable={'Nontunable','Nontunable','Nontunable'};
block.NumInputPorts=2;
block.NumOutputPorts=0;
block.SetPreCompInpPortInfoToDynamic;
widths=[13 6];
for k=1:2
    block.InputPort(k).Dimensions=widths(k);
    block.InputPort(k).DatatypeID=0;
    block.InputPort(k).Complexity='Real';
    block.InputPort(k).SamplingMode='Sample';
    block.InputPort(k).DirectFeedthrough=true;
end
block.SampleTimes=[block.DialogPrm(1).Data 0];
block.SimStateCompliance='DisallowSimState';
block.RegBlockMethod('CheckParameters',@checkParameters);
block.RegBlockMethod('Start',@start);
block.RegBlockMethod('Outputs',@collect);
block.RegBlockMethod('Terminate',@finish);
end

function checkParameters(block)
validateattributes(block.DialogPrm(1).Data,{'double'},{'scalar','positive','finite'});
validateattributes(block.DialogPrm(2).Data,{'double'},{'scalar','finite'});
validateattributes(block.DialogPrm(3).Data,{'double','logical'},{'scalar','binary'});
end

function start(block)
record=struct('n',0,'samples',zeros(1024,20));
buffer('put',block.BlockHandle,record);
end

function collect(block)
if ~block.DialogPrm(3).Data
    return
end
record=buffer('get',block.BlockHandle);
t=block.CurrentTime;
if record.n>0 && t<=record.samples(record.n,1)
    return
end
record.n=record.n+1;
if record.n>size(record.samples,1)
    record.samples(end+1024,20)=0;
end
record.samples(record.n,:)=[t block.InputPort(1).Data(:)' block.InputPort(2).Data(:)'];
buffer('put',block.BlockHandle,record);
end

function finish(block)
record=buffer('take',block.BlockHandle);
if isempty(record) || record.n<2 || ~block.DialogPrm(3).Data
    return
end
data=record.samples(1:record.n,:);
scene=createMILSScenario(data(:,1),data(:,2:14),data(:,15:20), ...
    block.DialogPrm(2).Data,true);
% Keep the scenario alive and expose the public viewer controls for replay.
assignin('base','satelliteMILSScenario',scene);
end

function record=buffer(action,key,record)
persistent records
if isempty(records)
    records=containers.Map('KeyType','double','ValueType','any');
end
switch action
    case 'put'
        records(key)=record;
    case 'get'
        record=records(key);
    case 'take'
        record=[];
        if isKey(records,key)
            record=records(key);
            remove(records,key);
        end
end
end
