%% STEVE DIGITAL TWIN
%  Phase 17C-3B - Stateful Regeneration Propagator Regression
%
%  Purpose:
%
%  Verify that:
%
%       propagateMeasuredDutyVacuumState()
%
%  reproduces the existing validated Phase-14
%
%       simulateFixedInitialLoadingVacuumFault()
%
%  for identical:
%
%       initial loading
%       initial temperature
%       initial pressure
%       initial CO2 inventory
%       heater duty
%       heater power
%       vacuum effectiveness
%       model parameters
%
%  The comparison is performed for:
%
%       alpha_v = 1.000000  nominal
%       alpha_v = 0.733905  illustrative simulated degraded-vacuum reference


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 17C-3B - Stateful Regeneration Regression\n');
fprintf('============================================================\n\n');


%% ========================================================================
%  SELECT NOMINAL EXPERIMENTAL DATA
% =========================================================================

fprintf('Using bundled nominal baseline (automatic selection).\n\n');


filePath = STEVE_DigitalTwin.data.locateFaultStudyNominalCSV(fileparts(mfilename('fullpath')));
[~,fileName,ext] = fileparts(filePath);
fileName = [fileName ext];


fprintf( ...
    'Selected file:\n%s\n\n', ...
    filePath);


%% ========================================================================
%  LOAD EXPERIMENTAL DATA
% =========================================================================

raw = ...
    STEVE_DigitalTwin.data.loadSTEVECSV( ...
        filePath);


data = ...
    STEVE_DigitalTwin.data.cleanExperimentalData( ...
        raw, ...
        filePath);


cycleNumber = ...
    2;


cycle = ...
    STEVE_DigitalTwin.data.extractCycle( ...
        data, ...
        cycleNumber);


fprintf( ...
    '[PASS] Nominal Cycle %d extracted.\n\n', ...
    cycleNumber);


%% ========================================================================
%  FROZEN MODEL PARAMETERS
% =========================================================================

p = ...
    STEVE_DigitalTwin.config.defaultParameters();


%% ------------------------------------------------------------------------
%  Phase 11 conditional adsorption parameters
% -------------------------------------------------------------------------

p.model.qSaturation = ...
    20.0;


p.model.langmuirBref = ...
    8.78915717e-3;


p.model.langmuirTref = ...
    294.0;


p.model.kLDF = ...
    1.53241493e-5;

% Use consistent nominal adsorption reference in physical integration checks.
p = STEVE_DigitalTwin.config.loadSharedAdsorptionReference(p);



%% ------------------------------------------------------------------------
%  Phase 13H operational regeneration reference
%
%  These remain conditional effective parameters rather than independently
%  identified zeolite material constants.
% -------------------------------------------------------------------------

p.model.heatAdsorption = ...
    70000;


p.model.kLDFTref = ...
    294.0;


p.model.kLDFActivationEnergy = ...
    0;


%% ------------------------------------------------------------------------
%  Thermal-capacitance quantities retained by regeneration model
% -------------------------------------------------------------------------

p.model.sorbentCp = ...
    900;


p.model.gasCpMolar = ...
    29.1;


p.model.wallThermalCapacitance = ...
    40;


%% ------------------------------------------------------------------------
%  Frozen Phase 13F thermal model
% -------------------------------------------------------------------------

p.model.UA = ...
    0.08136885;


effectiveHeaterPower_W = ...
    15.48460158;


%% ------------------------------------------------------------------------
%  Frozen Phase 13A nominal effective vacuum speed
% -------------------------------------------------------------------------

p.model.nominalPumpSpeed = ...
    1.02457554e-5;


%% ------------------------------------------------------------------------
%  Nominal fault setting stored in parameter structure
% -------------------------------------------------------------------------

p.fault.vacuumEffectivenessNominal = ...
    1.0;


STEVE_DigitalTwin.config.validateParameters(p);


fprintf('[PASS] Frozen Phase 13/14 regeneration parameters loaded.\n\n');


fprintf('Nominal pump speed       : %.8e m^3/s\n', ...
    p.model.nominalPumpSpeed);

fprintf('Effective heater power   : %.8f W\n', ...
    effectiveHeaterPower_W);

fprintf('UA                       : %.8f W/K\n', ...
    p.model.UA);

fprintf('Reference |dH|           : %.3f kJ/mol\n', ...
    p.model.heatAdsorption / 1000);

fprintf('Reference kinetic E_k    : %.3f kJ/mol\n\n', ...
    p.model.kLDFActivationEnergy / 1000);


%% ========================================================================
%  PHASE-14 INITIAL LOADING
%
%  Cycle-2 fixed pre-regeneration loading from the verified Phase 14A
%  analysis.
%
%  Both the reference simulator and the new propagator use exactly the
%  same value, so this test isolates API/state-propagation equivalence.
% =========================================================================

initialLoading_mol_kg = ...
    11.352689;


fprintf( ...
    'Regression initial loading : %.6f mol/kg\n\n', ...
    initialLoading_mol_kg);


%% ========================================================================
%  CLEAN EXPERIMENTAL DESORPTION INPUT
%
%  This reproduces the input processing performed by
%  simulateFixedInitialLoadingVacuumFault().
% =========================================================================

tExp = ...
    cycle.desorption.time(:);


PExp = ...
    cycle.desorption.pressure_Pa(:);


TExp = ...
    cycle.desorption.temperatureMean_K(:);


dutyPercent = ...
    cycle.desorption.heaterDutyCycle_percent(:);


valid = ...
    isfinite(tExp) ...
    & ...
    isfinite(PExp) ...
    & ...
    isfinite(TExp) ...
    & ...
    isfinite(dutyPercent) ...
    & ...
    PExp > 0;


tExp = ...
    tExp(valid);


PExp = ...
    PExp(valid);


TExp = ...
    TExp(valid);


dutyPercent = ...
    dutyPercent(valid);


assert( ...
    numel(tExp) >= 20, ...
    'Insufficient valid desorption samples.');


tExp = ...
    tExp ...
    - ...
    tExp(1);


dutyFraction = ...
    min( ...
        max(dutyPercent / 100,0), ...
        1);


%% ========================================================================
%  RECONSTRUCT EXACT PHASE-14 INITIAL STATE
% =========================================================================

Rgas = ...
    8.314462618;


Ac = ...
    pi * ...
    p.bed.innerDiameter^2 / ...
    4;


Vbed = ...
    Ac * ...
    p.bed.length;


Vvoid = ...
    p.bed.voidFraction * ...
    Vbed;


N = ...
    p.numerics.nAxialCells;


q0 = ...
    initialLoading_mol_kg * ...
    ones(N,1);


T0 = ...
    TExp(1) * ...
    ones(N,1);


P0 = ...
    PExp(1);


nTotal0 = ...
    P0 * ...
    Vvoid / ...
    (Rgas * TExp(1));


nCO20 = ...
    p.adsorption.yCO2_in * ...
    nTotal0;


%% ========================================================================
%  PHASE-14 TIME GRID
% =========================================================================

tf = ...
    min( ...
        p.desorption.duration, ...
        tExp(end));


timeVector = ...
    (0:5:tf).';


if timeVector(end) < tf

    timeVector = ...
        [ ...
        timeVector
        tf ...
        ];

end


fprintf('Initial pressure         : %.6f mmHg\n', ...
    P0 / 133.32236842105263);

fprintf('Initial temperature      : %.6f K\n', ...
    mean(T0));

fprintf('Initial nCO2             : %.8e mol\n', ...
    nCO20);

fprintf('Regression duration      : %.3f s\n', ...
    tf);

fprintf('Regression grid points   : %d\n\n', ...
    numel(timeVector));


%% ========================================================================
%  TEST CASES
% =========================================================================

alphaCases = ...
    [ ...
    1.000000
    0.733905 ...
    ];


caseNames = ...
    { ...
    'Nominal vacuum'
    'Degraded vacuum' ...
    };


allPass = ...
    true;


%% ========================================================================
%  LOOP OVER NOMINAL AND FAULT CASES
% =========================================================================

for iCase = 1:numel(alphaCases)

    alpha_v = ...
        alphaCases(iCase);


    fprintf('\n');
    fprintf('============================================================\n');
    fprintf(' %s\n',caseNames{iCase});
    fprintf(' alpha_v = %.6f\n',alpha_v);
    fprintf('============================================================\n\n');


    %% --------------------------------------------------------------------
    % Existing validated Phase-14 simulator
    % ---------------------------------------------------------------------

    reference = ...
        STEVE_DigitalTwin.analysis.regeneration. ...
        simulateFixedInitialLoadingVacuumFault( ...
            p, ...
            cycle, ...
            effectiveHeaterPower_W, ...
            initialLoading_mol_kg, ...
            alpha_v);


    fprintf('[PASS] Existing Phase-14 reference simulation completed.\n');


    %% --------------------------------------------------------------------
    % New stateful propagator
    % ---------------------------------------------------------------------

    stateful = ...
        STEVE_DigitalTwin.model.desorptionCycle. ...
        propagateMeasuredDutyVacuumState( ...
            p, ...
            q0, ...
            T0, ...
            P0, ...
            nCO20, ...
            alpha_v, ...
            effectiveHeaterPower_W, ...
            tExp, ...
            dutyFraction, ...
            timeVector);


    fprintf('[PASS] Stateful regeneration propagation completed.\n\n');


    %% --------------------------------------------------------------------
    % Ensure grids agree
    % ---------------------------------------------------------------------

    assert( ...
        numel(reference.t_s) == numel(stateful.t_s), ...
        'Reference and stateful time-grid lengths differ.');


    timeError = ...
        max( ...
            abs( ...
                reference.t_s ...
                - ...
                stateful.t_s));


    %% --------------------------------------------------------------------
    % Compare observable trajectories
    % ---------------------------------------------------------------------

    qError = ...
        max( ...
            abs( ...
                reference.meanLoading_mol_kg ...
                - ...
                stateful.meanLoading_mol_kg));


    TError = ...
        max( ...
            abs( ...
                reference.meanTemperature_K ...
                - ...
                stateful.meanTemperature_K));


    PError = ...
        max( ...
            abs( ...
                reference.pressure_Pa ...
                - ...
                stateful.pressure_Pa));


    %% --------------------------------------------------------------------
    % Relative pressure metric
    % ---------------------------------------------------------------------

    pressureScale = ...
        max( ...
            max(abs(reference.pressure_Pa)), ...
            1);


    PRelativeError = ...
        PError / ...
        pressureScale;


    %% --------------------------------------------------------------------
    % Report
    % ---------------------------------------------------------------------

    fprintf('Maximum time difference : %.12e s\n', ...
        timeError);

    fprintf('Maximum q difference    : %.12e mol/kg\n', ...
        qError);

    fprintf('Maximum T difference    : %.12e K\n', ...
        TError);

    fprintf('Maximum P difference    : %.12e Pa\n', ...
        PError);

    fprintf('Relative P difference   : %.12e\n\n', ...
        PRelativeError);


    %% --------------------------------------------------------------------
    % Regression tolerances
    %
    % The equations, initial states, duty history, solver tolerances and
    % output grid are intended to be identical.
    %
    % Differences should therefore be extremely small.
    % ---------------------------------------------------------------------

    timeTolerance = ...
        1e-12;


    qTolerance = ...
        1e-8;


    TTolerance = ...
        1e-7;


    PTolerance_Pa = ...
        1e-4;


    timePass = ...
        timeError <= timeTolerance;


    qPass = ...
        qError <= qTolerance;


    TPass = ...
        TError <= TTolerance;


    PPass = ...
        PError <= PTolerance_Pa;


    fprintf('Time regression pass : %d\n',timePass);
    fprintf('q regression pass    : %d\n',qPass);
    fprintf('T regression pass    : %d\n',TPass);
    fprintf('P regression pass    : %d\n',PPass);


    casePass = ...
        timePass ...
        && ...
        qPass ...
        && ...
        TPass ...
        && ...
        PPass;


    fprintf('\n');
    fprintf('Case regression pass : %d\n',casePass);


    allPass = ...
        allPass ...
        && ...
        casePass;

end


%% ========================================================================
%  STATEFUL CONTINUATION SANITY CHECK
%
%  Verify that the stateful propagator can restart from its own terminal
%  q/T/P/nCO2 state.
%
%  IMPORTANT:
%
%  Heater duty is a function of regeneration elapsed time.
%
%  The first propagation covers:
%
%       regeneration time 0 -> 10 s
%
%  The second propagation uses local solver time 0 -> 10 s, corresponding
%  to physical regeneration time 10 -> 20 s.
%
%  Therefore the measured-duty TIME COORDINATES are shifted by 10 s while
%  the measured duty VALUES remain unchanged.
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' STATE-CONTINUATION INTERFACE CHECK\n');
fprintf('============================================================\n\n');


alpha_v = ...
    0.733905;


dtTest_s = ...
    10;


%% ------------------------------------------------------------------------
% First interval: physical regeneration time 0 -> 10 s
% -------------------------------------------------------------------------

firstStep = ...
    STEVE_DigitalTwin.model.desorptionCycle. ...
    propagateMeasuredDutyVacuumState( ...
        p, ...
        q0, ...
        T0, ...
        P0, ...
        nCO20, ...
        alpha_v, ...
        effectiveHeaterPower_W, ...
        tExp, ...
        dutyFraction, ...
        [0; dtTest_s]);


fprintf( ...
    '[PASS] First 10-second stateful interval completed.\n');


%% ------------------------------------------------------------------------
% Second interval: physical regeneration time 10 -> 20 s
%
% Shift the measured-duty TIME axis only.
%
% Example:
%
%       original measured time = 10 s
%
% becomes:
%
%       local continuation time = 0 s
%
% Duty values themselves must NOT be re-interpolated here.
% -------------------------------------------------------------------------

continuationDutyTime_s = ...
    tExp ...
    - ...
    dtTest_s;


continuationDutyFraction = ...
    dutyFraction;


%% ------------------------------------------------------------------------
% Sanity check shifted duty history
% -------------------------------------------------------------------------

assert( ...
    all(isfinite(continuationDutyTime_s)), ...
    'Shifted continuation duty time contains non-finite values.');


assert( ...
    all(isfinite(continuationDutyFraction)), ...
    'Continuation duty fraction contains non-finite values.');


assert( ...
    all(diff(continuationDutyTime_s) > 0), ...
    'Shifted continuation duty time is not strictly increasing.');


fprintf( ...
    '[PASS] Continuation heater-duty history prepared.\n');


%% ------------------------------------------------------------------------
% Continue from terminal state of first interval
% -------------------------------------------------------------------------

continuedStep = ...
    STEVE_DigitalTwin.model.desorptionCycle. ...
    propagateMeasuredDutyVacuumState( ...
        p, ...
        firstStep.finalState.q_mol_kg, ...
        firstStep.finalState.T_K, ...
        firstStep.finalState.P_Pa, ...
        firstStep.finalState.nCO2_mol, ...
        alpha_v, ...
        effectiveHeaterPower_W, ...
        continuationDutyTime_s, ...
        continuationDutyFraction, ...
        [0; dtTest_s]);


fprintf( ...
    '[PASS] Second 10-second stateful interval completed.\n\n');


%% ------------------------------------------------------------------------
% Verify finite terminal state
% -------------------------------------------------------------------------

continuationFinite = ...
    all(isfinite(continuedStep.finalState.q_mol_kg)) ...
    && ...
    all(isfinite(continuedStep.finalState.T_K)) ...
    && ...
    isfinite(continuedStep.finalState.P_Pa) ...
    && ...
    isfinite(continuedStep.finalState.nCO2_mol);


%% ------------------------------------------------------------------------
% Verify physical terminal state
% -------------------------------------------------------------------------

continuationPhysical = ...
    all(continuedStep.finalState.q_mol_kg >= 0) ...
    && ...
    all(continuedStep.finalState.T_K > 0) ...
    && ...
    continuedStep.finalState.P_Pa > 0 ...
    && ...
    continuedStep.finalState.nCO2_mol >= 0;


fprintf( ...
    'Continuation state finite   : %d\n', ...
    continuationFinite);


fprintf( ...
    'Continuation state physical : %d\n', ...
    continuationPhysical);


allPass = ...
    allPass ...
    && ...
    continuationFinite ...
    && ...
    continuationPhysical;


%% ========================================================================
%  FINAL RESULT
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17C-3B RESULT\n');
fprintf('============================================================\n\n');


fprintf('Nominal Phase-14 regression        : see above\n');
fprintf('Fault Phase-14 regression          : see above\n');
fprintf('Stateful continuation interface    : %d\n', ...
    continuationFinite && continuationPhysical);

fprintf('\n');
fprintf('Overall Phase 17C-3B readiness     : %d\n', ...
    allPass);


assert( ...
    allPass, ...
    ['Phase 17C-3B failed. Do not create the V-HAB regeneration ' ...
     'adapter until the Phase-14 regression passes.']);


fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17C-3B STATEFUL REGENERATION PROPAGATOR VERIFIED\n');
fprintf('============================================================\n\n');