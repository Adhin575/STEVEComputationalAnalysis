%% STEVE DIGITAL TWIN
% Phase 17D-8A - Validation API Inspection
%
% This script does NOT modify any model physics.
% It inspects the exact existing Phase 12 validation contract so that the
% GUI adapter can consume it without guessing field names.

clear;
clc;
close all;
clear functions;
rehash;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 17D-8A - Validation API Inspection\n');
fprintf('============================================================\n\n');


%% ========================================================================
% INITIALIZE
% ========================================================================

vhab.init;

projectFolder = ...
    fullfile( ...
        pwd, ...
        'user', ...
        'PROJECT');


addpath(projectFolder);

rehash;


%% ========================================================================
% SHOW EXACT VALIDATION SOURCE
% ========================================================================

validationFunction = ...
    'STEVE_DigitalTwin.validation.validateAdsorptionCycle';


validationPath = ...
    which(validationFunction);


assert( ...
    ~isempty(validationPath), ...
    'Could not locate validateAdsorptionCycle.m');


fprintf('Validation function:\n%s\n\n',validationPath);


fprintf('============================================================\n');
fprintf(' VALIDATEADSORPTIONCYCLE SOURCE\n');
fprintf('============================================================\n\n');


type(validationPath);


%% ========================================================================
% LOAD EXPERIMENTAL DATA
% ========================================================================

preferredPath = ...
    fullfile( ...
        projectFolder, ...
        '+experimental data', ...
        '20220122.csv');


assert( ...
    isfile(preferredPath), ...
    'Could not locate 20220122.csv at the expected path.');


fprintf('\n');
fprintf('============================================================\n');
fprintf(' EXPERIMENTAL DATA\n');
fprintf('============================================================\n\n');


fprintf('Dataset:\n%s\n\n',preferredPath);


raw = ...
    STEVE_DigitalTwin.data.loadSTEVECSV( ...
        preferredPath);


data = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw, ...
        preferredPath);


cycle = ...
    STEVE_DigitalTwin.data.extractCycle( ...
        data, ...
        5);


fprintf('[PASS] Experimental Cycle 5 extracted.\n\n');


%% ========================================================================
% INSPECT CYCLE STRUCTURE
% ========================================================================

fprintf('============================================================\n');
fprintf(' CYCLE 5 TOP-LEVEL FIELDS\n');
fprintf('============================================================\n\n');


disp(fieldnames(cycle));


if isfield(cycle,'adsorption')

    fprintf('\n');
    fprintf('============================================================\n');
    fprintf(' CYCLE 5 ADSORPTION FIELDS\n');
    fprintf('============================================================\n\n');

    disp(fieldnames(cycle.adsorption));

end


if isfield(cycle,'desorption')

    fprintf('\n');
    fprintf('============================================================\n');
    fprintf(' CYCLE 5 DESORPTION FIELDS\n');
    fprintf('============================================================\n\n');

    disp(fieldnames(cycle.desorption));

end


%% ========================================================================
% CONFIGURED ADSORPTION PARAMETERS
% ========================================================================

backend = ...
    STEVE_App.services.BackendService( ...
        pwd, ...
        projectFolder);


p = ...
    backend.getConfiguredAdsorptionParameters();


fprintf('\n');
fprintf('============================================================\n');
fprintf(' FROZEN ADSORPTION PARAMETERS\n');
fprintf('============================================================\n\n');


fprintf('qSaturation   : %.12g mol/kg\n',p.model.qSaturation);
fprintf('langmuirBref  : %.12g 1/Pa\n',p.model.langmuirBref);
fprintf('kLDF          : %.12g 1/s\n',p.model.kLDF);
fprintf('langmuirTref  : %.12g K\n',p.model.langmuirTref);
fprintf('heatAdsorption: %.12g J/mol\n',p.model.heatAdsorption);
fprintf('UA            : %.12g W/K\n\n',p.model.UA);


%% ========================================================================
% EXECUTE VALIDATION
% ========================================================================

fprintf('============================================================\n');
fprintf(' RAW CYCLE 5 VALIDATION RESULT\n');
fprintf('============================================================\n\n');


try

    result = ...
        STEVE_DigitalTwin.validation.validateAdsorptionCycle( ...
            p, ...
            cycle);

    callOrder = ...
        'validateAdsorptionCycle(p,cycle)';

catch firstError

    fprintf('[INFO] Primary ordering failed:\n%s\n\n',firstError.message);


    result = ...
        STEVE_DigitalTwin.validation.validateAdsorptionCycle( ...
            cycle, ...
            p);

    callOrder = ...
        'validateAdsorptionCycle(cycle,p)';

end


fprintf('Successful call:\n%s\n\n',callOrder);


%% ========================================================================
% TOP-LEVEL RESULT FIELDS
% ========================================================================

fprintf('============================================================\n');
fprintf(' RESULT TOP-LEVEL FIELDS\n');
fprintf('============================================================\n\n');


disp(fieldnames(result));


%% ========================================================================
% RECURSIVE STRUCTURE INSPECTION
% ========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' RESULT STRUCTURE SUMMARY\n');
fprintf('============================================================\n\n');


inspectStruct(result,'result',0);


%% ========================================================================
% SPECIFIC COMMON FIELDS
% ========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' COMMON FIELD CONTENT CHECKS\n');
fprintf('============================================================\n\n');


commonFields = ...
    { ...
    'model', ...
    'simulation', ...
    'measurement', ...
    'experiment', ...
    'experimental', ...
    'detail', ...
    'RMSE', ...
    'rmse', ...
    'time', ...
    't', ...
    'normalizedOutlet' ...
    };


for k = 1:numel(commonFields)

    fieldName = ...
        commonFields{k};


    fprintf( ...
        '%-24s : %d\n', ...
        fieldName, ...
        isfield(result,fieldName));

end


%% ========================================================================
% DISPLAY SMALL NUMERIC VECTORS / SIZES
% ========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' NUMERIC FIELD SIZES\n');
fprintf('============================================================\n\n');


printNumericSizes(result,'result',0);


fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17D-8A INSPECTION COMPLETE\n');
fprintf('============================================================\n\n');


fprintf(['Copy the ENTIRE Command Window output and send it back.\n' ...
         'Do not modify ValidationService.m yet.\n\n']);


%% ========================================================================
% LOCAL FUNCTIONS
% ========================================================================

function inspectStruct(s,prefix,depth)

    if depth > 4
        return;
    end


    if ~isstruct(s)
        return;
    end


    if numel(s) ~= 1

        fprintf( ...
            '%s : struct array [%s]\n', ...
            prefix, ...
            mat2str(size(s)));

        return;

    end


    names = ...
        fieldnames(s);


    for i = 1:numel(names)

        name = ...
            names{i};


        value = ...
            s.(name);


        fullName = ...
            [prefix '.' name];


        if isstruct(value)

            fprintf( ...
                '%s : struct [%s]\n', ...
                fullName, ...
                mat2str(size(value)));


            inspectStruct( ...
                value, ...
                fullName, ...
                depth + 1);


        elseif iscell(value)

            fprintf( ...
                '%s : cell [%s]\n', ...
                fullName, ...
                mat2str(size(value)));


            if numel(value) <= 5

                for j = 1:numel(value)

                    if isstruct(value{j})

                        childName = ...
                            sprintf( ...
                                '%s{%d}', ...
                                fullName, ...
                                j);


                        inspectStruct( ...
                            value{j}, ...
                            childName, ...
                            depth + 1);

                    end

                end

            end


        elseif isnumeric(value)

            fprintf( ...
                '%s : numeric [%s]\n', ...
                fullName, ...
                mat2str(size(value)));


        elseif islogical(value)

            fprintf( ...
                '%s : logical [%s]\n', ...
                fullName, ...
                mat2str(size(value)));


        elseif ischar(value)

            fprintf( ...
                '%s : char [%s]\n', ...
                fullName, ...
                mat2str(size(value)));


        elseif isstring(value)

            fprintf( ...
                '%s : string [%s]\n', ...
                fullName, ...
                mat2str(size(value)));


        else

            fprintf( ...
                '%s : %s [%s]\n', ...
                fullName, ...
                class(value), ...
                mat2str(size(value)));

        end

    end

end


function printNumericSizes(s,prefix,depth)

    if depth > 4 || ~isstruct(s)
        return;
    end


    if numel(s) ~= 1
        return;
    end


    names = ...
        fieldnames(s);


    for i = 1:numel(names)

        name = ...
            names{i};


        value = ...
            s.(name);


        fullName = ...
            [prefix '.' name];


        if isnumeric(value)

            finiteCount = ...
                sum( ...
                    isfinite(value(:)));


            fprintf( ...
                '%-55s size=%-14s finite=%d\n', ...
                fullName, ...
                mat2str(size(value)), ...
                finiteCount);


        elseif isstruct(value)

            printNumericSizes( ...
                value, ...
                fullName, ...
                depth + 1);


        elseif iscell(value)

            if numel(value) <= 5

                for j = 1:numel(value)

                    if isstruct(value{j})

                        childName = ...
                            sprintf( ...
                                '%s{%d}', ...
                                fullName, ...
                                j);


                        printNumericSizes( ...
                            value{j}, ...
                            childName, ...
                            depth + 1);

                    end

                end

            end

        end

    end

end