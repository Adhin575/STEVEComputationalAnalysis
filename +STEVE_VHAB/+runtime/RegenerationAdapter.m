classdef RegenerationAdapter < handle
    % REGENERATIONADAPTER
    %
    % STEVE Digital Twin
    %
    % Phase 17C-5A
    % V-HAB Regeneration Adapter with cycle-constant thermal capacitance.
    %
    %
    % Purpose:
    %
    %   Connect the persistent STEVE RuntimeState to:
    %
    %       STEVE_DigitalTwin.model.desorptionCycle.
    %           propagateMeasuredDutyVacuumState()
    %
    %
    % Persistent physical state:
    %
    %       q(z)
    %       T(z)
    %       P
    %       nCO2
    %
    %
    % Fault state:
    %
    %       alpha_v
    %
    %
    % Heater forcing:
    %
    %       measured heater-duty history
    %
    %
    % PHASE 17C-5A ADDITION:
    %
    %   Phase 14 calculates:
    %
    %       Cth =
    %           m_sorb * Cp_sorb
    %           + C_wall
    %           + n_gas,initial * Cp_gas
    %
    %   ONCE at regeneration-cycle start.
    %
    %   V-HAB executes regeneration as many short calls. Therefore this
    %   adapter now captures the Cth calculated during the FIRST propagation
    %   of each regeneration half-cycle and supplies that same value to all
    %   later continuation intervals.
    %
    %   A new Cth is initialized only when a new regeneration half-cycle
    %   begins.
    %
    %
    % TIME HANDLING:
    %
    %   propagateMeasuredDutyVacuumState() uses local time:
    %
    %       0 -> dt
    %
    %   but measured heater duty is a function of total regeneration time.
    %
    %   Therefore:
    %
    %       dutyTimeLocal
    %           =
    %       dutyTimeOriginal - modeElapsedTime
    %
    %   exactly as in the verified Phase 17C-3C adapter.


    properties (SetAccess = private)

        %% ================================================================
        % MODEL PARAMETERS
        % =================================================================

        p


        %% ================================================================
        % MEASURED HEATER-DUTY INPUT
        % =================================================================

        dutyTime_s

        dutyFraction

        effectiveHeaterPower_W


        %% ================================================================
        % PHASE 17C-5A
        % CYCLE-CONSTANT THERMAL CAPACITANCE
        % =================================================================

        cycleThermalCapacitance_J_K = NaN

        thermalCapacitanceInitializationCount = 0


        %% ================================================================
        % DIAGNOSTICS
        % =================================================================

        lastResult = []

        propagationCount = 0

        lastPhysicalStartTime_s = 0

        lastPhysicalEndTime_s = 0

    end


    methods

        %% =================================================================
        % CONSTRUCTOR
        % ==================================================================

        function this = RegenerationAdapter( ...
            p, ...
            cycle, ...
            effectiveHeaterPower_W)


            %% -------------------------------------------------------------
            % Validate base STEVE parameter structure
            % -------------------------------------------------------------

            STEVE_DigitalTwin.config.validateParameters(p);


            %% -------------------------------------------------------------
            % Effective heater power
            % -------------------------------------------------------------

            validateattributes( ...
                effectiveHeaterPower_W, ...
                {'numeric'}, ...
                {'scalar','real','finite','nonnegative'});


            %% -------------------------------------------------------------
            % Verify required regeneration parameters
            % -------------------------------------------------------------

            requiredParameters = ...
                [ ...
                p.model.qSaturation, ...
                p.model.langmuirBref, ...
                p.model.langmuirTref, ...
                p.model.heatAdsorption, ...
                p.model.kLDF, ...
                p.model.kLDFTref, ...
                p.model.kLDFActivationEnergy, ...
                p.model.sorbentCp, ...
                p.model.gasCpMolar, ...
                p.model.wallThermalCapacitance, ...
                p.model.UA, ...
                p.model.nominalPumpSpeed ...
                ];


            assert( ...
                all(isfinite(requiredParameters)), ...
                'STEVE_VHAB:RegenerationAdapter:NonFiniteParameters', ...
                ['RegenerationAdapter requires finite sorption, kinetic, ' ...
                 'thermal, and vacuum parameters.']);


            %% -------------------------------------------------------------
            % Validate experimental cycle structure
            % -------------------------------------------------------------

            assert( ...
                isstruct(cycle), ...
                'STEVE_VHAB:RegenerationAdapter:InvalidCycle', ...
                'Experimental cycle must be a structure.');


            assert( ...
                isfield(cycle,'desorption'), ...
                'STEVE_VHAB:RegenerationAdapter:MissingDesorption', ...
                'Experimental cycle does not contain desorption data.');


            requiredFields = ...
                { ...
                'time', ...
                'pressure_Pa', ...
                'temperatureMean_K', ...
                'heaterDutyCycle_percent' ...
                };


            for k = 1:numel(requiredFields)

                assert( ...
                    isfield(cycle.desorption,requiredFields{k}), ...
                    'STEVE_VHAB:RegenerationAdapter:MissingCycleField', ...
                    'Missing desorption field: %s', ...
                    requiredFields{k});

            end


            %% -------------------------------------------------------------
            % Extract raw desorption history
            %
            % Use the same validity logic as the verified Phase-14 fault
            % simulator so heater forcing remains unchanged.
            % -------------------------------------------------------------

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


            dutyPercent = ...
                dutyPercent(valid);


            assert( ...
                numel(tExp) >= 20, ...
                'STEVE_VHAB:RegenerationAdapter:InsufficientDutyData', ...
                'Insufficient valid measured-duty regeneration samples.');


            %% -------------------------------------------------------------
            % Shift experimental regeneration clock to zero
            % -------------------------------------------------------------

            tExp = ...
                tExp ...
                - ...
                tExp(1);


            %% -------------------------------------------------------------
            % Convert heater duty to fraction
            % -------------------------------------------------------------

            dutyFraction = ...
                min( ...
                    max(dutyPercent / 100,0), ...
                    1);


            %% -------------------------------------------------------------
            % Strict monotonicity
            % -------------------------------------------------------------

            assert( ...
                all(diff(tExp) > 0), ...
                'STEVE_VHAB:RegenerationAdapter:InvalidDutyTime', ...
                'Measured heater-duty time must be strictly increasing.');


            %% -------------------------------------------------------------
            % Store configuration
            % -------------------------------------------------------------

            this.p = ...
                p;


            this.dutyTime_s = ...
                tExp;


            this.dutyFraction = ...
                dutyFraction;


            this.effectiveHeaterPower_W = ...
                effectiveHeaterPower_W;


            %% -------------------------------------------------------------
            % Initialize Phase 17C-5A persistence state
            % -------------------------------------------------------------

            this.cycleThermalCapacitance_J_K = ...
                NaN;


            this.thermalCapacitanceInitializationCount = ...
                0;


            %% -------------------------------------------------------------
            % Report
            % -------------------------------------------------------------

            fprintf('\n');
            fprintf('------------------------------------------------------------\n');
            fprintf(' STEVE regeneration adapter initialized\n');
            fprintf(' Phase 17C-5A - cycle-constant Cth enabled\n');
            fprintf('------------------------------------------------------------\n');

            fprintf( ...
                'Duty samples       : %d\n', ...
                numel(this.dutyTime_s));

            fprintf( ...
                'Duty duration      : %.3f s\n', ...
                this.dutyTime_s(end));

            fprintf( ...
                'Heater power       : %.8f W\n', ...
                this.effectiveHeaterPower_W);

            fprintf( ...
                'Nominal pump speed : %.8e m^3/s\n', ...
                this.p.model.nominalPumpSpeed);

            fprintf( ...
                'UA                 : %.8f W/K\n', ...
                this.p.model.UA);

            fprintf( ...
                'Initial stored Cth : NaN - initialized at regen start\n');

            fprintf('------------------------------------------------------------\n\n');

        end


        %% =================================================================
        % ADVANCE ONE REGENERATION INTERVAL
        % ==================================================================

        function result = advance( ...
            this, ...
            runtimeState, ...
            dt_s)


            validateattributes( ...
                dt_s, ...
                {'numeric'}, ...
                {'scalar','real','finite','positive'});


            %% -------------------------------------------------------------
            % Persistent runtime snapshot
            % -------------------------------------------------------------

            state = ...
                runtimeState.snapshot();


            assert( ...
                strcmp(state.mode,'REGENERATION'), ...
                'STEVE_VHAB:RegenerationAdapter:WrongMode', ...
                ['RegenerationAdapter may only execute while runtime ' ...
                 'mode is REGENERATION.']);


            %% -------------------------------------------------------------
            % Current physical regeneration time
            %
            % RuntimeState global time is updated AFTER physical propagation.
            %
            % modeElapsedTime_s therefore represents the START of this
            % V-HAB propagation interval.
            % -------------------------------------------------------------

            regenerationStartTime_s = ...
                state.modeElapsedTime_s;


            regenerationEndTime_s = ...
                regenerationStartTime_s ...
                + ...
                dt_s;


            %% -------------------------------------------------------------
            % Detect start of a NEW regeneration half-cycle
            %
            % ModeTransitionManager -> RuntimeState.setMode('REGENERATION')
            % resets modeElapsedTime_s to zero.
            %
            % Therefore the first physical interval of every new
            % regeneration cycle begins with:
            %
            %       regenerationStartTime_s = 0
            %
            % Any Cth retained from a previous regeneration cycle must be
            % discarded here.
            % -------------------------------------------------------------

            isNewRegenerationCycle = ...
                regenerationStartTime_s ...
                <= ...
                1e-12;


            if isNewRegenerationCycle

                this.cycleThermalCapacitance_J_K = ...
                    NaN;

            end


            %% -------------------------------------------------------------
            % Shift measured-duty TIME AXIS into local propagation time.
            %
            % Example:
            %
            %   physical regeneration interval = 20 -> 30 s
            %
            %   local ODE interval             =  0 -> 10 s
            %
            % therefore:
            %
            %   dutyTimeLocal = dutyTimeOriginal - 20
            %
            % Duty VALUES themselves remain unchanged.
            % -------------------------------------------------------------

            dutyTimeLocal_s = ...
                this.dutyTime_s ...
                - ...
                regenerationStartTime_s;


            %% -------------------------------------------------------------
            % PHASE 17C-5A STATEFUL PROPAGATION
            %
            % First interval:
            %
            %   allow propagator to calculate Phase-14 Cth from actual
            %   cycle-start P/T.
            %
            % Later intervals:
            %
            %   explicitly pass the SAME Cth.
            % -------------------------------------------------------------

            if ~isfinite(this.cycleThermalCapacitance_J_K)

                %% ---------------------------------------------------------
                % First propagation of this regeneration half-cycle
                % ----------------------------------------------------------

                result = ...
                    STEVE_DigitalTwin.model.desorptionCycle. ...
                    propagateMeasuredDutyVacuumState( ...
                        this.p, ...
                        state.q_mol_kg, ...
                        state.T_K, ...
                        state.P_Pa, ...
                        state.nCO2_mol, ...
                        state.alpha_v, ...
                        this.effectiveHeaterPower_W, ...
                        dutyTimeLocal_s, ...
                        this.dutyFraction, ...
                        [0; dt_s]);


                %% ---------------------------------------------------------
                % Capture the exact Cth used by the propagator
                % ----------------------------------------------------------

                this.cycleThermalCapacitance_J_K = ...
                    result.thermalCapacitance_J_K;


                this.thermalCapacitanceInitializationCount = ...
                    this.thermalCapacitanceInitializationCount ...
                    + ...
                    1;


                fprintf( ...
                    ['STEVE regeneration Cth initialized | ' ...
                     'regen start = %.6f s | ' ...
                     'Cth = %.12f J/K | ' ...
                     'initialization count = %d\n'], ...
                    regenerationStartTime_s, ...
                    this.cycleThermalCapacitance_J_K, ...
                    this.thermalCapacitanceInitializationCount);


            else

                %% ---------------------------------------------------------
                % Continuation propagation
                %
                % Supply cycle-start Cth explicitly.
                % ----------------------------------------------------------

                result = ...
                    STEVE_DigitalTwin.model.desorptionCycle. ...
                    propagateMeasuredDutyVacuumState( ...
                        this.p, ...
                        state.q_mol_kg, ...
                        state.T_K, ...
                        state.P_Pa, ...
                        state.nCO2_mol, ...
                        state.alpha_v, ...
                        this.effectiveHeaterPower_W, ...
                        dutyTimeLocal_s, ...
                        this.dutyFraction, ...
                        [0; dt_s], ...
                        'ThermalCapacitance_J_K', ...
                        this.cycleThermalCapacitance_J_K);

            end


            %% -------------------------------------------------------------
            % Verify propagator used requested cycle Cth
            % -------------------------------------------------------------

            CthUseError = ...
                abs( ...
                    result.thermalCapacitance_J_K ...
                    - ...
                    this.cycleThermalCapacitance_J_K);


            assert( ...
                CthUseError < 1e-12, ...
                'STEVE_VHAB:RegenerationAdapter:CthPersistenceFailure', ...
                ['Regeneration propagation did not use the stored ' ...
                 'cycle thermal capacitance.']);


            %% -------------------------------------------------------------
            % Terminal state
            % -------------------------------------------------------------

            qEnd = ...
                result.finalState.q_mol_kg;


            TEnd = ...
                result.finalState.T_K;


            PEnd = ...
                result.finalState.P_Pa;


            nCO2End = ...
                result.finalState.nCO2_mol;


            %% -------------------------------------------------------------
            % Persist physical state
            % -------------------------------------------------------------

            runtimeState.setPhysicalState( ...
                qEnd, ...
                TEnd, ...
                PEnd, ...
                nCO2End);


            %% -------------------------------------------------------------
            % Diagnostics
            % -------------------------------------------------------------

            this.lastResult = ...
                result;


            this.propagationCount = ...
                this.propagationCount ...
                + ...
                1;


            this.lastPhysicalStartTime_s = ...
                regenerationStartTime_s;


            this.lastPhysicalEndTime_s = ...
                regenerationEndTime_s;

        end

    end

end