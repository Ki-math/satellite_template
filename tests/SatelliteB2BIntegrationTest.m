classdef SatelliteB2BIntegrationTest < matlab.unittest.TestCase
    % Short real SIL smoke test; the GUI supports longer closed-loop cases.
    methods (TestMethodSetup)
        function useProjectRootForBuild(test)
            root=fileparts(fileparts(mfilename('fullpath')));
            test.applyFixture(matlab.unittest.fixtures.CurrentFolderFixture(root));
        end
    end
    methods (Test)
        function bothReferencesUseSILAndRestoreState(test)
            settings=B2BRunner.defaults('SatelliteMILS');
            settings.StopTime=2;
            info=B2BRunner.inspect(settings.Model);
            before=cellfun(@(b)get_param(b,'SimulationMode'),info.ReferenceBlocks,'UniformOutput',false);
            dirty=get_param(info.Model,'Dirty');
            logging=get_param(info.Model,'SignalLoggingName');
            random=rng;
            report=B2BRunner.run(settings,@disp);
            after=cellfun(@(b)get_param(b,'SimulationMode'),info.ReferenceBlocks,'UniformOutput',false);
            test.verifyTrue(report.Passed);
            test.verifyEqual(height(report.Channels),99);
            test.verifyEqual(report.NormalOutput.logsout.numElements,34);
            test.verifyEqual(report.SILOutput.logsout.numElements,34);
            test.verifyEqual(sort(string(report.ReferenceModel)),sort(["SatelliteGNC";"MagnetorquerControl"]));
            test.verifyEqual(after,before);
            test.verifyEqual(get_param(info.Model,'Dirty'),dirty);
            test.verifyEqual(get_param(info.Model,'SignalLoggingName'),logging);
            test.verifyEqual(rng,random);
        end
    end
end
