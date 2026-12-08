function matrix = phase23_acceptance_suite(mode,varargin)
%PHASE23_ACCEPTANCE_SUITE Traceable 20-item verification and A-H checks.
% Tests actually executed are PASS/FAIL; unavailable integrations are
% UNVERIFIED. Any numerical failure is recorded, never silently skipped.
if nargin<1,mode='smoke';end
mode=lower(char(mode));
assert(any(strcmp(mode,{'smoke','full'})),'STEVE:Phase23:Mode','Use smoke/full.');
ip=inputParser;addParameter(ip,'Results',[]);addParameter(ip,'SaveDirectory','');
parse(ip,varargin{:});
labels={'Geometry and sorbent mass';'Zero adsorption';'Equilibrium limits'; ...
    'LDF response';'Gas/solid CO2 balance';'Energy balance'; ...
    'Adsorption/desorption sign';'Pressure-drop limits';'Pump disabled'; ...
    'Heater disabled';'Nominal regeneration';'Reduced effective pump'; ...
    'State at transitions';'Multi-cycle accounting';'Reproducibility'; ...
    'Spatial convergence';'ODE tolerance/time-step convergence'; ...
    'Calibration parameter validity';'GUI output equals exported values'; ...
    'MATLAB to V-HAB matter-port consistency'};
row=repmat(struct('index',NaN,'name','','status','UNVERIFIED', ...
    'evidence','','tolerance','','value',NaN),20,1);
for k=1:20,row(k).index=k;row(k).name=labels{k};end
% Standard 19 implementation tests; preserve their exact individual pass flags.
try
    b=STEVE_DigitalTwin.verification.runVerificationSuite();
    mapping={1,6,[3 5],[3 4],7,[10 15],4,[11 12],[],[8 9],[13 14 15],[], ...
        [16 17],[],18,[],[],[],[],[]};
    for k=1:numel(mapping)
        j=mapping{k};if isempty(j),continue;end
        ok=all([b.report(j).pass]);
        row(k).status=passfail(ok);
        row(k).evidence=sprintf('runVerificationSuite: test indices %s',mat2str(j));
        row(k).tolerance='As defined in the original 19-test suite';
        row(k).value=double(ok);
    end
catch ME
    for k=[1:8,10,11,13,15]
        row(k).status='FAIL';row(k).evidence=ME.message;
    end
end
try
    smoke=phase20_audit_smoke_check();
    for k=[9 12]
        row(k).status=passfail(smoke.passed);
        row(k).evidence='phase20_audit_smoke_check; dynamic vacuum and alpha=0';
        row(k).tolerance='CO2 relative residual <= 0.03';
        row(k).value=max(abs([smoke.dynamicVacuumClosure smoke.zeroSpeedVacuumClosure]));
    end
catch ME
    for k=[9 12],row(k).status='FAIL';row(k).evidence=ME.message;end
end
try
    cyc=phase21_full_cycle_regression('smoke');
    for k=[13 14]
        ok=cyc.passed;
        if strcmp(row(k).status,'FAIL'),ok=false;end
        row(k).status=passfail(ok);
        row(k).evidence='phase21_full_cycle_regression(smoke): phase timing, q/T and boundary gas';
        row(k).tolerance='q/T jumps <=1e-8; transfer residual <=1e-8 mol';
        row(k).value=double(ok);
    end
catch ME
    for k=[13 14],row(k).status='FAIL';row(k).evidence=ME.message;end
end
if isempty(ip.Results.Results)
    try
        numerical=phase23_numerical_studies(mode);
    catch ME
        numerical=[];
        for k=[16 17],row(k).status='FAIL';row(k).evidence=ME.message;end
    end
    results=[];
else
    results=ip.Results.Results;
    numerical=results.numerical;
end
if ~isempty(numerical)
    row(16).status=passfail(numerical.meshConverged);
    row(16).evidence='phase23_numerical_studies: axial cells 3/5/10/20 (+40 if needed)';
    row(16).tolerance='finest-pair <=5% endpoint, <=1 K peak T';
    row(16).value=numerical.meshFinestPairErrors.relativeLoading;
    ok=numerical.odeAdsorptionConverged && numerical.odeVacuumConverged && ...
        numerical.phaseTransitionStepStudy.passed;
    row(17).status=passfail(ok);
    row(17).evidence='phase23_numerical_studies: ode15s RelTol/AbsTol/MaxStep';
    row(17).tolerance='ads endpoints <=5%, <=1 K; vacuum <=2%, <=0.5 K';
    row(17).value=numerical.odeVacuumFinestPairErrors.relativePressure;
end
if ~isempty(results) && isfield(results,'nominalHoldout')
    warn=results.nominalHoldout.boundaryWarning;
    row(18).status=passfail(~warn);
    row(18).evidence='Frozen nominal fit within calibration bounds; near-bound warning';
    row(18).tolerance='not within 1% of q_s upper, or 10% of k_LDF lower bound';
    row(18).value=double(warn);
else
    row(18).status='UNVERIFIED';
    row(18).evidence='Run full pipeline for stored fit review; near-bound coefficients may remain non-identifiable';
end
row(19).status='UNVERIFIED';
row(19).evidence='Requires interactive GUI launch, plot callback and exported-file comparisons';
row(20).status='UNVERIFIED';
row(20).evidence='V-HAB vsys/matter-port execution with nonzero flows not performed by suite';
A=repmat(struct('scenario','','status','UNVERIFIED','evidence',''),8,1);
names={'A Single 80+80 min','B Six full cycles','C Reduced pumping', ...
    'D Delayed fault onset','E Held-out nominal merged CSV', ...
    'F GUI end-to-end','G V-HAB matter network','H Repeatability'};
for j=1:8,A(j).scenario=names{j};end
if ~isempty(results)
    isFull=strcmp(results.manifest.mode,'full');
    A(1).status=passfail(isFull && results.verification.durationCorrect);
    A(1).evidence='Full dynamic cycle within a six-cycle result';
    A(2).status=passfail(isFull && results.pair.nominal.totalDuration_s==960*60);
    A(2).evidence='Six complete 160-minute cycles';
    A(3).status=passfail(results.verification.severityCasesPass);
    A(3).evidence='Physics-generated severity sweep and conserved CO2';
    A(4).status=passfail(results.verification.durationCorrect && ...
        results.manifest.faultOnsetCycle>=2);
    A(4).evidence='Specified onset cycle, no sorbent capacity reset';
    if isFull
        A(5).status='EXECUTED';
        A(5).evidence='Frozen cycles 5-7 scored; assess each RMSE and parameter bounds before validating';
    end
end
A(6).evidence='Requires manual interactive MATLAB GUI tests';
A(7).evidence='Requires V-HAB core and port-level matter transfer';
try
    if ~isempty(results)
        % End-to-end reproducibility: rerun same initial state and control
        % for a single cycle; compare actual solver states numerically.
        p=results.parameters;
        c=results.pair.nominal.cycles{1};
        r=STEVE_DigitalTwin.model.cycleManager.runSingleCycle(p,c.initialState, ...
            'RegenerationMode','dynamic','AdsorptionTimeVector',c.adsorption.t, ...
            'DesorptionTimeVector',c.desorption.t);
        qerr=max(abs(c.desorption.q(:)-r.desorption.q(:)));
        perr=max(abs(c.desorption.pressure_Pa(:)-r.desorption.pressure_Pa(:)));
        A(8).status=passfail(qerr<=1e-8 && perr<=1e-4);
        A(8).evidence=sprintf('Same input/solver re-run: max q diff %.4g mol/kg; P diff %.4g Pa',qerr,perr);
    end
catch ME
    A(8).status='FAIL';A(8).evidence=ME.message;
end
matrix=struct('mode',mode,'checks20',row,'acceptanceAH',A, ...
    'counts',struct('passed',sum(strcmp({row.status},'PASS')), ...
    'failed',sum(strcmp({row.status},'FAIL')), ...
    'unverified',sum(strcmp({row.status},'UNVERIFIED'))), ...
    'realVHABVerified',false,'GUIVerified',false);
if ~isempty(ip.Results.SaveDirectory)
    folder=char(ip.Results.SaveDirectory);if ~isfolder(folder),mkdir(folder);end
    save(fullfile(folder,'acceptance.mat'),'matrix','-v7.3');
    writetable(struct2table(row),fullfile(folder,'requirements_20.csv'));
    writetable(struct2table(A),fullfile(folder,'acceptance_A_to_H.csv'));
end
fprintf('Phase23 acceptance: %d PASS, %d FAIL, %d UNVERIFIED of 20.\n', ...
    matrix.counts.passed,matrix.counts.failed,matrix.counts.unverified);
if matrix.counts.failed>0
    warning('STEVE:Phase23:AcceptanceFailures', ...
        '%d requirements have recorded failures.',matrix.counts.failed);
end
end
function s=passfail(ok)
if ok,s='PASS';else,s='FAIL';end
end
