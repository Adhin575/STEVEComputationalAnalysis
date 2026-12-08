classdef PlotQuality
    %PLOTQUALITY Consistent in-workspace, publication-oriented plot styling.
    % Does not generate, cache, resample, or modify numerical simulation data.
    % All exports use the actual UIAxes that the operator is viewing.
    methods (Static)
        function apply(ax)
            % Make the COMPLETE axes footprint readable, not just the
            % white plotting rectangle. MATLAB renders tick numbers,
            % axis labels and exponents OUTSIDE the plot rectangle.
            % A light plot area on a dark parent made these unreadable.
            if isempty(ax) || ~isvalid(ax),return;end
            try
                lightCanvas = false;
                parent = ax.Parent;
                if isa(parent,'matlab.ui.container.GridLayout')
                    % Dedicated 1x1 axes grids are the canvas AND the
                    % external tick/label gutter. Giving BOTH the same
                    % white background is safe and publication-friendly.
                    siblings = parent.Children;
                    if numel(siblings)==1 && isequal(siblings(1),ax)
                        parent.BackgroundColor = [1 1 1];
                        lightCanvas = true;
                    end
                end
                if ~lightCanvas && isprop(parent,'BackgroundColor')
                    % Never recolor a shared layout containing controls.
                    % Use a coherent dark axes style when its surrounding
                    % surface is dark instead of dark ticks on dark panels.
                    background = parent.BackgroundColor;
                    if isnumeric(background) && numel(background)==3 && ...
                            all(isfinite(background))
                        lightCanvas = ...
                            dot(background(:)',[0.2126 0.7152 0.0722]) > 0.58;
                    end
                end
                if lightCanvas
                    ink = [0.12 0.18 0.24];
                    ax.Color = [1 1 1];
                    ax.ColorOrder = [0.00 0.45 0.70; 0.90 0.62 0.00; ...
                        0.00 0.62 0.45; 0.80 0.47 0.65; ...
                        0.34 0.71 0.91; 0.84 0.37 0.00; 0.00 0.00 0.00];
                    ax.GridColor = [0.73 0.78 0.83];
                else
                    ink = [0.94 0.97 1.00];
                    ax.Color = [0.035 0.090 0.13];
                    ax.ColorOrder = [0.34 0.76 1.00; 1.00 0.72 0.30; ...
                        0.38 0.84 0.65; 0.98 0.59 0.77; ...
                        0.67 0.72 1.00; 1.00 0.52 0.34; 0.96 0.96 0.96];
                    ax.GridColor = [0.42 0.55 0.63];
                end
                ax.XColor = ink;  % tick numerals, including x10^n
                ax.YColor = ink;
                ax.ZColor = ink;
                ax.Title.Color = ink;
                ax.XLabel.Color = ink;
                ax.YLabel.Color = ink;
                ax.ZLabel.Color = ink;
                ax.GridAlpha = 0.28;
                ax.XGrid = 'on';
                ax.YGrid = 'on';
                ax.Box = 'on';
                ax.FontName = 'Arial';
                ax.FontSize = 11;
                ax.LineWidth = 0.9;
                ax.Title.FontSize = 12;
                ax.Title.FontWeight = 'bold';
                ax.XLabel.FontSize = 11;
                ax.YLabel.FontSize = 11;
                if isprop(ax,'Toolbar')
                    ax.Toolbar.Visible = 'on';
                end
            catch ME
                warning('STEVE:Plot:Style','Plot styling skipped: %s',ME.message);
            end
        end

        function applyAll(parent)
            if isempty(parent) || ~isvalid(parent),return;end
            axesList = findall(parent,'-isa','matlab.ui.control.UIAxes');
            for k = 1:numel(axesList)
                STEVE_App.graphics.PlotQuality.apply(axesList(k));
            end
        end

        function axesList = dataAxes(parent)
            % Hidden or empty axes are never exported as computed results.
            axesList = findall(parent,'-isa','matlab.ui.control.UIAxes');
            take = false(size(axesList));
            for k = 1:numel(axesList)
                ax = axesList(k);
                if ~isvalid(ax) || ~strcmp(ax.Visible,'on'),continue;end
                children = ax.Children;
                for j = 1:numel(children)
                    item = children(j);
                    if ~isgraphics(item),continue;end
                    type = lower(char(item.Type));
                    if any(strcmp(type,{'line','scatter','bar','image','surface', ...
                            'patch','area','histogram','contour','heatmap'}))
                        take(k) = true;
                        break;
                    end
                end
            end
            axesList = axesList(take);
        end

        function tab = axesDataTable(ax,figureIndex)
            % Exports only sampled data already rendered in the axes.
            % Does not synthesize points or reload a model from disk.
            tab = table();
            traces = findobj(ax,'Type','line');
            for j = numel(traces):-1:1
                trace = traces(j);
                xx = trace.XData(:);
                yy = trace.YData(:);
                if ~isnumeric(xx) || ~isnumeric(yy) || numel(xx)~=numel(yy)
                    continue;
                end
                xx = double(xx); yy = double(yy);
                n = numel(xx);
                if n==0,continue;end
                seriesName=char(trace.DisplayName);
                if isempty(seriesName)
                    seriesName=sprintf('Trace %d',j);
                end
                names = repmat({seriesName},n,1);
                titleText = repmat({char(string(ax.Title.String))},n,1);
                xUnit = repmat({char(ax.XLabel.String)},n,1);
                yUnit = repmat({char(ax.YLabel.String)},n,1);
                part = table(repmat(figureIndex,n,1),names,xx,yy, ...
                    titleText,xUnit,yUnit,'VariableNames', ...
                    {'AxesIndex','Series','X','Y','PlotTitle','XAxis','YAxis'});
                tab=[tab;part]; %#ok<AGROW>
            end
        end

        function fitGrids(parent)
            % Correct width overflow caused by fixed pixel columns. This
            % is a layout safeguard; it never moves axes out of their grids.
            grids = findall(parent,'-isa','matlab.ui.container.GridLayout');
            for k = 1:numel(grids)
                g = grids(k);
                if ~isvalid(g),continue;end
                if isappdata(g,'STEVEOriginalColumnWidths')
                    widths = getappdata(g,'STEVEOriginalColumnWidths');
                else
                    widths = g.ColumnWidth;
                    setappdata(g,'STEVEOriginalColumnWidths',widths);
                end
                if isempty(widths),continue;end
                fixed = cellfun(@isnumeric,widths);
                if ~any(fixed),continue;end
                currentWidth = g.Position(3);
                if ~isfinite(currentWidth) || currentWidth < 80,continue;end
                pads = g.Padding;
                free = currentWidth - pads(1) - pads(3) - ...
                    max(0,numel(widths)-1)*g.ColumnSpacing;
                if free <= 0,continue;end
                nFlex = sum(~fixed);
                % Phase 28: do not squeeze text columns to 10--28 px.
                % That older behavior caused MATLAB to render whole labels
                % as '...'. Preserve readable minima and mark unavoidable
                % small-screen overflow for layout diagnostics instead.
                minFlexWidth = 90;
                fixedValues = cell2mat(widths(fixed));
                fixedBudget = max(0,free-minFlexWidth*nFlex);
                if sum(fixedValues) > fixedBudget && fixedBudget > 0
                    idx = find(fixed);
                    minimum = min(fixedValues,max(58,min(105,0.67*fixedValues)));
                    newValues = fixedValues;
                    room = max(0,fixedValues-minimum);
                    reduction = min(sum(room),sum(fixedValues)-fixedBudget);
                    if sum(room)>0
                        newValues = round(fixedValues-reduction*room/sum(room));
                    end
                    newWidths = widths;
                    for j = 1:numel(idx)
                        newWidths{idx(j)} = max(minimum(j),newValues(j));
                    end
                    g.ColumnWidth = newWidths;
                else
                    g.ColumnWidth = widths;
                end
            end
        end

        function issues = gridOverflows(parent)
            % Diagnostic for MATLAB GUI QA, not an automatic acceptance.
            issues = cell(0,1);
            grids = findall(parent,'-isa','matlab.ui.container.GridLayout');
            for k=1:numel(grids)
                g=grids(k);
                widths=g.ColumnWidth;
                if isempty(widths),continue;end
                isFixed=cellfun(@isnumeric,widths);
                total=sum(cell2mat(widths(isFixed)));
                avail=g.Position(3)-g.Padding(1)-g.Padding(3) - ...
                    max(0,numel(widths)-1)*g.ColumnSpacing;
                if g.Position(3)>80 && total>avail+1e-6
                    issues{end+1,1}=sprintf( ...
                        'Grid %d: fixed %.1f px > available %.1f px', ...
                        k,total,avail); %#ok<AGROW>
                end
            end
        end

        function exportAxes(ax,filename)
            if isempty(ax) || ~isvalid(ax)
                error('STEVE:Plot:NoAxes','No valid plot available for export.');
            end
            [~,~,ext] = fileparts(filename);
            switch lower(ext)
                case '.png'
                    exportgraphics(ax,filename,'Resolution',300, ...
                        'BackgroundColor',ax.Color);
                case '.pdf'
                    exportgraphics(ax,filename,'ContentType','vector', ...
                        'BackgroundColor',ax.Color);
                otherwise
                    error('STEVE:Plot:ExportFormat', ...
                        'Supported plot export formats are PNG and PDF.');
            end
        end
    end
end
