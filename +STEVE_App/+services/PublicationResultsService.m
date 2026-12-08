classdef PublicationResultsService
    %PUBLICATIONRESULTSSERVICE Read Phase 23 results without recalculating physics.
    % Figures are displayed from the same PNGs exported by phase23_export_figures.
    % Tables are loaded directly from the corresponding CSV files. Missing files
    % remain missing; the GUI never creates replacement/fabricated measurements.
    methods (Static)
        function root = resultsRoot()
            project = fileparts(fileparts(fileparts(mfilename('fullpath'))));
            root = fullfile(project,'RESULTS_PHASE23');
        end
        function folders = discover()
            root = STEVE_App.services.PublicationResultsService.resultsRoot();
            folders = {};
            if ~isfolder(root),return;end
            entries = dir(root);
            entries = entries([entries.isdir]);
            entries = entries(~ismember({entries.name},{'.','..'}));
            [~,ix] = sort([entries.datenum],'descend');
            for i=ix
                p = fullfile(root,entries(i).name);
                if STEVE_App.services.PublicationResultsService.isResultsFolder(p)
                    folders{end+1} = p; %#ok<AGROW>
                end
            end
        end
        function tf = isResultsFolder(folder)
            tf = isfolder(folder) && (isfile(fullfile(folder,'SUMMARY.md')) || ...
                isfile(fullfile(folder,'config','manifest.mat')) || ...
                isfile(fullfile(folder,'tables','complete_histories.csv')));
        end
        function items = figures(folder)
            % Only figures actually present are listed; no expected-file placeholders.
            items = struct('name',{},'png',{},'pdf',{},'label',{});
            if ~STEVE_App.services.PublicationResultsService.isResultsFolder(folder)
                return
            end
            directory=fullfile(folder,'figures');
            if ~isfolder(directory),return;end
            files=dir(fullfile(directory,'*.png'));
            [~,order]=sort({files.name});
            files=files(order);
            for j=1:numel(files)
                [~,stem]=fileparts(files(j).name);
                pdf=fullfile(directory,[stem '.pdf']);
                if ~isfile(pdf),pdf='';end
                items(end+1)=struct('name',stem, ... %#ok<AGROW>
                    'png',fullfile(directory,files(j).name), ...
                    'pdf',pdf,'label',strrep(stem,'_',' '));
            end
        end
        function items = tables(folder)
            items = struct('name',{},'path',{});
            if ~STEVE_App.services.PublicationResultsService.isResultsFolder(folder)
                return
            end
            subdirs={'tables','calibration','numerical','verification'};
            for d=1:numel(subdirs)
                direct=fullfile(folder,subdirs{d});
                if ~isfolder(direct),continue;end
                files=dir(fullfile(direct,'*.csv'));
                [~,order]=sort({files.name});
                files=files(order);
                for j=1:numel(files)
                    items(end+1)=struct('name',[subdirs{d} '/' files(j).name], ... %#ok<AGROW>
                        'path',fullfile(direct,files(j).name));
                end
            end
        end
        function summary=readSummary(folder)
            p=fullfile(folder,'SUMMARY.md');
            if isfile(p)
                summary=fileread(p);
            else
                summary=['No summary file is available for this run. ' ...
                    'This is not evidence that any verification test passed.'];
            end
        end
        function [tbl,selected]=readTable(path,maxPreviewRows)
            if nargin<2,maxPreviewRows=250;end
            assert(isfile(path),'STEVE:GUI:MissingData','Data file is missing: %s',path);
            tbl=readtable(path);
            selected=tbl(1:min(height(tbl),maxPreviewRows),:);
        end
    end
end
