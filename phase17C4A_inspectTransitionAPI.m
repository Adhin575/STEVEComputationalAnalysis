%% STEVE DIGITAL TWIN
%  Phase 17C-4A
%  Adsorption <-> Regeneration Transition-State Contract Inspection
%
%  PURPOSE:
%
%  Before implementing automatic cyclic mode switching, inspect the exact
%  currently working APIs for:
%
%       RuntimeState
%       AdsorptionAdapter
%       RegenerationAdapter
%
%  This prevents us from inventing a state mapping or modifying already
%  verified Phase 17C-2 / 17C-3 code unnecessarily.
%
%  No model files are modified by this checker.


clear;
clc;
close all;


fprintf('\n');
fprintf('============================================================\n');
fprintf(' STEVE DIGITAL TWIN\n');
fprintf(' Phase 17C-4A - Transition-State Contract Inspection\n');
fprintf('============================================================\n\n');


%% ========================================================================
% 1. RESOLVE CLASSES
% =========================================================================

runtimePath = ...
    which('STEVE_VHAB.runtime.RuntimeState');


adsorptionAdapterPath = ...
    which('STEVE_VHAB.runtime.AdsorptionAdapter');


regenerationAdapterPath = ...
    which('STEVE_VHAB.runtime.RegenerationAdapter');


fprintf('RuntimeState:\n');
fprintf('  %s\n\n',runtimePath);


fprintf('AdsorptionAdapter:\n');
fprintf('  %s\n\n',adsorptionAdapterPath);


fprintf('RegenerationAdapter:\n');
fprintf('  %s\n\n',regenerationAdapterPath);


assert( ...
    ~isempty(runtimePath), ...
    'RuntimeState could not be resolved.');


assert( ...
    ~isempty(adsorptionAdapterPath), ...
    'AdsorptionAdapter could not be resolved.');


assert( ...
    ~isempty(regenerationAdapterPath), ...
    'RegenerationAdapter could not be resolved.');


fprintf('[PASS] All transition-relevant runtime classes resolve.\n\n');


%% ========================================================================
% 2. RUNTIMESTATE SOURCE
%
% IMPORTANT:
%
% type('STEVE_VHAB.runtime.RuntimeState') is not portable across all
% MATLAB/package configurations.
%
% We therefore read the exact resolved .m file directly.
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' RuntimeState source\n');
fprintf('============================================================\n\n');


runtimeSource = ...
    fileread(runtimePath);


fprintf('%s\n',runtimeSource);


%% ========================================================================
% 3. ADSORPTIONADAPTER SOURCE
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' AdsorptionAdapter source\n');
fprintf('============================================================\n\n');


adsorptionAdapterSource = ...
    fileread(adsorptionAdapterPath);


fprintf('%s\n',adsorptionAdapterSource);


%% ========================================================================
% 4. REGENERATIONADAPTER SOURCE
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' RegenerationAdapter source\n');
fprintf('============================================================\n\n');


regenerationAdapterSource = ...
    fileread(regenerationAdapterPath);


fprintf('%s\n',regenerationAdapterSource);


%% ========================================================================
% 5. CONSTRUCT BASE PARAMETER SET
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' RuntimeState behavioral inspection\n');
fprintf('============================================================\n\n');


p = ...
    STEVE_DigitalTwin.config.defaultParameters();


STEVE_DigitalTwin.config.validateParameters(p);


runtime = ...
    STEVE_VHAB.runtime.RuntimeState(p);


fprintf('[PASS] RuntimeState instantiated.\n\n');


%% ========================================================================
% 6. INITIAL SNAPSHOT
% =========================================================================

s0 = ...
    runtime.snapshot();


fprintf('Initial snapshot fields:\n\n');


disp(fieldnames(s0));


fprintf('\n');


fprintf( ...
    'Initial mode             : %s\n', ...
    s0.mode);


fprintf( ...
    'Initial mode elapsed time: %.12g s\n', ...
    s0.modeElapsedTime_s);


fprintf( ...
    'Initial alpha_v          : %.12g\n', ...
    s0.alpha_v);


fprintf( ...
    'Initial pressure         : %.12g Pa\n', ...
    s0.P_Pa);


fprintf( ...
    'Initial nCO2             : %.12g mol\n', ...
    s0.nCO2_mol);


%% ------------------------------------------------------------------------
% Inspect adsorption concentration field
% -------------------------------------------------------------------------

if isfield(s0,'C_mol_m3')

    fprintf( ...
        'Initial C vector size    : %d x %d\n', ...
        size(s0.C_mol_m3,1), ...
        size(s0.C_mol_m3,2));


    fprintf( ...
        'Initial mean C           : %.12g mol/m^3\n', ...
        mean(s0.C_mol_m3));

else

    fprintf( ...
        'Snapshot field C_mol_m3  : NOT PRESENT\n');

end


%% ------------------------------------------------------------------------
% Inspect loading field
% -------------------------------------------------------------------------

if isfield(s0,'q_mol_kg')

    fprintf( ...
        'Initial q vector size    : %d x %d\n', ...
        size(s0.q_mol_kg,1), ...
        size(s0.q_mol_kg,2));


    fprintf( ...
        'Initial mean q           : %.12g mol/kg\n', ...
        mean(s0.q_mol_kg));

else

    fprintf( ...
        'Snapshot field q_mol_kg  : NOT PRESENT\n');

end


%% ------------------------------------------------------------------------
% Inspect temperature field
% -------------------------------------------------------------------------

if isfield(s0,'T_K')

    fprintf( ...
        'Initial T vector size    : %d x %d\n', ...
        size(s0.T_K,1), ...
        size(s0.T_K,2));


    fprintf( ...
        'Initial mean T           : %.12g K\n', ...
        mean(s0.T_K));

else

    fprintf( ...
        'Snapshot field T_K       : NOT PRESENT\n');

end


fprintf('\n');


%% ========================================================================
% 7. MODE-TIMER BEHAVIOR
%
% We specifically need to establish whether setMode() resets
% modeElapsedTime_s.
% =========================================================================

fprintf('--- MODE TIMER TEST -----------------------------------------\n\n');


%% ------------------------------------------------------------------------
% Enter adsorption
% -------------------------------------------------------------------------

runtime.setMode( ...
    'ADSORPTION');


sAds0 = ...
    runtime.snapshot();


fprintf( ...
    'After setMode(ADSORPTION):    mode = %-12s | modeElapsed = %.12g s\n', ...
    sAds0.mode, ...
    sAds0.modeElapsedTime_s);


%% ------------------------------------------------------------------------
% Advance global clock to 10 s
% -------------------------------------------------------------------------

runtime.updateTime( ...
    10);


sAds10 = ...
    runtime.snapshot();


fprintf( ...
    'After updateTime(10):         mode = %-12s | modeElapsed = %.12g s\n', ...
    sAds10.mode, ...
    sAds10.modeElapsedTime_s);


%% ------------------------------------------------------------------------
% Advance global clock to 20 s
% -------------------------------------------------------------------------

runtime.updateTime( ...
    20);


sAds20 = ...
    runtime.snapshot();


fprintf( ...
    'After updateTime(20):         mode = %-12s | modeElapsed = %.12g s\n', ...
    sAds20.mode, ...
    sAds20.modeElapsedTime_s);


%% ------------------------------------------------------------------------
% Switch to regeneration
% -------------------------------------------------------------------------

runtime.setMode( ...
    'REGENERATION');


sReg0 = ...
    runtime.snapshot();


fprintf( ...
    'After setMode(REGENERATION):  mode = %-12s | modeElapsed = %.12g s\n', ...
    sReg0.mode, ...
    sReg0.modeElapsedTime_s);


%% ------------------------------------------------------------------------
% Advance global clock to 30 s
% -------------------------------------------------------------------------

runtime.updateTime( ...
    30);


sReg10 = ...
    runtime.snapshot();


fprintf( ...
    'After updateTime(30):         mode = %-12s | modeElapsed = %.12g s\n', ...
    sReg10.mode, ...
    sReg10.modeElapsedTime_s);


%% ------------------------------------------------------------------------
% Switch back to adsorption
% -------------------------------------------------------------------------

runtime.setMode( ...
    'ADSORPTION');


sAdsAgain = ...
    runtime.snapshot();


fprintf( ...
    'After setMode(ADSORPTION):    mode = %-12s | modeElapsed = %.12g s\n', ...
    sAdsAgain.mode, ...
    sAdsAgain.modeElapsedTime_s);


fprintf('\n');


%% ========================================================================
% 8. STATE-MUTATION BEHAVIOR
%
% Exercise the two runtime update interfaces independently so we can see
% which state variables each one changes.
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' RuntimeState mutation-interface inspection\n');
fprintf('============================================================\n\n');


%% ------------------------------------------------------------------------
% Fresh runtime
% -------------------------------------------------------------------------

runtimeMutation = ...
    STEVE_VHAB.runtime.RuntimeState(p);


sBefore = ...
    runtimeMutation.snapshot();


N = ...
    numel(sBefore.q_mol_kg);


%% ------------------------------------------------------------------------
% Construct clearly identifiable test values
% -------------------------------------------------------------------------

qTest = ...
    0.25 * ...
    ones(N,1);


TTest = ...
    310 * ...
    ones(N,1);


PTest = ...
    50000;


nCO2Test = ...
    1.0e-5;


fprintf('--- setPhysicalState() TEST ---------------------------------\n\n');


fprintf('Before setPhysicalState:\n');
fprintf('  mean q = %.12g mol/kg\n',mean(sBefore.q_mol_kg));
fprintf('  mean T = %.12g K\n',mean(sBefore.T_K));
fprintf('  P      = %.12g Pa\n',sBefore.P_Pa);
fprintf('  nCO2   = %.12g mol\n',sBefore.nCO2_mol);


if isfield(sBefore,'C_mol_m3')

    fprintf( ...
        '  mean C = %.12g mol/m^3\n', ...
        mean(sBefore.C_mol_m3));

end


runtimeMutation.setPhysicalState( ...
    qTest, ...
    TTest, ...
    PTest, ...
    nCO2Test);


sAfterPhysical = ...
    runtimeMutation.snapshot();


fprintf('\n');
fprintf('After setPhysicalState:\n');
fprintf('  mean q = %.12g mol/kg\n',mean(sAfterPhysical.q_mol_kg));
fprintf('  mean T = %.12g K\n',mean(sAfterPhysical.T_K));
fprintf('  P      = %.12g Pa\n',sAfterPhysical.P_Pa);
fprintf('  nCO2   = %.12g mol\n',sAfterPhysical.nCO2_mol);


if isfield(sAfterPhysical,'C_mol_m3')

    fprintf( ...
        '  mean C = %.12g mol/m^3\n', ...
        mean(sAfterPhysical.C_mol_m3));

end


fprintf('\n');


%% ========================================================================
% 9. ADSORPTION-STATE MUTATOR AVAILABILITY
%
% We do not guess the signature here.
%
% The exact source printed above is the authority for:
%
%       setAdsorptionState(...)
%
% and for what it writes.
% =========================================================================

fprintf('--- ADSORPTION MUTATOR DISCOVERY ----------------------------\n\n');


runtimeMethods = ...
    methods('STEVE_VHAB.runtime.RuntimeState');


hasSetAdsorptionState = ...
    any(strcmp(runtimeMethods,'setAdsorptionState'));


hasSetPhysicalState = ...
    any(strcmp(runtimeMethods,'setPhysicalState'));


hasSetMode = ...
    any(strcmp(runtimeMethods,'setMode'));


hasSetVacuumEffectiveness = ...
    any(strcmp(runtimeMethods,'setVacuumEffectiveness'));


fprintf( ...
    'setAdsorptionState available      : %d\n', ...
    hasSetAdsorptionState);


fprintf( ...
    'setPhysicalState available        : %d\n', ...
    hasSetPhysicalState);


fprintf( ...
    'setMode available                 : %d\n', ...
    hasSetMode);


fprintf( ...
    'setVacuumEffectiveness available  : %d\n', ...
    hasSetVacuumEffectiveness);


fprintf('\n');


%% ========================================================================
% 10. LIST PUBLIC METHODS
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' RuntimeState public methods\n');
fprintf('============================================================\n\n');


disp(runtimeMethods);


fprintf('\n');


%% ========================================================================
% 11. TRANSITION CONTRACT QUESTIONS
% =========================================================================

fprintf('\n');
fprintf('============================================================\n');
fprintf(' PHASE 17C-4A TRANSITION QUESTIONS\n');
fprintf('============================================================\n\n');


fprintf( ...
    'The following will be established from the source and tests above:\n\n');


fprintf('1. Does setMode() reset modeElapsedTime_s?\n');

fprintf('2. Is C(z) stored persistently in RuntimeState?\n');

fprintf('3. Does setPhysicalState() modify C(z)?\n');

fprintf('4. Does setAdsorptionState() modify nCO2?\n');

fprintf('5. What exact state does AdsorptionAdapter read on restart?\n');

fprintf('6. What exact state does RegenerationAdapter read on restart?\n');

fprintf('7. Is any automatic C(z) <-> nCO2 conversion already present?\n');

fprintf('8. What state conversion must occur at ADSORPTION -> REGENERATION?\n');

fprintf('9. What state conversion must occur at REGENERATION -> ADSORPTION?\n\n');


fprintf('============================================================\n');
fprintf(' PHASE 17C-4A INSPECTION COMPLETE\n');
fprintf('============================================================\n\n');