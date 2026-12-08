classdef ModeTransitionManager < handle
    % MODETRANSITIONMANAGER
    %
    % STEVE Digital Twin
    % Phase 17C-4B - Adsorption / Regeneration State Transition Operator
    %
    % Purpose:
    %
    %   Perform state-consistent transitions between:
    %
    %       ADSORPTION
    %           |
    %           v
    %       REGENERATION
    %
    %   and:
    %
    %       REGENERATION
    %           |
    %           v
    %       ADSORPTION
    %
    %
    % IMPORTANT:
    %
    %   This class contains NO adsorption or regeneration governing
    %   equations.
    %
    %   It only applies the state-transition contract required to connect
    %   the already verified AdsorptionAdapter and RegenerationAdapter.
    %
    %
    % TRANSITION CONTRACT
    %
    % ADSORPTION -> REGENERATION:
    %
    %   Preserve:
    %
    %       q(z)
    %       T(z)
    %       P
    %       nCO2
    %       alpha_v
    %
    %   C(z) is retained in RuntimeState but is not used by regeneration.
    %
    %
    % REGENERATION -> ADSORPTION:
    %
    %   Preserve:
    %
    %       q(z)
    %       T(z)
    %       alpha_v
    %
    %   Account for ideal-gas pressure equalization with the same
    %   reduced-order model used by the standalone cyclic solver.
    %   The transition is instantaneous (not a resolved valve), and does
    %   not constitute transport through the V-HAB matter branches.
    %
    %   Starting a new adsorption half-cycle also increments cycleIndex.


    properties (SetAccess = private)

        adsorptionToRegenerationCount = 0

        regenerationToAdsorptionCount = 0

        lastTransition = 'NONE'

        lastGasTransitionAudit = struct()

    end


    methods

        %% =================================================================
        % ADSORPTION -> REGENERATION
        % ==================================================================

        function transitionToRegeneration( ...
            this, ...
            runtimeState)


            %% -------------------------------------------------------------
            % Read current state
            % -------------------------------------------------------------

            stateBefore = ...
                runtimeState.snapshot();


            %% -------------------------------------------------------------
            % Require adsorption as source mode
            % -------------------------------------------------------------

            assert( ...
                strcmp(stateBefore.mode,'ADSORPTION'), ...
                'STEVE_VHAB:ModeTransitionManager:InvalidSourceMode', ...
                ['transitionToRegeneration requires runtime mode ' ...
                 'ADSORPTION. Current mode is %s.'], ...
                stateBefore.mode);


            %% -------------------------------------------------------------
            % Validate source state before transition
            % -------------------------------------------------------------

            runtimeState.validateState();


            %% -------------------------------------------------------------
            % No physical-state transformation is required.
            %
            % setAdsorptionState() has already synchronized nCO2 with C(z).
            %
            % RegenerationAdapter reads:
            %
            %       q
            %       T
            %       P
            %       nCO2
            %       alpha_v
            %
            % Therefore switching mode is sufficient.
            % -------------------------------------------------------------

            runtimeState.setMode( ...
                'REGENERATION');


            %% -------------------------------------------------------------
            % Verify state preservation
            % -------------------------------------------------------------

            stateAfter = ...
                runtimeState.snapshot();


            qPreserved = ...
                isequaln( ...
                    stateBefore.q_mol_kg, ...
                    stateAfter.q_mol_kg);


            TPreserved = ...
                isequaln( ...
                    stateBefore.T_K, ...
                    stateAfter.T_K);


            PPreserved = ...
                isequaln( ...
                    stateBefore.P_Pa, ...
                    stateAfter.P_Pa);


            nCO2Preserved = ...
                isequaln( ...
                    stateBefore.nCO2_mol, ...
                    stateAfter.nCO2_mol);


            alphaPreserved = ...
                isequaln( ...
                    stateBefore.alpha_v, ...
                    stateAfter.alpha_v);


            CPreserved = ...
                isequaln( ...
                    stateBefore.C_mol_m3, ...
                    stateAfter.C_mol_m3);


            timerReset = ...
                abs(stateAfter.modeElapsedTime_s) ...
                < ...
                1e-12;


            assert( ...
                qPreserved ...
                && ...
                TPreserved ...
                && ...
                PPreserved ...
                && ...
                nCO2Preserved ...
                && ...
                alphaPreserved ...
                && ...
                CPreserved ...
                && ...
                timerReset, ...
                'STEVE_VHAB:ModeTransitionManager:AdsToRegenFailure', ...
                ['ADSORPTION -> REGENERATION transition changed a ' ...
                 'physical state unexpectedly.']);


            %% -------------------------------------------------------------
            % Diagnostics
            % -------------------------------------------------------------

            this.adsorptionToRegenerationCount = ...
                this.adsorptionToRegenerationCount ...
                + ...
                1;


            this.lastTransition = ...
                'ADSORPTION_TO_REGENERATION';

        end


        %% =================================================================
        % REGENERATION -> ADSORPTION
        % ==================================================================

        function transitionToAdsorption( ...
            this, ...
            runtimeState)


            %% -------------------------------------------------------------
            % Read current regeneration state
            % -------------------------------------------------------------

            stateBefore = ...
                runtimeState.snapshot();


            %% -------------------------------------------------------------
            % Require regeneration as source mode
            % -------------------------------------------------------------

            assert( ...
                strcmp(stateBefore.mode,'REGENERATION'), ...
                'STEVE_VHAB:ModeTransitionManager:InvalidSourceMode', ...
                ['transitionToAdsorption requires runtime mode ' ...
                 'REGENERATION. Current mode is %s.'], ...
                stateBefore.mode);


            runtimeState.validateState();


            %% -------------------------------------------------------------
            % Preserve residual sorbent and thermal state
            % -------------------------------------------------------------

            qResidual = ...
                stateBefore.q_mol_kg;


            TResidual = ...
                stateBefore.T_K;


            %% -------------------------------------------------------------
            % Match the standalone Phase 21 repressurization boundary.
            % Preserve regeneration CO2 inventory and account for makeup
            % feed or vent gas. The axial regeneration gas is assumed
            % well mixed; NO V-HAB branch mass transfer is implied.
            % -------------------------------------------------------------
            desEnd = struct('T',stateBefore.T_K(:), ...
                'pressure_Pa',stateBefore.P_Pa, ...
                'nCO2',stateBefore.nCO2_mol);
            [CAdsorption0, gasAudit] = ...
                STEVE_DigitalTwin.model.cycleManager.repressurizeGasState( ...
                    runtimeState.p, desEnd);
            assert(abs(gasAudit.CO2Residual_mol) < 1e-8, ...
                'STEVE_VHAB:ModeTransitionManager:GasHandoffClosure', ...
                'Reduced-order regeneration-to-adsorption CO2 balance failed.');
            this.lastGasTransitionAudit = gasAudit;
            runtimeState.setAdsorptionState( ...
                CAdsorption0, qResidual, TResidual);

            %% -------------------------------------------------------------
            % Advance cycle counter
            % -------------------------------------------------------------

            runtimeState.setCycleIndex( ...
                stateBefore.cycleIndex ...
                + ...
                1);


            %% -------------------------------------------------------------
            % Enter adsorption
            %
            % setMode() resets modeElapsedTime_s.
            % -------------------------------------------------------------

            runtimeState.setMode( ...
                'ADSORPTION');


            %% -------------------------------------------------------------
            % Verify resulting state
            % -------------------------------------------------------------

            stateAfter = ...
                runtimeState.snapshot();


            qPreserved = ...
                isequaln( ...
                    qResidual, ...
                    stateAfter.q_mol_kg);


            TPreserved = ...
                isequaln( ...
                    TResidual, ...
                    stateAfter.T_K);


            alphaPreserved = ...
                isequaln( ...
                    stateBefore.alpha_v, ...
                    stateAfter.alpha_v);


            concentrationMatched = ...
                max(abs(stateAfter.C_mol_m3-CAdsorption0(:))) < 1e-10;

            gasInventoryMatched = ...
                abs(stateAfter.nCO2_mol-gasAudit.finalGasCO2_mol) < 1e-8;

            cycleAdvanced = ...
                stateAfter.cycleIndex ...
                == ...
                stateBefore.cycleIndex + 1;


            timerReset = ...
                abs(stateAfter.modeElapsedTime_s) ...
                < ...
                1e-12;


            assert( ...
                qPreserved ...
                && ...
                TPreserved ...
                && ...
                alphaPreserved ...
                && ...
                concentrationMatched ...
                && ...
                gasInventoryMatched ...
                && ...
                cycleAdvanced ...
                && ...
                timerReset, ...
                'STEVE_VHAB:ModeTransitionManager:RegenToAdsFailure', ...
                ['REGENERATION -> ADSORPTION transition failed its ' ...
                 'state-continuity contract.']);


            %% -------------------------------------------------------------
            % Diagnostics
            % -------------------------------------------------------------

            this.regenerationToAdsorptionCount = ...
                this.regenerationToAdsorptionCount ...
                + ...
                1;


            this.lastTransition = ...
                'REGENERATION_TO_ADSORPTION';

        end

    end

end