function result = phase23_run_all(mode,varargin)
%PHASE23_RUN_ALL Generate real results, figures and acceptance matrix.
%   phase23_run_all('smoke'); % synthetic 80-sec cycle screening
%   phase23_run_all('full');  % 6 x 160-min + merged CSV holdout
% NOTE: GUI manual testing and end-to-end V-HAB tests require user action.
if nargin<1,mode='smoke';end
run=phase23_generate_results(mode,varargin{:});
mat=phase23_acceptance_suite(mode,'Results',run, ...
    'SaveDirectory',fullfile(run.manifest.outputDirectory,'verification'));
result=struct('run',run,'acceptance',mat);
fid=fopen(fullfile(run.manifest.outputDirectory,'SUMMARY.md'),'a');
assert(fid>=0,'STEVE:Phase23:ReportWrite','Cannot append acceptance summary.');
cleanup=onCleanup(@()fclose(fid));
fprintf(fid,'\n## 20-item acceptance matrix\n\n');
fprintf(fid,'PASS: %d; FAIL: %d; UNVERIFIED: %d.\n\n', ...
    mat.counts.passed,mat.counts.failed,mat.counts.unverified);
for k=1:numel(mat.checks20)
    r=mat.checks20(k);
    fprintf(fid,'%d. %s: **%s** - %s\n', ...
        k,r.name,r.status,r.evidence);
end
fprintf(fid,'\nThese tests do not establish experimental vacuum-fault accuracy.\n');
end
