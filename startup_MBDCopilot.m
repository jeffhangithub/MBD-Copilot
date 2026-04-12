%% startup_MBDCopilot.m
% MBD Copilot 启动脚本 - 将项目路径添加到 MATLAB 搜索路径
%
% =============================================================================
% 版本: 2026-04-11
% -----------------------------------------------------------------------------
% 功能说明:
%   1. 获取当前脚本所在目录
%   2. 将项目根目录和 src 目录添加到 MATLAB 搜索路径
%   3. 输出启动信息提示用户如何启动应用
%
% 被主程序调用:
%   否 - 用户手动运行此脚本，或将其添加到 MATLAB startup.m 自动执行
%
% 死代码:
%   否 - 所有代码均被执行
% =============================================================================

thisDir = fileparts(mfilename('fullpath'));
addpath(thisDir);
addpath(fullfile(thisDir, 'src'));

fprintf('MBD Copilot path configured.\n');
fprintf('Launch with: MBDCopilot.run()\n');
