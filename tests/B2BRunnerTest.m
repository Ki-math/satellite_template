classdef B2BRunnerTest < matlab.unittest.TestCase
    % Comparison semantics independent of the satellite dynamics.
    methods (Test)
        function reorderedLogsMatch(test)
            a=logs([1;2]);
            a=a.addElement(timeseries([3;4],[0;1]),'second');
            b=Simulink.SimulationData.Dataset;
            b=b.addElement(timeseries([3;4],[0;1]),'second');
            b=b.addElement(timeseries([1;2],[0;1]),'signal');
            result=B2BRunner.compare(a,b,settings());
            test.verifyTrue(result.Passed);
            test.verifyEqual(result.Channels.MatchPercent,[100;100]);
        end
        function differenceIsReported(test)
            result=B2BRunner.compare(logs([1;2]),logs([1;2.5]),settings());
            test.verifyFalse(result.Passed);
            test.verifyEqual(result.Channels.MatchPercent,50);
            test.verifyEqual(result.Channels.FirstFailureTime,1);
            test.verifyEqual(result.Channels.MaxAbsDifference,0.5);
        end
        function tolerancesUseMaximum(test)
            s=settings(); s.AbsoluteTolerance=0.1; s.RelativeTolerance=0.1;
            result=B2BRunner.compare(logs([1;1]),logs([1;1.15]),s);
            test.verifyFalse(result.Passed); % max(0.1,0.1), not their sum.
        end
        function integerMustMatch(test)
            s=settings(); s.AbsoluteTolerance=10;
            result=B2BRunner.compare(logs(int32([1;2])),logs(int32([1;3])),s);
            test.verifyFalse(result.Passed);
        end
        function nonfiniteFails(test)
            result=B2BRunner.compare(logs([1;NaN]),logs([1;NaN]),settings());
            test.verifyFalse(result.Passed);
            test.verifyEqual(result.Channels.MatchPercent,50);
            test.verifyEqual(result.Channels.MaxAbsDifference,Inf);
        end
        function matrixShapeMismatchErrors(test)
            a=Simulink.SimulationData.Dataset;
            a=a.addElement(timeseries(zeros(2,3,4),0:3),'matrix');
            b=Simulink.SimulationData.Dataset;
            b=b.addElement(timeseries(zeros(3,2,4),0:3),'matrix');
            test.verifyError(@()B2BRunner.compare(a,b,settings()),'B2B:Dimensions');
        end
        function missingSignalErrors(test)
            test.verifyError(@()B2BRunner.compare(logs([1;2]), ...
                Simulink.SimulationData.Dataset,settings()),'B2B:MissingSignal');
        end
        function timeShiftErrors(test)
            b=Simulink.SimulationData.Dataset;
            b=b.addElement(timeseries([1;2],[0.01;1.01]),'signal');
            test.verifyError(@()B2BRunner.compare(logs([1;2]),b,settings()),'B2B:Time');
        end
        function dataTypeErrors(test)
            test.verifyError(@()B2BRunner.compare(logs([1;2]),logs(single([1;2])), ...
                settings()),'B2B:Dimensions');
        end
        function emptyLogsErrors(test)
            a=Simulink.SimulationData.Dataset;
            test.verifyError(@()B2BRunner.compare(a,a,settings()),'B2B:EmptyLogs');
        end
        function duplicateNamesErrors(test)
            a=logs([1;2]); a=a.addElement(timeseries([3;4],[0;1]),'signal');
            test.verifyError(@()B2BRunner.compare(a,a,settings()),'B2B:Names');
        end
    end
end

function ds=logs(values)
ds=Simulink.SimulationData.Dataset;
ds=ds.addElement(timeseries(values,[0;1]),'signal');
end

function s=settings()
s=struct('AbsoluteTolerance',1e-9,'RelativeTolerance',1e-8);
end
