function report = phase28_text_readability_check(mode)
%PHASE28_TEXT_READABILITY_CHECK No-physics GUI text/layout regression.
%   report = phase28_text_readability_check('contract')
%   report = phase28_text_readability_check('gui')
%   This checks full-text hover information, label wrapping, explicit
%   Run behavior, table scrolling and tested panel sizes. No solver runs.
%   Full visual approval across displays requires MATLAB GUI inspection.
if nargin<1,mode='contract';end
mode=lower(char(mode));
assert(any(strcmp(mode,{'contract','gui'})), ...
    'STEVE:Phase28:Mode','Use contract or gui.');
root=fileparts(mfilename('fullpath'));
main=fileread(fullfile(root,'+STEVE_App','MainApp.m'));
full=fileread(fullfile(root,'+STEVE_App','+views','FullCycleWorkspace.m'));
quality=fileread(fullfile(root,'+STEVE_App','+graphics','PlotQuality.m'));
assert(isfile(fullfile(root,'+STEVE_App','+graphics','Readability.m')), ...
    'STEVE:Phase28:Helper','Missing central readable-text helper.');
assert(contains(main,'STEVE_App.graphics.Readability.apply') && ...
    contains(main,'this.Figure.SizeChangedFcn'), ...
    'STEVE:Phase28:Application', ...
    'GUI does not update text layout when navigating/resizing.');
assert(contains(full,"c.ColumnWidth = {'1x','1x','1x'}") && ...
    contains(full,"detailTabs = uitabgroup(g);") && ...
    contains(full,"obj.Table.ColumnWidth = 'auto'") && ...
    contains(full,'RUN FULL CYCLES'), ...
    'STEVE:Phase28:FullCycle','Full Cycle readable layout missing.');
assert(~contains(quality,'max(10,floor(fixedBudget') && ...
    contains(quality,'minimum = min(fixedValues'), ...
    'STEVE:Phase28:Grid','Legacy unreadable grid squeeze still active.');
assert(~contains(main,"'publication_results'"), ...
    'STEVE:Phase28:Navigation','Redundant publication results route reappeared.');
report=struct('passed',true,'mode',mode,'testedSizes_px',[], ...
    'displayIssues',{{}},'guiConstruction','NOT RUN', ...
    'physicalValidationPerformed',false);
if strcmp(mode,'gui')
    sizes=[1200 820;900 690];
    found=cell(0,1);
    for i=1:size(sizes,1)
        fig=[];
        try
            backend=STEVE_App.services.BackendService('',root);
            theme=STEVE_App.graphics.Theme.palette();
            fig=uifigure('Visible','off', ...
                'Position',[100 100 sizes(i,1) sizes(i,2)]);
            p=uipanel(fig,'Position',[12 12 sizes(i,1)-24 sizes(i,2)-24]);
            view=STEVE_App.views.FullCycleWorkspace(p,backend,theme);
            view.build();
            drawnow;
            STEVE_App.graphics.PlotQuality.fitGrids(p);
            STEVE_App.graphics.Readability.apply(p);
            drawnow;
            axs=findall(p,'-isa','matlab.ui.control.UIAxes');
            assert(numel(axs)==1 && ...
                isempty(STEVE_App.graphics.PlotQuality.dataAxes(p)), ...
                'STEVE:Phase28:PrematureRun', ...
                'Full Cycle opened with computed data or incorrect axes.');
            controls=findall(p,'-isa','matlab.ui.control.Label');
            for j=1:numel(controls)
                assert(strcmp(controls(j).WordWrap,'on') && ...
                    ~isempty(controls(j).Tooltip), ...
                    'STEVE:Phase28:Label', ...
                    'Label lacks wrapping or full text tooltip.');
            end
            tbl=findall(p,'-isa','matlab.ui.control.Table');
            assert(numel(tbl)==1 && strcmp(tbl.ColumnWidth,'auto'), ...
                'STEVE:Phase28:Table','Tables must keep full headers via scrolling.');
            issues=STEVE_App.graphics.Readability.audit(p);
            if ~isempty(issues)
                found=[found;cellfun(@(x)sprintf('%dx%d: %s', ...
                    sizes(i,1),sizes(i,2),x),issues,'UniformOutput',false)]; %#ok<AGROW>
            end
            delete(fig);
        catch ME
            if ~isempty(fig) && isvalid(fig),delete(fig);end
            rethrow(ME);
        end
    end
    report.testedSizes_px=sizes;
    report.displayIssues=found;
    report.guiConstruction='PASS: No automatic solver or plot; tested responsive controls';
    if ~isempty(found)
        report.passed=false;
        warning('STEVE:Phase28:PossibleClipping', ...
            '%d possible visible control truncations remain. See report.displayIssues.', ...
            numel(found));
    end
end
fprintf('Phase 28 text check (%s): %s\n',upper(mode), ...
    mat2str(report.passed));
end
