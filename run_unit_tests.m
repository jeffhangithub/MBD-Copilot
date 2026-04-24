% =============================================================================
% 文件: run_unit_tests.m
% 版本: 2026-04-15
% 功能说明:
%   运行所有 MBD Copilot 单元测试的脚本
%   自动设置 MATLAB 路径并运行测试
%
% 使用方法:
%   在 MATLAB 命令窗口运行: run_unit_tests
% =============================================================================

function run_unit_tests()
    fprintf('=== MBD Copilot 单元测试运行器 ===\n\n');

    % 保存原始路径
    originalPath = path;

    try
        % 添加 src/+mbdc 到路径
        srcPath = fullfile(fileparts(mfilename('fullpath')), 'src');
        addpath(genpath(srcPath));
        fprintf('已添加路径: %s\n', srcPath);

        % 显示已加载的类
        fprintf('\n已加载的 MBD Copilot 类:\n');
        classes = {'mbdc.ConversationSession', 'mbdc.SessionManager', ...
                   'mbdc.SettingsManager', 'mbdc.ThemeManager', ...
                   'mbdc.ToolRegistry', 'mbdc.SimulinkContextReader', ...
                   'mbdc.ClaudeClient', 'mbdc.MCPBridge', 'mbdc.AgentLoop'};
        for i = 1:numel(classes)
            if exist(classes{i}, 'class') == 8
                fprintf('  ✓ %s\n', classes{i});
            else
                fprintf('  ✗ %s\n', classes{i});
            end
        end
        fprintf('\n');

        % 运行单元测试
        testFolder = fileparts(mfilename('fullpath'));

        % 要运行的测试文件
        testFiles = {
            'test_ToolRegistry.m'
            'test_SettingsManager.m'
            'test_ThemeManager.m'
            'test_ConversationSession.m'
            'test_SessionManager.m'
            'test_ClaudeClient.m'
            'test_SimulinkContextReader.m'
        };

        fprintf('开始运行单元测试...\n');
        fprintf('================================================================================\n\n');

        for i = 1:numel(testFiles)
            testFile = fullfile(testFolder, testFiles{i});
            if isfile(testFile)
                fprintf('>>> 运行: %s\n', testFiles{i});
                fprintf('--------------------------------------------------------------------------------\n');
                try
                    result = runtests(testFile);
                    fprintf('\n');
                catch ME
                    fprintf('测试执行失败: %s\n', ME.message);
                    fprintf('\n');
                end
            else
                fprintf('跳过 (文件不存在): %s\n', testFiles{i});
            end
        end

        fprintf('\n================================================================================\n');
        fprintf('单元测试运行完成\n');

    catch ME
        fprintf('错误: %s\n', ME.message);
        fprintf('%s\n', ME.identifier);
    end

    % 恢复原始路径
    path(originalPath);
    fprintf('\n已恢复原始 MATLAB 路径\n');
end