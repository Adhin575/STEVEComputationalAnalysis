%% STEVE DIGITAL TWIN
%  Phase 9 - Formal Verification Suite
%
%  This script executes the complete formal implementation verification
%  suite for model functionality developed through Phases 1-8.
%
%  No model calibration or experimental validation occurs in this phase.

clear;
clc;
close all;


%% ========================================================================
%  HEADER
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 9 - Formal Verification Suite\n');
fprintf('============================================================\n\n');


fprintf('Verification parameter set: SYNTHETIC / UNCALIBRATED\n');
fprintf('Purpose: implementation verification only\n\n');


%% ========================================================================
%  RUN VERIFICATION SUITE
% =========================================================================

suite = ...
    STEVE_DigitalTwin.verification.runVerificationSuite();


report = ...
    suite.report;


%% ========================================================================
%  PRINT INDIVIDUAL TEST RESULTS
% =========================================================================

fprintf('\n');
fprintf('--- FORMAL VERIFICATION RESULTS -----------------------------\n\n');


for k = 1:suite.nTests

    if report(k).pass

        statusText = ...
            'PASS';

    else

        statusText = ...
            'FAIL';

    end


    fprintf( ...
        '[%s] Test %02d - %s\n', ...
        statusText, ...
        k, ...
        report(k).name);


    fprintf( ...
        '       %s\n', ...
        report(k).details);

end


%% ========================================================================
%  SUMMARY
% =========================================================================

fprintf('\n');
fprintf('--- VERIFICATION SUMMARY ------------------------------------\n');

fprintf( ...
    'Tests executed : %d\n', ...
    suite.nTests);

fprintf( ...
    'Tests passed   : %d\n', ...
    suite.nPassed);

fprintf( ...
    'Tests failed   : %d\n', ...
    suite.nFailed);


if suite.allPassed

    fprintf('\n');
    fprintf('All formal implementation-verification tests PASSED.\n');

else

    fprintf('\n');
    fprintf('One or more verification tests FAILED.\n');
    fprintf('Inspect the individual diagnostic messages above.\n');

end


%% ========================================================================
%  FIGURE 1 - VERIFICATION PASS/FAIL MATRIX
% =========================================================================

testNumber = ...
    (1:suite.nTests).';


passValues = ...
    double( ...
        [report.pass].');


figure(1);

bar( ...
    testNumber, ...
    passValues);

xlabel('Verification test number');

ylabel('Pass status');

title('Phase 9 - Formal Verification Test Status');

ylim([0 1.15]);

yticks([0 1]);

yticklabels( ...
    { ...
    'FAIL', ...
    'PASS' ...
    });

grid on;


%% ========================================================================
%  FIGURE 2 - NORMALIZED VERIFICATION RESIDUALS
%
%  Only tests with positive numerical tolerances are shown.
%
%  value / tolerance < 1 means the numerical criterion passed.
% =========================================================================

normalizedResidual = ...
    nan( ...
    suite.nTests, ...
    1);


for k = 1:suite.nTests

    if isfinite(report(k).value) && ...
            isfinite(report(k).tolerance) && ...
            report(k).tolerance > 0

        normalizedResidual(k) = ...
            abs(report(k).value) / ...
            report(k).tolerance;

    end

end


validResidual = ...
    isfinite(normalizedResidual) & ...
    normalizedResidual > 0;


if any(validResidual)

    figure(2);

    stem( ...
        testNumber(validResidual), ...
        normalizedResidual(validResidual), ...
        'filled', ...
        'LineWidth', ...
        1.2);

    set(gca, ...
        'YScale', ...
        'log');

    hold on;

    yline( ...
        1, ...
        '--', ...
        'Tolerance limit');

    xlabel('Verification test number');

    ylabel('|metric| / tolerance');

    title('Phase 9 - Normalized Verification Residuals');

    grid on;

end


%% ========================================================================
%  FINAL ASSERTION
%
%  The suite itself catches individual MATLAB errors so all diagnostics can
%  be printed. Only here do we stop if formal verification is incomplete.
% =========================================================================

assert( ...
    suite.allPassed, ...
    'Phase 9 failed: one or more formal verification tests did not pass.');


fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 9 FORMAL VERIFICATION SUITE PASSED\n');
fprintf('============================================================\n\n');