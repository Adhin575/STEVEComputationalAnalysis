%% STEVE DIGITAL TWIN
%  Phase 17C-2A - Inspect Existing Adsorption API
%
%  Purpose:
%
%  Locate the existing validated adsorption functions inside
%  +STEVE_DigitalTwin without modifying any physics.
%
%  This script does NOT run or change the adsorption model.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 17C-2A - Existing Adsorption API Inspection\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  INITIALIZE ENVIRONMENT
% =========================================================================

rootDirectory = ...
    pwd;


projectPath = ...
    fullfile( ...
        rootDirectory, ...
        'user', ...
        'PROJECT');


assert( ...
    isfolder(projectPath), ...
    'PROJECT folder was not found.');


if ~contains(path,projectPath)

    addpath(projectPath);

end


rehash;


%% ========================================================================
%  LOCATE STEVE PACKAGE
% =========================================================================

steveConfigPath = ...
    which( ...
        'STEVE_DigitalTwin.config.defaultParameters');


assert( ...
    ~isempty(steveConfigPath), ...
    'STEVE_DigitalTwin package is not visible.');


fprintf('STEVE package reference:\n');
fprintf('%s\n\n',steveConfigPath);


%% ========================================================================
%  DETERMINE PACKAGE ROOT
% =========================================================================

configFolder = ...
    fileparts(steveConfigPath);


stevePackageRoot = ...
    fileparts(configFolder);


fprintf('STEVE package root:\n');
fprintf('%s\n\n',stevePackageRoot);


assert( ...
    isfolder(stevePackageRoot), ...
    'Could not determine STEVE_DigitalTwin package root.');


%% ========================================================================
%  SEARCH ALL MATLAB FILES
% =========================================================================

allFiles = ...
    dir( ...
        fullfile( ...
            stevePackageRoot, ...
            '**', ...
            '*.m'));


fprintf( ...
    'Total STEVE MATLAB files found : %d\n\n', ...
    numel(allFiles));


%% ========================================================================
%  FILE-NAME SEARCH
% =========================================================================

keywords = ...
    { ...
    'adsorp'
    'thermal'
    'simulate'
    'bed'
    'cycle'
    'breakthrough'
    };


fprintf('--- CANDIDATE FILES BY NAME --------------------------------\n\n');


candidateCount = ...
    0;


for iFile = 1:numel(allFiles)

    fileNameLower = ...
        lower(allFiles(iFile).name);


    matched = ...
        false;


    for iKey = 1:numel(keywords)

        if contains( ...
                fileNameLower, ...
                keywords{iKey})

            matched = ...
                true;

            break;

        end

    end


    if matched

        candidateCount = ...
            candidateCount ...
            + 1;


        fullName = ...
            fullfile( ...
                allFiles(iFile).folder, ...
                allFiles(iFile).name);


        fprintf( ...
            '%3d. %s\n', ...
            candidateCount, ...
            fullName);

    end

end


fprintf('\n');

fprintf( ...
    'Candidate files found : %d\n\n', ...
    candidateCount);


%% ========================================================================
%  SEARCH FILE CONTENTS FOR IMPORTANT OUTPUT/STATE TERMS
% =========================================================================

searchTerms = ...
    { ...
    'normalizedOutlet'
    'meanTemperature'
    'q(:,end)'
    'q_mol'
    'ode15s'
    'ode45'
    'massResidual'
    'breakthrough'
    'simulateThermal'
    'simulateAdsorption'
    };


fprintf('--- FILES CONTAINING IMPORTANT MODEL TERMS -----------------\n\n');


for iTerm = 1:numel(searchTerms)

    term = ...
        searchTerms{iTerm};


    fprintf( ...
        'Search term: %s\n', ...
        term);


    termCount = ...
        0;


    for iFile = 1:numel(allFiles)

        fullName = ...
            fullfile( ...
                allFiles(iFile).folder, ...
                allFiles(iFile).name);


        try

            fileText = ...
                fileread(fullName);


            if contains( ...
                    fileText, ...
                    term)

                termCount = ...
                    termCount ...
                    + 1;


                fprintf( ...
                    '   %s\n', ...
                    fullName);

            end

        catch

            % Ignore unreadable files during this diagnostic search.

        end

    end


    if termCount == 0

        fprintf('   <none>\n');

    end


    fprintf('\n');

end


%% ========================================================================
%  IDENTIFY FUNCTION DECLARATIONS
% =========================================================================

fprintf('--- FUNCTION DECLARATIONS IN ADSORPTION-RELATED FILES ------\n\n');


for iFile = 1:numel(allFiles)

    fileNameLower = ...
        lower(allFiles(iFile).name);


    if ...
        contains(fileNameLower,'adsorp') ...
        || ...
        contains(fileNameLower,'simulate') ...
        || ...
        contains(fileNameLower,'thermal')


        fullName = ...
            fullfile( ...
                allFiles(iFile).folder, ...
                allFiles(iFile).name);


        try

            fileText = ...
                fileread(fullName);


            lines = ...
                splitlines(fileText);


            functionLines = ...
                lines( ...
                    startsWith( ...
                        strtrim(lines), ...
                        'function'));


            if ~isempty(functionLines)

                fprintf('%s\n',fullName);


                for j = 1:numel(functionLines)

                    fprintf( ...
                        '   %s\n', ...
                        strtrim(functionLines{j}));

                end


                fprintf('\n');

            end

        catch

        end

    end

end


%% ========================================================================
%  KNOWN PACKAGE FUNCTION RESOLUTION
% =========================================================================

fprintf('--- KNOWN STEVE FUNCTIONS ----------------------------------\n\n');


knownFunctions = ...
    { ...
    'STEVE_DigitalTwin.config.defaultParameters'
    'STEVE_DigitalTwin.config.validateParameters'
    'STEVE_DigitalTwin.calibration.calibrateAdsorption'
    'STEVE_DigitalTwin.analysis.adsorption.sustainedBreakthroughTime'
    'STEVE_DigitalTwin.core.adsorption.temperatureRateConstant'
    };


for iFunction = 1:numel(knownFunctions)

    functionPath = ...
        which( ...
            knownFunctions{iFunction});


    fprintf( ...
        '%-75s : %d\n', ...
        knownFunctions{iFunction}, ...
        ~isempty(functionPath));


    if ~isempty(functionPath)

        fprintf( ...
            '   %s\n', ...
            functionPath);

    end

end


%% ========================================================================
%  PARAMETER FIELDS RELEVANT TO ADSORPTION
% =========================================================================

fprintf('\n');
fprintf('--- ADSORPTION PARAMETER STRUCTURE --------------------------\n\n');


p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


fprintf('Top-level parameter fields:\n');

disp(fieldnames(p));


if isfield(p,'adsorption')

    fprintf('p.adsorption fields:\n');

    disp(fieldnames(p.adsorption));

end


if isfield(p,'model')

    fprintf('p.model fields:\n');

    disp(fieldnames(p.model));

end


if isfield(p,'numerics')

    fprintf('p.numerics fields:\n');

    disp(fieldnames(p.numerics));

end


%% ========================================================================
%  COMPLETE
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17C-2A INSPECTION COMPLETE\n');
fprintf('============================================================\n\n');

fprintf( ...
    ['No model physics were changed.\n' ...
     'Use the output above to identify the exact validated adsorption\n' ...
     'simulation entry point before creating the V-HAB adapter.\n\n']);