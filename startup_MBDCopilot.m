%% startup_MBDCopilot.m
% Add MBD Copilot to the MATLAB path and launch the app.
%
% Run this once per MATLAB session (or add to your MATLAB startup.m):
%   run('C:/Users/jhan/OneDrive - MathWorks/Documents/GitHub/MBD Copilot/startup_MBDCopilot.m')

thisDir = fileparts(mfilename('fullpath'));
addpath(thisDir);
addpath(fullfile(thisDir, 'src'));

fprintf('MBD Copilot path configured.\n');
fprintf('Launch with: MBDCopilot.run()\n');
