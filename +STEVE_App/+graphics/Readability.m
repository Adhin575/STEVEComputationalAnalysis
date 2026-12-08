classdef Readability
    %READABILITY Display full GUI control descriptions without ellipsis.
    % Presentation only: does not modify any physics, data, or callbacks.
    % Label text is preserved verbatim. Layout can wrap in a readable
    % height, and the full original text remains available on hover.
    methods (Static)
        function apply(parent)
            if isempty(parent) || ~isvalid(parent),return;end
            % Scroll only grids whose fixed-size content cannot fit their
            % visible allocation. On MATLAB UI grids, scrolling must be
            % enabled on the grid itself, not just the parent panel.
            grids=findall(parent,'-isa','matlab.ui.container.GridLayout');
            for j=1:numel(grids)
                try
                    g=grids(j);
                    if ~isvalid(g) || ~isprop(g,'Scrollable'),continue;end
                    if isappdata(g,'STEVEFullCycleLayout')
                        % Keep the actual plot/tables usable on laptops.
                        % On short windows a scrollable analysis layout is
                        % preferable to a 70-pixel-high clipped chart.
                        if g.Position(4)<565
                            g.RowHeight={190,74,265};
                            g.Scrollable='on';
                        else
                            g.RowHeight={190,74,'1x'};
                        end
                    end
                    wc=g.ColumnWidth;
                    rc=g.RowHeight;
                    requiredW=sum(cell2mat(wc(cellfun(@isnumeric,wc)))) + ...
                        max(0,numel(wc)-1)*g.ColumnSpacing + ...
                        g.Padding(1)+g.Padding(3);
                    requiredH=sum(cell2mat(rc(cellfun(@isnumeric,rc)))) + ...
                        max(0,numel(rc)-1)*g.RowSpacing + ...
                        g.Padding(2)+g.Padding(4);
                    if (g.Position(3)>50 && requiredW>g.Position(3)+1) || ...
                       (g.Position(4)>50 && requiredH>g.Position(4)+1)
                        g.Scrollable='on';
                    end
                catch
                end
            end
            % Labels: the MATLAB UI renderer otherwise silently changes
            % overflowed one-line text into an ellipsis ('...').
            labels = findall(parent,'-isa','matlab.ui.control.Label');
            for i=1:numel(labels)
                l=labels(i);
                if ~isvalid(l),continue;end
                try
                    s=STEVE_App.graphics.Readability.fullText(l.Text);
                    if isempty(s),continue;end
                    l.Tooltip=s;
                    l.WordWrap='on';
                    STEVE_App.graphics.Readability.fitLabelRow(l,s);
                catch ME
                    warning('STEVE:Readability:Label', ...
                        'Could not fit label %d: %s',i,ME.message);
                end
            end
            % Buttons and dropdowns cannot reliably word-wrap in MATLAB.
            % Keep functional names intact and make the complete text
            % discoverable from the tooltip, including selected options.
            buttons=findall(parent,'-isa','matlab.ui.control.Button');
            for i=1:numel(buttons)
                b=buttons(i);
                try
                    if isempty(b.Tooltip)
                        b.Tooltip=STEVE_App.graphics.Readability.fullText(b.Text);
                    end
                catch
                end
            end
            dropdowns=findall(parent,'-isa','matlab.ui.control.DropDown');
            for i=1:numel(dropdowns)
                d=dropdowns(i);
                try
                    d.Tooltip=['Selected: ' ...
                        STEVE_App.graphics.Readability.fullText(d.Value)];
                catch
                end
            end
            % Auto-sized table columns permit horizontal scrolling instead
            % of discarding engineering unit text from table headings.
            tables=findall(parent,'-isa','matlab.ui.control.Table');
            for i=1:numel(tables)
                try
                    tables(i).ColumnWidth='auto';
                catch
                end
            end
            % Preserve full tab titles on hover if the MATLAB release
            % exposes a Tooltip property on the Tab class.
            tabs=findall(parent,'-isa','matlab.ui.container.Tab');
            for i=1:numel(tabs)
                try
                    if isprop(tabs(i),'Tooltip')
                        tabs(i).Tooltip=char(string(tabs(i).Title));
                    end
                catch
                end
            end
        end

        function fitLabelRow(l,s)
            if ~isa(l.Parent,'matlab.ui.container.GridLayout'),return;end
            g=l.Parent;
            position=l.Position;
            if isempty(position) || numel(position)<4,return;end
            width=position(3);
            if ~isfinite(width) || width<75,return;end
            rows=l.Layout.Row;
            if numel(rows)~=1 || rows<1,return;end
            rh=g.RowHeight;
            if rows>numel(rh) || ~isnumeric(rh{rows}),return;end
            % Approximate glyph metrics conservatively. Labels have no
            % reliable MATLAB text Extent property; the on-machine layout
            % diagnostic below can identify exceptions for manual review.
            fontPx=max(9,double(l.FontSize))*1.333;
            available=max(35,width-14);
            charsPerLine=max(7,floor(available/(fontPx*0.57)));
            pieces=regexp(s,'\n','split');
            lines=0;
            for k=1:numel(pieces)
                words=regexp(strtrim(pieces{k}),'\s+','split');
                count=0; lines=lines+1;
                for j=1:numel(words)
                    n=numel(words{j});
                    if n==0,continue;end
                    if count>0 && count+n+1>charsPerLine
                        lines=lines+1; count=0;
                    end
                    count=count+n+double(count>0);
                    if count>charsPerLine
                        more=ceil(count/charsPerLine)-1;
                        lines=lines+more;
                        count=max(1,mod(count-1,charsPerLine)+1);
                    end
                end
            end
            if lines<=1,return;end
            needed=ceil(fontPx*1.20*lines+4);
            % Only increase a row when its grid has room. Never shrink
            % plotting areas below an operational minimum to make text fit.
            fixed=0; nflex=0;
            for k=1:numel(rh)
                if isnumeric(rh{k}),fixed=fixed+rh{k};
                else,nflex=nflex+1;end
            end
            free=g.Position(4)-g.Padding(2)-g.Padding(4) - ...
                max(0,numel(rh)-1)*g.RowSpacing-fixed;
            if nflex>0
                free=max(0,free-95*nflex);
            end
            extra=max(0,needed-rh{rows});
            if extra>0 && extra<=free+1
                rh{rows}=needed;
                g.RowHeight=rh;
            end
        end

        function issues = audit(parent)
            % Static, post-render heuristic to support MATLAB visual QA.
            % Reports possible truncated labels and undersized buttons.
            % It is a screen-layout aid, NOT a physical verification test.
            issues=cell(0,1);
            if isempty(parent) || ~isvalid(parent),return;end
            labels=findall(parent,'-isa','matlab.ui.control.Label');
            for k=1:numel(labels)
                l=labels(k);
                if ~isvalid(l),continue;end
                try
                    str=STEVE_App.graphics.Readability.fullText(l.Text);
                    if numel(str)<7,continue;end
                    pos=l.Position;
                    if pos(3)<40 || pos(4)<12
                        issues{end+1,1}=sprintf( ...
                            'Label has too little space (%.0f x %.0f): %s', ...
                            pos(3),pos(4),str); %#ok<AGROW>
                    else
                        approxWidth=numel(str)*l.FontSize*0.78;
                        lines=max(1,ceil(approxWidth/max(1,pos(3)-12)));
                        if strcmp(l.WordWrap,'off') && lines>1
                            issues{end+1,1}=sprintf( ...
                                'Unwrapped label may be truncated: %s',str); %#ok<AGROW>
                        elseif strcmp(l.WordWrap,'on') && lines>1 && ...
                                pos(4)<lines*l.FontSize*1.35+2
                            issues{end+1,1}=sprintf( ...
                                'Wrapped label may be too short vertically: %s',str); %#ok<AGROW>
                        end
                    end
                catch
                end
            end
            buttons=findall(parent,'-isa','matlab.ui.control.Button');
            for k=1:numel(buttons)
                b=buttons(k);
                try
                    s=STEVE_App.graphics.Readability.fullText(b.Text);
                    if numel(s)*b.FontSize*0.64>b.Position(3)-12
                        issues{end+1,1}=sprintf( ...
                            'Button text may be truncated (%.0f px): %s', ...
                            b.Position(3),s); %#ok<AGROW>
                    end
                catch
                end
            end
        end

        function s=fullText(raw)
            try
                if iscell(raw)
                    s=strjoin(cellfun(@char,raw,'UniformOutput',false),' | ');
                else
                    s=char(string(raw));
                end
            catch
                s='';
            end
        end
    end
end
