function initializeProjectWorkspace
%INITIALIZEPROJECTWORKSPACE Create folders for locally generated results.
% Shared project files contain source models and teaching material only.
project=currentProject;
folders={fullfile(project.RootFolder,'work'), ...
    project.SimulinkCacheFolder,project.SimulinkCodeGenFolder};
for k=1:numel(folders)
    if ~isfolder(folders{k}), mkdir(folders{k}); end
end
end
