%% STEVE DIGITAL TWIN - PHASE 17D-12F
% This historical checker previously required non-existent anomalous data.
% It now delegates to the current physics-based Phase 16B sensitivity
% investigation. No fault CSV, no experimental fault validation is used.
fprintf('\nPhase 17D-12F: running simulation-only Phase 16B robustness study.\n');
run(fullfile(fileparts(mfilename('fullpath')),'phase16B_check.m'));
