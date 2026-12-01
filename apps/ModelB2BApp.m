classdef ModelB2BApp < handle
%MODELB2BAPP One model, sequential MILS/SILS execution, logged-signal comparison.
properties (SetAccess=private)
    UIFigure
    LastReport=[]
end
properties (Access=private)
    ModelField
    StopField
    AbsField
    RelField
    ResultTable
    TraceAxes
    ErrorAxes
    StatusLabel
    RunButton
    SDIButton
    Configuration
    Busy=false
end
methods
    function app=ModelB2BApp(model)
        app.createUI();
        if nargin<1, model='SatelliteMILS'; end
        [~,~,ext]=fileparts(model);
        if strcmpi(ext,'.mat'), app.loadCase(model); else, app.selectModel(model); end
    end
    function delete(app)
        if ~isempty(app.UIFigure) && isvalid(app.UIFigure), delete(app.UIFigure); end
    end
    function loadCase(app,file)
        data=load(file,'settings');
        app.selectModel(data.settings.Model);
        app.Configuration=data.settings;
        app.StopField.Value=data.settings.StopTime;
        app.AbsField.Value=data.settings.AbsoluteTolerance;
        app.RelField.Value=data.settings.RelativeTolerance;
    end
    function report=runComparison(app)
        assert(~app.Busy,'B2B:Busy','A comparison is already running.');
        app.Busy=true;
        app.RunButton.Enable='off'; app.SDIButton.Enable='off';
        clean=onCleanup(@()app.finish());
        app.LastReport=[]; app.ResultTable.Data=table;
        cla(app.TraceAxes); cla(app.ErrorAxes);
        settings=app.Configuration;
        if ~strcmp(settings.Model,app.ModelField.Value)
            settings=B2BRunner.defaults(app.ModelField.Value);
        end
        settings.StopTime=app.StopField.Value;
        settings.AbsoluteTolerance=app.AbsField.Value;
        settings.RelativeTolerance=app.RelField.Value;
        try
            report=B2BRunner.run(settings,@(message)app.progress(message));
            app.LastReport=report;
            app.ResultTable.Data=report.Channels;
            app.SDIButton.Enable='on'; app.showTrace(1);
        catch exception
            app.progress(['ERROR: ' exception.message]);
            rethrow(exception)
        end
        clear clean
    end
end
methods (Access=private)
    function createUI(app)
        app.UIFigure=uifigure('Name','MILS / SILS Log Comparison', ...
            'Position',[80 80 1200 780],'CloseRequestFcn',@(~,~)app.close());
        main=uigridlayout(app.UIFigure,[5 1]); main.RowHeight={46,46,'1x','1x',42};
        toolbar=uigridlayout(main,[1 4]); toolbar.ColumnWidth={110,'1x',100,130};
        uilabel(toolbar,'Text','MILS model');
        app.ModelField=uieditfield(toolbar,'text','ValueChangedFcn', ...
            @(~,~)app.guarded(@()app.selectModel(app.ModelField.Value)));
        uibutton(toolbar,'Text','Browse','ButtonPushedFcn',@(~,~)app.guarded(@()app.browse()));
        app.RunButton=uibutton(toolbar,'Text','Run','FontWeight','bold', ...
            'ButtonPushedFcn',@(~,~)app.guarded(@()app.runComparison()));
        options=uigridlayout(main,[1 7]); options.ColumnWidth={95,90,95,100,95,100,'1x'};
        uilabel(options,'Text','Stop time [s]');
        app.StopField=uieditfield(options,'numeric','Limits',[eps Inf],'Value',300);
        uilabel(options,'Text','Absolute tol.');
        app.AbsField=uieditfield(options,'numeric','Limits',[0 Inf],'Value',1e-9);
        uilabel(options,'Text','Relative tol.');
        app.RelField=uieditfield(options,'numeric','Limits',[0 Inf],'Value',1e-8);
        app.SDIButton=uibutton(options,'Text','Open SDI comparison','Enable','off', ...
            'ButtonPushedFcn',@(~,~)app.guarded(@()B2BRunner.openSDI(app.LastReport)));
        app.ResultTable=uitable(main,'CellSelectionCallback',@(~,event)app.selection(event));
        plots=uigridlayout(main,[1 2]);
        app.TraceAxes=uiaxes(plots); app.ErrorAxes=uiaxes(plots);
        app.StatusLabel=uilabel(main,'Text','Select a MILS model, then Run.','WordWrap','on');
    end
    function selectModel(app,model)
        assert(~app.Busy,'B2B:Busy','Wait for the current run to finish.');
        app.Configuration=B2BRunner.defaults(model);
        app.ModelField.Value=app.Configuration.Model;
        app.StopField.Value=app.Configuration.StopTime;
        app.LastReport=[]; app.ResultTable.Data=table; app.SDIButton.Enable='off';
        cla(app.TraceAxes); cla(app.ErrorAxes);
        app.progress('Ready: Run executes MILS, SILS, then compares all logged signals.');
    end
    function browse(app)
        [file,folder]=uigetfile('*.slx','Select MILS model');
        if ~isequal(file,0), app.selectModel(fullfile(folder,file)); end
    end
    function showTrace(app,index)
        trace=app.LastReport.Traces(index);
        plot(app.TraceAxes,trace.Time,[trace.Normal trace.SIL]);
        legend(app.TraceAxes,{'MILS','SILS'}); grid(app.TraceAxes,'on');
        title(app.TraceAxes,trace.Channel,'Interpreter','none'); xlabel(app.TraceAxes,'Time [s]');
        plot(app.ErrorAxes,trace.Time,[abs(trace.SIL-trace.Normal) trace.Limit]);
        legend(app.ErrorAxes,{'Absolute difference','Tolerance'}); grid(app.ErrorAxes,'on');
        xlabel(app.ErrorAxes,'Time [s]');
    end
    function selection(app,event)
        if ~isempty(event.Indices) && ~isempty(app.LastReport), app.showTrace(event.Indices(1)); end
    end
    function progress(app,message)
        app.StatusLabel.Text=message; drawnow;
    end
    function finish(app)
        app.Busy=false;
        if isvalid(app.UIFigure), app.RunButton.Enable='on'; end
    end
    function close(app)
        if app.Busy, app.progress('Simulation is running. Close after completion.'); else, delete(app); end
    end
    function guarded(app,callback)
        try
            callback();
        catch exception
            app.StatusLabel.Text=['ERROR: ' exception.message];
            uialert(app.UIFigure,exception.message,'B2B comparison');
        end
    end
end
end
