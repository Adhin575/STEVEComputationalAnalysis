classdef AdsorptionAdapter < handle
    % ADSORPTIONADAPTER
    %
    % STEVE Digital Twin
    % Phase 17C-2 - V-HAB Adsorption Adapter
    %
    % Purpose:
    %
    %   Connect the persistent V-HAB RuntimeState to the existing
    %   validated STEVE thermal adsorption solver.
    %
    % Governing adsorption physics are NOT duplicated in this class.
    %
    % The actual propagation remains:
    %
    %   STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal()


    properties (SetAccess = private)

        p

        lastResult = []

        propagationCount = 0

    end


    methods

        %% =================================================================
        % CONSTRUCTOR
        % ==================================================================

        function this = AdsorptionAdapter(p)

            STEVE_DigitalTwin.config.validateParameters(p);


            %% -------------------------------------------------------------
            % Respect the caller's calibrated model. The previous adapter
            % replaced qSaturation, bRef, kLDF, DeltaH, Cp and UA with
            % hardcoded Phase-11/12 constants, even when the GUI supplied
            % the later cyclic calibration to both adapters. This made
            % displayed scenario parameters differ from simulated physics.
            % Unidentified coefficients remain errors, not assumed values.
            %% -------------------------------------------------------------

            %% -------------------------------------------------------------
            % Verify resulting parameter structure
            % -------------------------------------------------------------

            STEVE_DigitalTwin.config.validateParameters(p);


            requiredParameters = ...
                [ ...
                p.model.qSaturation, ...
                p.model.langmuirBref, ...
                p.model.langmuirTref, ...
                p.model.heatAdsorption, ...
                p.model.kLDF, ...
                p.model.sorbentCp, ...
                p.model.gasCpMolar, ...
                p.model.wallThermalCapacitance, ...
                p.model.UA, ...
                p.model.heaterEfficiency ...
                ];


            assert( ...
                all(isfinite(requiredParameters)), ...
                'STEVE_VHAB:AdsorptionAdapter:NonFiniteParameters', ...
                ['The caller must supply finite adsorption/thermal ' ...
                 'coefficients; AdsorptionAdapter does not override them.']);


            % Phase 17D-13G: validate optional live physics without
            % inventing uncalibrated parameter values.
            settings = STEVE_VHAB.runtime.livePhysicsSettings(p);

            this.p = ...
                p;


            %% -------------------------------------------------------------
            % Report
            % -------------------------------------------------------------

            fprintf('\n');
            fprintf('------------------------------------------------------------\n');
            fprintf(' STEVE adsorption adapter initialized\n');
            fprintf('------------------------------------------------------------\n');
            fprintf('qSaturation     : %.8f mol/kg\n', ...
                this.p.model.qSaturation);
            fprintf('Langmuir bRef   : %.8e 1/Pa\n', ...
                this.p.model.langmuirBref);
            fprintf('Langmuir Tref   : %.3f K\n', ...
                this.p.model.langmuirTref);
            fprintf('Heat adsorption : %.3f kJ/mol\n', ...
                this.p.model.heatAdsorption / 1000);
            fprintf('kLDF            : %.8e 1/s\n', ...
                this.p.model.kLDF);
            fprintf('Sorbent Cp      : %.3f J/(kg K)\n', ...
                this.p.model.sorbentCp);
            fprintf('Gas Cp molar    : %.3f J/(mol K)\n', ...
                this.p.model.gasCpMolar);
            fprintf('Wall C          : %.3f J/K\n', ...
                this.p.model.wallThermalCapacitance);
            fprintf('UA              : %.6f W/K\n', ...
                this.p.model.UA);
            fprintf('Heater eff.     : %.6f\n', ...
                this.p.model.heaterEfficiency);
            fprintf('------------------------------------------------------------\n\n');

        end


        %% =================================================================
        % ACTIVE PHYSICS CONFIGURATION (READ ONLY)
        % ==================================================================

        function settings = getPhysicsSettings(this)
            settings = STEVE_VHAB.runtime.livePhysicsSettings(this.p);
        end


        %% =================================================================
        % ADVANCE ONE ADSORPTION INTERVAL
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
            % Read persistent state
            % -------------------------------------------------------------

            state = ...
                runtimeState.snapshot();


            assert( ...
                strcmp(state.mode,'ADSORPTION'), ...
                'STEVE_VHAB:AdsorptionAdapter:WrongMode', ...
                ['AdsorptionAdapter can only execute while the ' ...
                 'runtime mode is ADSORPTION.']);


            %% -------------------------------------------------------------
            % Propagate using existing validated STEVE adsorption solver
            %
            % A local time vector [0 dt] is used because the state passed
            % to the solver already represents the beginning of this
            % V-HAB execution interval.
            % -------------------------------------------------------------

            result = ...
                STEVE_DigitalTwin.model.adsorptionCycle.simulateThermal( ...
                    this.p, ...
                    'InitialGasConcentration', ...
                    state.C_mol_m3, ...
                    'InitialLoading', ...
                    state.q_mol_kg, ...
                    'InitialTemperature', ...
                    state.T_K, ...
                    'HeaterPower', ...
                    0, ...
                    'TimeVector', ...
                    [0; dt_s]);


            %% -------------------------------------------------------------
            % Final distributed state
            % -------------------------------------------------------------

            CEnd = ...
                result.C(:,end);


            qEnd = ...
                result.q(:,end);


            TEnd = ...
                result.T(:,end);


            %% -------------------------------------------------------------
            % Update persistent runtime state
            % -------------------------------------------------------------

            runtimeState.setAdsorptionState( ...
                CEnd, ...
                qEnd, ...
                TEnd);


            %% -------------------------------------------------------------
            % Diagnostics
            % -------------------------------------------------------------

            % Confirm that the solver actually applied the requested
            % physics, rather than merely accepting configuration fields.
            requested = this.getPhysicsSettings();
            assert(isfield(result, 'physics') && ...
                isfield(result.physics, 'axialDispersionEnabled') && ...
                isfield(result.physics, 'pressureDropCoupled') && ...
                isfield(result.physics, 'adsorptionTemperatureKineticsEnabled'), ...
                'STEVE_VHAB:AdsorptionAdapter:MissingPhysicsMetadata', ...
                'Thermal solver did not return the required physics flags.');
            assert( ...
                logical(result.physics.axialDispersionEnabled) == ...
                    requested.axialDispersionEnabled && ...
                logical(result.physics.pressureDropCoupled) == ...
                    requested.pressureCouplingEnabled && ...
                logical(result.physics.adsorptionTemperatureKineticsEnabled) == ...
                    requested.temperatureKineticsEnabled, ...
                'STEVE_VHAB:AdsorptionAdapter:PhysicsMismatch', ...
                'Thermal solver physics flags disagree with live configuration.');

            this.lastResult = ...
                result;


            this.propagationCount = ...
                this.propagationCount ...
                + 1;

        end

    end

end