function report = phase29_plot_contrast_check(mode)
%PHASE29_PLOT_CONTRAST_CHECK Contrast regression for STEVE scientific plots.
%   phase29_plot_contrast_check('contract') requires no GUI or solver.
%   phase29_plot_contrast_check('gui') constructs synthetic UIAxes; no model.
%   This does NOT establish physics or full GUI runtime validation.
if nargin < 1, mode = 'contract'; end
mode = lower(char(mode));
assert(ismember(mode,{'contract','gui'}), ...
    'STEVE:Phase29:Mode','Use contract or gui.');
root = fileparts(mfilename('fullpath'));
style = fileread(fullfile(root,'+STEVE_App','+graphics','PlotQuality.m'));
main = fileread(fullfile(root,'+STEVE_App','MainApp.m'));
assert(contains(style,'parent.BackgroundColor = [1 1 1]') && ...
    contains(style,'ax.XColor = ink') && ...
    contains(style,'ax.YColor = ink') && ...
    contains(style,'ax.XLabel.Color = ink') && ...
    contains(style,'ax.YLabel.Color = ink') && ...
    contains(style,'ax.Title.Color = ink') && ...
    contains(main,'STEVE_App.graphics.PlotQuality.applyAll'), ...
    'STEVE:Phase29:Style','The contrast-aware plot style is missing.');
report = struct('passed',true,'mode',mode, ...
    'lightCanvasContrast',NaN,'darkCanvasContrast',NaN, ...
    'guiConstruction','NOT RUN','physicsExecuted',false);
if strcmp(mode,'gui')
    fig = uifigure('Visible','off','Position',[100 100 920 650]);
    cleaner = onCleanup(@()delete(fig)); %#ok<NASGU>
    theme = STEVE_App.graphics.Theme.palette();
    panel = uipanel(fig,'Position',[10 10 900 630], ...
        'BackgroundColor',theme.Panel,'Title','REGENERATION');
    outer = uigridlayout(panel,[2 1]);
    outer.RowHeight = {'1x','1x'};
    outer.ColumnWidth = {'1x'};
    % Equivalent to the Regeneration Results dedicated axes panel.
    axisPanel = uipanel(outer,'BackgroundColor',theme.Panel, ...
        'Title','VACUUM PRESSURE');
    one = uigridlayout(axisPanel,[1 1]);
    one.Padding=[8 8 8 8];
    ax = uiaxes(one);
    plot(ax,[80 82 90 160],[760 10 2 2]);
    xlabel(ax,'Simulation time [min]');
    ylabel(ax,'Bed pressure [mmHg]');
    title(ax,'Regeneration pressure history');
    STEVE_App.graphics.PlotQuality.apply(ax);
    drawnow;
    assert(all(abs(one.BackgroundColor-[1 1 1])<1e-12) && ...
        all(abs(ax.Color-[1 1 1])<1e-12), ...
        'STEVE:Phase29:Canvas','Light plot and tick gutter mismatch.');
    report.lightCanvasContrast = contrast(ax.XColor,one.BackgroundColor);
    assert(report.lightCanvasContrast>=7 && ...
        contrast(ax.YColor,one.BackgroundColor)>=7 && ...
        contrast(ax.XLabel.Color,one.BackgroundColor)>=7 && ...
        contrast(ax.Title.Color,one.BackgroundColor)>=7, ...
        'STEVE:Phase29:LightContrast', ...
        'Text/tick contrast below the 7:1 target.');
    % If a grid contains other controls, keep its dark background.
    mixed = uigridlayout(outer,[1 2]);
    mixed.ColumnWidth={'1x',100};
    darkAx = uiaxes(mixed);
    uilabel(mixed,'Text','Parameter','FontColor',theme.Text);
    mixed.BackgroundColor=theme.Panel;
    STEVE_App.graphics.PlotQuality.apply(darkAx);
    drawnow;
    assert(all(abs(mixed.BackgroundColor-theme.Panel)<1e-12), ...
        'STEVE:Phase29:SharedGrid','Mixed controls grid was recolored.');
    report.darkCanvasContrast = contrast(darkAx.XColor,mixed.BackgroundColor);
    assert(report.darkCanvasContrast>=7 && ...
        contrast(darkAx.XLabel.Color,mixed.BackgroundColor)>=7, ...
        'STEVE:Phase29:DarkContrast', ...
        'Dark background has unreadable axes numbers or labels.');
    report.guiConstruction='PASS: light standalone and dark shared layouts';
end
fprintf('Phase 29 plot contrast (%s): PASS\n',upper(mode));
end

function ratio=contrast(a,b)
% WCAG relative-luminance ratio; contrast diagnostic only.
a=reshape(double(a),1,3); b=reshape(double(b),1,3);
la=luminance(a); lb=luminance(b);
ratio=(max(la,lb)+0.05)/(min(la,lb)+0.05);
end

function lum=luminance(rgb)
rgb=max(0,min(1,rgb));
low=rgb<=0.04045;
rgb(low)=rgb(low)/12.92;
rgb(~low)=((rgb(~low)+0.055)/1.055).^2.4;
lum=sum(rgb.*[0.2126 0.7152 0.0722]);
end
