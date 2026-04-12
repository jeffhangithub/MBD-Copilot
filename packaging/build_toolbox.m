%% build_toolbox.m
% 一键打包脚本 - 将 MBD Copilot 打包为 .mltbx 工具箱
%
% =============================================================================
% 版本: 2026-04-11
% -----------------------------------------------------------------------------
% 功能说明:
%   使用 MATLAB 工具箱打包 API 将 MBD Copilot 打包为可分发的 .mltbx 文件。
%   配置工具箱元数据、包含文件和 App 入口点。
%
% 被主程序调用:
%   否 - 用户手动运行此脚本进行打包
%
% 死代码:
%   否 - 所有代码均被执行
% =============================================================================

% Run this from the project root:
%   cd("C:/Users/jhan/OneDrive - MathWorks/Documents/GitHub/MBD Copilot")
%   run packaging/build_toolbox.m

projectRoot = fileparts(fileparts(mfilename('fullpath')));
outputFile  = fullfile(projectRoot, 'MBDCopilot.mltbx');

fprintf('Building MBD Copilot toolbox...\n');
fprintf('  Project root : %s\n', projectRoot);
fprintf('  Output file  : %s\n', outputFile);

% ── Toolbox options ──────────────────────────────────────────────────────
opts = matlab.addons.toolbox.ToolboxOptions();

opts.ToolboxName           = 'MBD Copilot';
opts.ToolboxVersion        = '1.0.0';
opts.AuthorName            = '';
opts.AuthorEmail           = '';
opts.AuthorCompany         = 'MathWorks';
opts.Summary               = 'AI-powered Simulink assistant using Claude API and MATLAB MCP Server';
opts.Description           = [...
    'MBD Copilot is a MATLAB App that provides a Simulink Copilot-style chat interface. ' ...
    'It connects to the Claude API (configurable API key and base URL) and drives ' ...
    'MATLAB/Simulink via the official MATLAB MCP Core Server. ' ...
    'Features: conversational model creation, model explanation, and interactive editing.'];

% Files to include
opts.ToolboxMatlabPath = {
    fullfile(projectRoot, 'src')
};

opts.ToolboxFiles = {
    fullfile(projectRoot, 'MBDCopilot.mlapp')
    fullfile(projectRoot, 'resources')
};

% App entry point (registers in Apps Gallery)
opts.AppFile = fullfile(projectRoot, 'MBDCopilot.mlapp');

% Icon (64x64 PNG)
iconPath = fullfile(projectRoot, 'resources', 'icon.png');
if isfile(iconPath)
    opts.ToolboxImageFile = iconPath;
end

opts.OutputFile = outputFile;

% ── Package ──────────────────────────────────────────────────────────────
matlab.addons.toolbox.packageToolbox(opts);

if isfile(outputFile)
    fprintf('\nDone! Toolbox created: %s\n', outputFile);
    fprintf('To install: double-click the .mltbx file in MATLAB or File Explorer.\n');
else
    error('build_toolbox:failed', 'Toolbox file was not created.');
end
