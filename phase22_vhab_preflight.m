function report = phase22_vhab_preflight(varargin)
%PHASE22_VHAB_PREFLIGHT Standalone adapter test and V-HAB prerequisite check.
% This DOES NOT execute a V-HAB matter-network simulation.
parser=inputParser;
addParameter(parser,'InitializeVHAB',false,@(x)islogical(x)&&isscalar(x));
parse(parser,varargin{:});
project=fileparts(mfilename('fullpath'));
report=struct('project',project,'vhabCoreDiscovered',false, ...
    'vhabInitialized',false,'vhabSystemExecVerified',false, ...
    'matterBranchFlowsVerified',false,'bidirectionalMatterCoupling',false, ...
    'standaloneTransitionPassed',false,'gasHandoffResidual_mol',NaN, ...
    'missingRuntimeClasses',{{}},'status','');
classes={'STEVE_VHAB.runtime.RuntimeState', ...
    'STEVE_VHAB.runtime.AdsorptionAdapter', ...
    'STEVE_VHAB.runtime.RegenerationAdapter', ...
    'STEVE_VHAB.runtime.ModeTransitionManager'};
for k=1:numel(classes)
    if isempty(which(classes{k})),report.missingRuntimeClasses{end+1}=classes{k};end
end
assert(isempty(report.missingRuntimeClasses), ...
    'STEVE:Phase22:MissingAdapter','Packaged STEVE runtime classes are missing.');
report.vhabCoreDiscovered=~isempty(which('vsys')) && ...
    ~isempty(which('simulation.infrastructure')) && ...
    (~isempty(which('vhab.init')) || ~isempty(which('vhab')));
if report.vhabCoreDiscovered && parser.Results.InitializeVHAB
    try
        vhab.init;
        report.vhabInitialized=true;
    catch ME
        report.vhabInitializationError=sprintf('%s: %s',ME.identifier,ME.message);
    end
end
% Test custom runtime objects WITHOUT depending on the V-HAB core.
p=STEVE_DigitalTwin.verification.verificationParameters();
state=STEVE_VHAB.runtime.RuntimeState(p);
state.setMode('ADSORPTION');
manager=STEVE_VHAB.runtime.ModeTransitionManager();
manager.transitionToRegeneration(state);
q0=state.q_mol_kg;T0=state.T_K;
P0=2500;
V=pi*p.bed.innerDiameter^2/4*p.bed.length*p.bed.voidFraction;
nTotal=P0*V/(p.constants.R*mean(T0));
state.setPhysicalState(q0,T0,P0,nTotal*0.2);
manager.transitionToAdsorption(state);
a=manager.lastGasTransitionAudit;
assert(abs(a.CO2Residual_mol)<1e-8 && ...
    max(abs(state.q_mol_kg-q0))<1e-12 && ...
    max(abs(state.T_K-T0))<1e-12 && ...
    state.cycleIndex==2 && strcmp(state.mode,'ADSORPTION'), ...
    'STEVE:Phase22:StateHandoffFailure','Adapter gas handoff did not close.');
report.gasHandoffResidual_mol=a.CO2Residual_mol;
report.standaloneTransitionPassed=true;
report.status='Standalone adapter state transition PASS; real V-HAB execution UNVERIFIED';
fprintf('%s\n',report.status);
if ~report.vhabCoreDiscovered
    fprintf('External V-HAB core unavailable on MATLAB path.\n');
else
    fprintf('External V-HAB classes detected; actual port-level execution remains unverified.\n');
end
end
