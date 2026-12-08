%% STEVE DIGITAL TWIN
%  Phase 10 - Experimental Data Pipeline

clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 10 - Experimental Data Pipeline\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  FILE LOCATIONS
%
%  Select the two experimental CSV files interactively.
% =========================================================================

fprintf('\nSelect the first STEVE experimental dataset: 20220122.csv\n');

[fileName1, pathName1] = ...
    uigetfile( ...
        {'*.csv','CSV Files (*.csv)'}, ...
        'Select 20220122.csv');


if isequal(fileName1,0)

    error( ...
        'STEVE_DigitalTwin:FileSelectionCancelled', ...
        'Dataset 1 selection was cancelled.');

end


file1 = ...
    fullfile( ...
        pathName1, ...
        fileName1);


fprintf('\nSelected Dataset 1:\n%s\n', file1);



fprintf('\nSelect the second STEVE experimental dataset: 202201181_merged.csv\n');

[fileName2, pathName2] = ...
    uigetfile( ...
        {'*.csv','CSV Files (*.csv)'}, ...
        'Select 202201181_merged.csv');


if isequal(fileName2,0)

    error( ...
        'STEVE_DigitalTwin:FileSelectionCancelled', ...
        'Dataset 2 selection was cancelled.');

end


file2 = ...
    fullfile( ...
        pathName2, ...
        fileName2);


fprintf('\nSelected Dataset 2:\n%s\n\n', file2);
%% ========================================================================
%  LOAD
% =========================================================================

raw1 = ...
    STEVE_DigitalTwin.data.loadSTEVECSV(file1);


raw2 = ...
    STEVE_DigitalTwin.data.loadSTEVECSV(file2);


%% ========================================================================
%  CLEAN / STANDARDIZE
% =========================================================================

data1 = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw1, ...
        file1);


data2 = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw2, ...
        file2);


%% ========================================================================
%  SUMMARIES
% =========================================================================

summary1 = ...
    STEVE_DigitalTwin.data.summarizeExperiment(data1);


summary2 = ...
    STEVE_DigitalTwin.data.summarizeExperiment(data2);


%% ========================================================================
%  TEST 1 - SAMPLE RATE
% =========================================================================

assert( ...
    data1.sampleRate > 1.5 && ...
    data1.sampleRate < 2.5, ...
    'Test 1 failed: Dataset 1 sample rate is unexpected.');


assert( ...
    data2.sampleRate > 1.5 && ...
    data2.sampleRate < 2.5, ...
    'Test 1 failed: Dataset 2 sample rate is unexpected.');


fprintf('[PASS] Test 1 - Both datasets have approximately 2 Hz sampling\n');


%% ========================================================================
%  TEST 2 - TIME MONOTONICITY
% =========================================================================

assert( ...
    all(diff(data1.time) > 0), ...
    'Test 2 failed: Dataset 1 time is not strictly increasing.');


assert( ...
    all(diff(data2.time) > 0), ...
    'Test 2 failed: Dataset 2 time is not strictly increasing.');


fprintf('[PASS] Test 2 - Continuous experimental time is monotonic\n');


%% ========================================================================
%  TEST 3 - PHASE DETECTION
% =========================================================================

assert( ...
    any(data1.phase == "adsorption") && ...
    any(data1.phase == "desorption"), ...
    'Test 3 failed: Dataset 1 phase detection failed.');


assert( ...
    any(data2.phase == "adsorption") && ...
    any(data2.phase == "desorption"), ...
    'Test 3 failed: Dataset 2 phase detection failed.');


fprintf('[PASS] Test 3 - Adsorption and desorption phases detected\n');


%% ========================================================================
%  TEST 4 - CO2 INPUT RANGE
% =========================================================================

assert( ...
    summary1.adsorptionMedianCO2In_percent > 0.25 && ...
    summary1.adsorptionMedianCO2In_percent < 0.35, ...
    'Test 4 failed: Dataset 1 adsorption CO2 inlet is unexpected.');


assert( ...
    summary2.adsorptionMedianCO2In_percent > 0.25 && ...
    summary2.adsorptionMedianCO2In_percent < 0.35, ...
    'Test 4 failed: Dataset 2 adsorption CO2 inlet is unexpected.');


fprintf('[PASS] Test 4 - Adsorption inlet CO2 is near nominal 0.3%%\n');


%% ========================================================================
%  TEST 5 - NOMINAL ADSORPTION FLOW
% =========================================================================

assert( ...
    summary1.adsorptionMedianFlow_SLPM > 7 && ...
    summary1.adsorptionMedianFlow_SLPM < 9.5, ...
    'Test 5 failed: Dataset 1 adsorption flow is unexpected.');


assert( ...
    summary2.adsorptionMedianFlow_SLPM > 7 && ...
    summary2.adsorptionMedianFlow_SLPM < 9.5, ...
    'Test 5 failed: Dataset 2 adsorption flow is unexpected.');


fprintf('[PASS] Test 5 - Adsorption flow is consistent with ~8 SLPM operation\n');


%% ========================================================================
%  TEST 6 - VACUUM PRESENT
% =========================================================================

assert( ...
    summary1.minimumBedPressure_mmHg < 20, ...
    'Test 6 failed: Dataset 1 does not reach nominal vacuum range.');


assert( ...
    summary2.minimumBedPressure_mmHg < 20, ...
    'Test 6 failed: Dataset 2 does not reach nominal vacuum range.');


fprintf('[PASS] Test 6 - Both datasets reach below 20 mmHg\n');


%% ========================================================================
%  TEST 7 - TEMPERATURE DATA
% =========================================================================

assert( ...
    summary1.maximumBedTemperature_C > 180, ...
    'Test 7 failed: Dataset 1 does not show regeneration heating.');


assert( ...
    summary2.maximumBedTemperature_C > 180, ...
    'Test 7 failed: Dataset 2 does not show regeneration heating.');


fprintf('[PASS] Test 7 - Regeneration heating is present in both datasets\n');


%% ========================================================================
%  REPORT
% =========================================================================

fprintf('\n');
fprintf('--- DATASET 1 ------------------------------------------------\n');

fprintf('File                     : %s\n', summary1.sourceName);
fprintf('Samples                  : %d\n', summary1.nSamples);
fprintf('Duration                 : %.3f hr\n', summary1.duration_hours);
fprintf('Median sample rate       : %.3f Hz\n', summary1.sampleRate_Hz);
fprintf('Detected adsorption starts: %d\n', summary1.nCyclesDetected);
fprintf('Median adsorption CO2 in : %.4f %%\n', ...
    summary1.adsorptionMedianCO2In_percent);
fprintf('Median adsorption flow   : %.4f SLPM\n', ...
    summary1.adsorptionMedianFlow_SLPM);
fprintf('Minimum bed pressure     : %.4f mmHg\n', ...
    summary1.minimumBedPressure_mmHg);
fprintf('Maximum bed temperature  : %.3f C\n', ...
    summary1.maximumBedTemperature_C);


fprintf('\n');
fprintf('--- DATASET 2 ------------------------------------------------\n');

fprintf('File                     : %s\n', summary2.sourceName);
fprintf('Samples                  : %d\n', summary2.nSamples);
fprintf('Duration                 : %.3f hr\n', summary2.duration_hours);
fprintf('Median sample rate       : %.3f Hz\n', summary2.sampleRate_Hz);
fprintf('Detected adsorption starts: %d\n', summary2.nCyclesDetected);
fprintf('Median adsorption CO2 in : %.4f %%\n', ...
    summary2.adsorptionMedianCO2In_percent);
fprintf('Median adsorption flow   : %.4f SLPM\n', ...
    summary2.adsorptionMedianFlow_SLPM);
fprintf('Minimum bed pressure     : %.4f mmHg\n', ...
    summary2.minimumBedPressure_mmHg);
fprintf('Maximum bed temperature  : %.3f C\n', ...
    summary2.maximumBedTemperature_C);


%% ========================================================================
%  FIGURE 1 - PHASE / CO2 OVERVIEW
% =========================================================================

figure(1);

plot( ...
    data1.time / 3600, ...
    data1.CO2_in_percent, ...
    'LineWidth', ...
    1.0);

hold on;

plot( ...
    data1.time / 3600, ...
    data1.CO2_out_percent, ...
    'LineWidth', ...
    1.0);

xlabel('Elapsed time [hr]');
ylabel('CO_2 [%]');

title('Phase 10 - Dataset 1 CO_2 Overview');

legend( ...
    'Upstream CO_2', ...
    'Downstream CO_2', ...
    'Location', ...
    'best');

grid on;


%% ========================================================================
%  FIGURE 2 - TEMPERATURE OVERVIEW
% =========================================================================

figure(2);

plot( ...
    data1.time / 3600, ...
    data1.temperature_C, ...
    'LineWidth', ...
    0.8);

xlabel('Elapsed time [hr]');
ylabel('Bed temperature [C]');

title('Phase 10 - Dataset 1 Bed Thermocouples');

legend( ...
    'T1', ...
    'T2', ...
    'T3', ...
    'T4', ...
    'T5', ...
    'Location', ...
    'best');

grid on;


%% ========================================================================
%  FIGURE 3 - VACUUM PRESSURE
% =========================================================================

figure(3);

plot( ...
    data1.time / 3600, ...
    data1.bedPressure_mmHg, ...
    'LineWidth', ...
    1.0);

hold on;

yline(20,'--');

xlabel('Elapsed time [hr]');
ylabel('Bed inlet pressure [mmHg]');

title('Phase 10 - Dataset 1 Vacuum Pressure');

grid on;


%% ========================================================================
%  FIGURE 4 - PHASE CLASSIFICATION
% =========================================================================

phaseCode = ...
    zeros(size(data1.time));


phaseCode(data1.phase == "adsorption") = ...
    1;


phaseCode(data1.phase == "desorption") = ...
    -1;


figure(4);

plot( ...
    data1.time / 3600, ...
    phaseCode, ...
    'LineWidth', ...
    1.0);

xlabel('Elapsed time [hr]');
ylabel('Operating phase');

yticks([-1 0 1]);

yticklabels( ...
    { ...
    'Desorption', ...
    'Transition', ...
    'Adsorption' ...
    });

title('Phase 10 - Experimental Phase Classification');

grid on;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 10 EXPERIMENTAL DATA PIPELINE CHECKS PASSED\n');
fprintf('============================================================\n\n');