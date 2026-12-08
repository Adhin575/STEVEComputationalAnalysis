classdef setup < simulation.infrastructure
    % SETUP
    %
    % STEVE Digital Twin
    %
    % Phase 17C-10B
    % Physical Combined-Fault Validation
    %
    % Simultaneous:
    %
    %   Vacuum degradation:
    %       alpha_v = 0.733905
    %
    %   Heater degradation:
    %       eta_h = 0.95
    %
    %   Nominal calibrated effective heater:
    %       15.48460158 W
    %
    %   Combined-fault effective heater:
    %       14.710371501 W
    %
    %
    % Schedule:
    %
    %   Adsorption       = 4800 s
    %   Regeneration     = 4800 s
    %   Complete cycles  = 70
    %   Final restart    = 60 s
    %   Physics interval = 60 s
    %
    %
    % IMPORTANT:
    %
    % No physical model equations are changed.
    % Two historically selected simulated fault parameters are
    % simultaneously activated.


    properties
    end


    methods

        %% =================================================================
        % CONSTRUCTOR
        % ==================================================================

        function this = setup( ...
            ptConfigParams, ...
            tSolverParams)


            fprintf('\n');
            fprintf('============================================================\n');
            fprintf(' STEVE DIGITAL TWIN\n');
            fprintf(' Phase 17C-10B - Historical Simulated Combined-Fault Study\n');
            fprintf('============================================================\n\n');


            ttMonitorConfig = ...
                struct();


            %% =============================================================
            % V-HAB
            % ==============================================================

            this@simulation.infrastructure( ...
                'STEVE_Prototype_Simulation', ...
                ptConfigParams, ...
                tSolverParams, ...
                ttMonitorConfig);


            fprintf( ...
                '[PASS] V-HAB simulation infrastructure constructed.\n');


            %% =============================================================
            % DATA
            % ==============================================================

            fprintf('\n');
            % Use the sole authorized NOMINAL experimental dataset.
            % No fault dataset is selected or required for physics runs.
            projectRoot = fileparts(fileparts(mfilename('fullpath')));
            filePath = STEVE_DigitalTwin.data.locateNominalCSV(projectRoot);
            fprintf('Nominal dataset: %s\n', filePath);

            raw = ...
                STEVE_DigitalTwin.data.loadSTEVECSV( ...
                    filePath);


            data = ...
                STEVE_DigitalTwin.data.cleanExperimentalData( ...
                    raw, ...
                    filePath);


            cycle = ...
                STEVE_DigitalTwin.data.extractCycle( ...
                    data, ...
                    2);


            fprintf( ...
                '[PASS] Experimental Cycle 2 extracted.\n');


            %% =============================================================
            % COMBINED FAULT
            % ==============================================================

            vacuumEffectiveness = ...
                0.733905;


            nominalEffectiveHeaterPower_W = ...
                15.48460158;


            heaterEffectiveness = ...
                0.95;


            effectiveHeaterPower_W = ...
                heaterEffectiveness ...
                * ...
                nominalEffectiveHeaterPower_W;


            %% =============================================================
            % SCHEDULE
            % ==============================================================

            adsorptionDuration_s = ...
                4800;


            regenerationDuration_s = ...
                4800;


            numberOfCompleteCycles = ...
                70;


            finalAdsorptionRestart_s = ...
                60;


            physicsExecInterval_s = ...
                60;


            totalSimulationTime_s = ...
                numberOfCompleteCycles ...
                * ...
                ( ...
                adsorptionDuration_s ...
                + ...
                regenerationDuration_s ...
                ) ...
                + ...
                finalAdsorptionRestart_s;


            %% =============================================================
            % REPORT
            % ==============================================================

            fprintf('\n');
            fprintf('------------------------------------------------------------\n');
            fprintf(' COMBINED FAULT CONFIGURATION\n');
            fprintf('------------------------------------------------------------\n');


            fprintf( ...
                'Vacuum effectiveness alpha_v : %.6f\n', ...
                vacuumEffectiveness);


            fprintf( ...
                'Vacuum degradation           : %.4f %%\n', ...
                100 ...
                * ...
                (1 - vacuumEffectiveness));


            fprintf( ...
                'Heater effectiveness         : %.6f\n', ...
                heaterEffectiveness);


            fprintf( ...
                'Heater degradation           : %.4f %%\n', ...
                100 ...
                * ...
                (1 - heaterEffectiveness));


            fprintf( ...
                'Nominal effective heater     : %.8f W\n', ...
                nominalEffectiveHeaterPower_W);


            fprintf( ...
                'Faulted effective heater     : %.9f W\n', ...
                effectiveHeaterPower_W);


            fprintf( ...
                'Adsorption duration           : %.1f s\n', ...
                adsorptionDuration_s);


            fprintf( ...
                'Regeneration duration         : %.1f s\n', ...
                regenerationDuration_s);


            fprintf( ...
                'Complete cycles               : %d\n', ...
                numberOfCompleteCycles);


            fprintf( ...
                'Physics interval              : %.1f s\n', ...
                physicsExecInterval_s);


            fprintf( ...
                'Total simulation time         : %.1f s\n', ...
                totalSimulationTime_s);


            fprintf( ...
                'Total simulated time          : %.4f hr\n', ...
                totalSimulationTime_s / 3600);


            fprintf('------------------------------------------------------------\n\n');


            %% =============================================================
            % SYSTEM
            %
            % IMPORTANT:
            %
            % Use the VERIFIED Phase 17C-9 STEVEPrototype interface.
            % ==============================================================

            STEVE_VHAB.systems.STEVEPrototype( ...
                this.oSimulationContainer, ...
                'STEVEPrototype', ...
                cycle, ...
                vacuumEffectiveness, ...
                effectiveHeaterPower_W, ...
                heaterEffectiveness, ...
                adsorptionDuration_s, ...
                regenerationDuration_s, ...
                numberOfCompleteCycles, ...
                finalAdsorptionRestart_s);


            fprintf( ...
                '[PASS] Combined-fault STEVEPrototype instantiated.\n');


            %% =============================================================
            % SIMULATION TIME
            % ==============================================================

            this.fSimTime = ...
                totalSimulationTime_s;


            this.bUseTime = ...
                true;


            fprintf( ...
                'Simulation duration : %.1f s\n\n', ...
                this.fSimTime);

        end


        %% =================================================================
        % MONITORS
        % ==================================================================

        function configureMonitors(this)

            fprintf( ...
                'Configuring Phase 17C-10B infrastructure monitors...\n');


            oLogger = ...
                this.toMonitors.oLogger;


            oLogger.addValue( ...
                ['STEVEPrototype.toStores.' ...
                 'Feed.toPhases.FeedGas'], ...
                'fPressure', ...
                'Pa', ...
                'STEVE Feed Pressure');


            oLogger.addValue( ...
                ['STEVEPrototype.toStores.' ...
                 'Bed.toPhases.BedGas'], ...
                'fPressure', ...
                'Pa', ...
                'STEVE Bed Pressure');


            oLogger.addValue( ...
                ['STEVEPrototype.toStores.' ...
                 'Vacuum.toPhases.VacuumGas'], ...
                'fPressure', ...
                'Pa', ...
                'STEVE Vacuum Pressure');


            fprintf( ...
                '[PASS] Infrastructure pressure logging configured.\n\n');

        end


        %% =================================================================
        % PLOT
        % ==================================================================

        function plot(this)

            fprintf('\n');
            fprintf('============================================================\n');
            fprintf(' PHASE 17C-10B PLOT REQUESTED\n');
            fprintf('============================================================\n');


            try

                this.toMonitors.oLogger.readDataFromMat;

            catch

                fprintf( ...
                    ['No hard-drive logger file was loaded. ' ...
                     'Using in-memory data if available.\n']);

            end


            fprintf( ...
                ['Combined-fault visualization will be incorporated ' ...
                 'into the Phase 17D application.\n']);


            fprintf('============================================================\n\n');

        end

    end

end