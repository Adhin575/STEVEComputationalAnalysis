function result=phase24_gui_results_check(mode)
%PHASE24_GUI_RESULTS_CHECK Check GUI wiring and saved-data provenance.
%   r=phase24_gui_results_check('contract');  % no graphics required
%   r=phase24_gui_results_check('gui');       % creates hidden uifigure
% Does not run new physics, invent data, or claim V-HAB validation.
if nargin<1,mode='contract';end
mode=lower(char(mode));
assert(any(strcmp(mode,{'contract','gui'})), ...
    'STEVE:Phase24:Mode','Use contract or gui');
result=struct('contractPassed',false,'guiConstruction','UNVERIFIED', ...
    'savedRun','NOT FOUND','figuresFound',0,'csvFilesFound',0, ...
    'figureFilesReadable',false,'tableSourceReadable',false, ...
    'experimentalValidationPerformed',false, ...
    'VHabEndToEndVerified',false);
root=fileparts(mfilename('fullpath'));
required={fullfile(root,'+STEVE_App','MainApp.m'), ...
    fullfile(root,'+STEVE_App','+views','PublicationResultsWorkspace.m'), ...
    fullfile(root,'+STEVE_App','+services','PublicationResultsService.m'), ...
    fullfile(root,'phase23_run_all.m'), ...
    fullfile(root,'phase23_export_figures.m')};
assert(all(cellfun(@isfile,required)), ...
    'STEVE:Phase24:MissingSource','GUI or results pipeline source missing');
main=fileread(required{1});
% The legacy standalone viewer remains present on disk, but Phase 27
% intentionally removed its navigation entry. Either contract can be read.
legacy=contains(main,"case 'publication_results'") && ...
    contains(main,"'Publication Results & Data','publication_results'");
integrated=~contains(main,"case 'publication_results'") && ...
    contains(main,'exportVisiblePlots') && ...
    contains(main,'exportVisiblePlotData');
assert(legacy || integrated,'STEVE:Phase24:MissingRoute', ...
    'Neither legacy publication route nor integrated plot export is available');
result.contractPassed=true;
folders=STEVE_App.services.PublicationResultsService.discover();
if ~isempty(folders)
    runFolder=folders{1};result.savedRun=runFolder;
    figures=STEVE_App.services.PublicationResultsService.figures(runFolder);
    csvs=STEVE_App.services.PublicationResultsService.tables(runFolder);
    result.figuresFound=numel(figures);
    result.csvFilesFound=numel(csvs);
    if ~isempty(figures)
        result.figureFilesReadable=all(arrayfun(@(x)isfile(x.png),figures));
    end
    if ~isempty(csvs)
        [~,preview]=STEVE_App.services.PublicationResultsService.readTable(csvs(1).path,5);
        result.tableSourceReadable=istable(preview);
    end
else
    warning('STEVE:Phase24:NoSavedRun', ...
        'GUI source is present, but no completed results run exists yet.');
end
if strcmp(mode,'gui')
    fig=[];
    try
        fig=uifigure('Visible','off','Name','STEVE GUI regression', ...
            'Position',[100 100 1160 800]);
        panel=uipanel(fig,'Position',[1 1 1100 750]);
        view=STEVE_App.views.PublicationResultsWorkspace(panel);
        view.build();
        if ~isempty(folders),view.loadRun(folders{1});end
        drawnow;
        result.guiConstruction='PASS: hidden workspace built';
    catch ME
        result.guiConstruction=['FAIL: ' ME.message];
        if ~isempty(fig) && isvalid(fig),delete(fig);end
        rethrow(ME);
    end
    if ~isempty(fig) && isvalid(fig),delete(fig);end
end
fprintf('Phase24 contract: %d; GUI: %s; saved figures: %d; source CSVs: %d\n', ...
    result.contractPassed,result.guiConstruction, ...
    result.figuresFound,result.csvFilesFound);
end
