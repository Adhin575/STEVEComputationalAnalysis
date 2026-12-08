function report = phase17D12I_check()
% PHASE17D12I_CHECK  Read-only source and data-handoff audit for STEVE GUI.
% Run from V-HAB root with STEVE on the MATLAB path.
% Does not run a simulation, modify physics, or launch the GUI.
% Writes phase17D12I_audit_report.txt in the current folder.
%
% A PASS means source contracts were found, NOT that MATLAB plots rendered.
    fprintf('\nSTEVE PHASE 17D-12I - GUI INTEGRATION AUDIT\n');
    report = struct('pass',0,'warn',0,'fail',0,'lines',{{}});
    root = pwd;
    report = add(report,'INFO', ['Working directory: ' root]);

    % Check actual package classes resolved on this MATLAB path, not just
    % similarly named local copies.
    names = { ...
        'STEVE_App.MainApp', ...
        'STEVE_App.views.ResultsWorkspace', ...
        'STEVE_App.views.FaultVisualizationWorkspace', ...
        'STEVE_App.services.FaultVisualizationService', ...
        'STEVE_App.views.CalibrationVisualizationWorkspace', ...
        'STEVE_App.services.CalibrationVisualizationService', ...
        'STEVE_App.services.BackendService', ...
        'STEVE_App.views.PhysicsWorkspace', ...
        'STEVE_App.views.RegenerationVisualizationWorkspace', ...
        'STEVE_App.views.ValidationWorkspace', ...
        'STEVE_App.views.SensitivityWorkspace'};
    src = cell(size(names));
    for i = 1:numel(names)
        path = which(names{i});
        if isempty(path)
            report = add(report,'FAIL', ['Missing MATLAB class: ' names{i}]);
        else
            src{i} = fileread(path);
            report = add(report,'PASS', ['Class resolved: ' names{i} ' -> ' path]);
        end
    end

    if ~isempty(src{1})
        router = src{1};
        % These are tree-route keys, not required tab captions.
        routes = {'simulation_results','results_adsorption', ...
            'results_regeneration','cycle_performance','spatial_profiles', ...
            'pressure_loss','vacuum_dynamics','fault_diagnostics', ...
            'calibration_diagnostics','validation','sensitivity'};
        for i = 1:numel(routes)
            report = containsCheck(report,router,['case ''' routes{i} ''''], ...
                ['Navigation route: ' routes{i}]);
        end
    end

    if ~isempty(src{2})
        required = {'function buildOverview(this)', ...
            'CO2 REMOVAL EFFICIENCY','CYCLE WORKING CAPACITY', ...
            'getSimulationResultsData','showEngineeringNoData'};
        for i = 1:numel(required)
            report = containsCheck(report,src{2},required{i}, ...
                ['12H results: ' required{i}]);
        end
    end
    if ~isempty(src{7})
        fields = {'removalEfficiency_percent','workingCapacity_mol_kg', ...
            'meanTemperature_K','pressure_mmHg','normalizedOutlet', ...
            'adsorptionMask'};
        for i = 1:numel(fields)
            report = containsCheck(report,src{7},fields{i}, ...
                ['12H backend: ' fields{i}]);
        end
    end
    if ~isempty(src{3})
        report = containsCheck(report,src{3},'buildRobustnessTab', ...
            '12F robustness tab');
        report = containsCheck(report,src{3},'getRobustnessData', ...
            '12F robustness data handoff');
    end
    if ~isempty(src{4})
        report = containsCheck(report,src{4}, ...
            'phase16B_robustness_results.mat','12F results filename');
    end
    if ~isempty(src{5})
        report = containsCheck(report,src{5},'buildIdentifiabilityTab', ...
            '12G identifiability tab');
        report = containsCheck(report,src{5},'DataAspectRatioMode', ...
            '12G heatmap aspect layout fix');
        report = containsCheck(report,src{5},'PlotBoxAspectRatioMode', ...
            '12G plot-box layout fix');
    end
    if ~isempty(src{6})
        report = containsCheck(report,src{6}, ...
            'phase13HG_identifiability_results.mat','12G results filename');
    end

    % A data file can be stored elsewhere. Only warn, never claim it is bad
    % or absent everywhere on the machine.
    matFiles = {'phase16B_robustness_results.mat', ...
                'phase13HG_identifiability_results.mat'};
    for i = 1:numel(matFiles)
        if isfile(fullfile(root,matFiles{i}))
            report = add(report,'PASS',['MAT export in current folder: ' matFiles{i}]);
        else
            report = add(report,'WARN', ...
                ['MAT export not in current folder: ' matFiles{i} ...
                 '. Verify the GUI service resolves its actual location.']);
        end
    end

    report = add(report,'INFO', ...
        'MANUAL: Launch app; visit all main plot workspaces and tabs.');
    report = add(report,'INFO', ...
        'MANUAL: Test empty results and loaded results; inspect labels, legends, colorbars and clipping.');
    report = add(report,'INFO', ...
        'MANUAL: Resize window; verify 12G heatmaps and 12H six plots remain readable.');
    report = add(report,'INFO', ...
        'MANUAL: Compare representative GUI curves to standalone MATLAB figures numerically.');
    report = add(report,'INFO', ...
        'MANUAL: Verify source data are from the current scenario and not stale cached MAT exports.');

    out = fullfile(root,'phase17D12I_audit_report.txt');
    fid = fopen(out,'w');
    if fid < 0
        warning('STEVE:AuditReport','Cannot write %s',out);
    else
        cleanup = onCleanup(@() fclose(fid)); %#ok<NASGU>
        fprintf(fid,'STEVE PHASE 17D-12I SOURCE AUDIT\n');
        fprintf(fid,'%s\n',report.lines{:});
        fprintf(fid,'\nPASS %d | WARN %d | FAIL %d\n', ...
            report.pass,report.warn,report.fail);
    end
    fprintf('\nPASS %d | WARN %d | FAIL %d\n', ...
        report.pass,report.warn,report.fail);
    fprintf('Audit file: %s\n',out);
    if report.fail > 0
        warning('STEVE:AuditFailed', ...
            'Source contract failures found. See audit report.');
    else
        fprintf('Source checks passed. GUI runtime and visual inspection remain mandatory.\n');
    end
end

function r = containsCheck(r,source,needle,label)
    if contains(source,needle)
        r = add(r,'PASS',label);
    else
        r = add(r,'FAIL',['Not found: ' label]);
    end
end

function r = add(r,level,message)
    row = sprintf('[%s] %s',level,message);
    r.lines{end+1,1} = row;
    fprintf('%s\n',row);
    switch level
        case 'PASS', r.pass = r.pass+1;
        case 'WARN', r.warn = r.warn+1;
        case 'FAIL', r.fail = r.fail+1;
    end
end
