% =============================================================================
% 文件: test_SettingsManager.m
% 版本: 2026-04-15
% 功能说明:
%   SettingsManager 类的单元测试
%   验证设置存储、获取、重置等功能
%
% 使用方法:
%   在 MATLAB 命令窗口运行: test_SettingsManager
%   或使用 MATLAB 测试运行器: runtests test_SettingsManager.m
% =============================================================================

classdef test_SettingsManager < matlab.unittest.TestCase

    properties
        OriginalSettings
        OriginalPath
    end

    methods (TestClassSetup)
        function setupClass(testCase)
            % 保存原始路径并添加 src/+mbdc
            testCase.OriginalPath = path;
            srcPath = fullfile(fileparts(mfilename('fullpath')), 'src');
            addpath(genpath(srcPath));

            % 保存原始设置以便恢复
            testCase.OriginalSettings = mbdc.SettingsManager.getAll();
        end
    end

    methods (TestClassTeardown)
        function teardownClass(testCase)
            % 恢复原始设置
            try
                mbdc.SettingsManager.applyAll(testCase.OriginalSettings);
            catch
                % 忽略恢复失败
            end
            % 恢复原始路径
            path(testCase.OriginalPath);
        end
    end

    methods (Test)

        %% === get/set 测试 ===

        function test_get_existingKey(testCase)
            % 测试获取已存在的设置
            mbdc.SettingsManager.set('TestKey', 'TestValue');
            value = mbdc.SettingsManager.get('TestKey');
            testCase.verifyEqual(value, 'TestValue');
        end

        function test_get_defaultValue(testCase)
            % 测试获取不存在的键时返回默认值
            % 使用一个唯一键名避免冲突
            uniqueKey = ['TestKey_' datestr(now, 'yyyymmddHHMMSS')];
            value = mbdc.SettingsManager.get(uniqueKey, 'DefaultValue');
            testCase.verifyEqual(value, 'DefaultValue');
        end

        function test_setAndPersist(testCase)
            % 测试设置的持久化
            testValue = ['Test_' datestr(now, 'yyyymmddHHMMSS')];
            mbdc.SettingsManager.set('PersistTest', testValue);

            % 在同一 MATLAB 会话中验证
            retrieved = mbdc.SettingsManager.get('PersistTest', '');
            testCase.verifyEqual(retrieved, testValue);
        end

        %% === getAll 测试 ===

        function test_getAll_returnsStruct(testCase)
            % 测试 getAll 返回结构体
            settings = mbdc.SettingsManager.getAll();
            testCase.verifyInstanceOf(settings, 'struct');
        end

        function test_getAll_hasRequiredFields(testCase)
            % 测试 getAll 包含所有必需字段
            settings = mbdc.SettingsManager.getAll();

            requiredFields = {'APIKey', 'BaseURL', 'Model', 'MaxTokens', ...
                              'MCPBinaryPath', 'MATLABRoot', 'DisplayMode', ...
                              'SystemPrompt', 'ProjectPath'};

            for i = 1:numel(requiredFields)
                testCase.verifyTrue(isfield(settings, requiredFields{i}), ...
                    sprintf('Missing field: %s', requiredFields{i}));
            end
        end

        function test_getAll_defaultValues(testCase)
            % 测试 getAll 返回正确的默认值类型
            settings = mbdc.SettingsManager.getAll();

            % 验证默认值类型正确
            testCase.verifyInstanceOf(settings.BaseURL, 'char');
            testCase.verifyInstanceOf(settings.Model, 'char');
            testCase.verifyInstanceOf(settings.MaxTokens, 'double');
            testCase.verifyInstanceOf(settings.DisplayMode, 'char');
            testCase.verifyNotEmpty(settings.SystemPrompt);
        end

        %% === applyAll 测试 ===

        function test_applyAll(testCase)
            % 测试批量应用设置
            newSettings.APIKey = 'sk-test-key';
            newSettings.BaseURL = 'https://custom.api.com';
            newSettings.Model = 'claude-haiku-4-5';

            mbdc.SettingsManager.applyAll(newSettings);

            retrieved = mbdc.SettingsManager.getAll();
            testCase.verifyEqual(retrieved.APIKey, 'sk-test-key');
            testCase.verifyEqual(retrieved.BaseURL, 'https://custom.api.com');
            testCase.verifyEqual(retrieved.Model, 'claude-haiku-4-5');
        end

        %% === hasAPIKey 测试 ===

        function test_hasAPIKey_withKey(testCase)
            % 测试有 API Key 的情况
            mbdc.SettingsManager.set('APIKey', 'sk-ant-test123');
            testCase.verifyTrue(mbdc.SettingsManager.hasAPIKey());
        end

        function test_hasAPIKey_withoutKey(testCase)
            % 测试没有 API Key 的情况
            mbdc.SettingsManager.set('APIKey', '');
            testCase.verifyFalse(mbdc.SettingsManager.hasAPIKey());
        end

        function test_hasAPIKey_withWhitespace(testCase)
            % 测试只有空白字符的情况
            mbdc.SettingsManager.set('APIKey', '   ');
            testCase.verifyFalse(mbdc.SettingsManager.hasAPIKey());
        end

        %% === hasMCPBinary 测试 ===

        function test_hasMCPBinary_withValidPath(testCase)
            % 测试路径指向存在文件
            mbdc.SettingsManager.set('MCPBinaryPath', which('matlab'));
            testCase.verifyTrue(mbdc.SettingsManager.hasMCPBinary());
        end

        function test_hasMCPBinary_withInvalidPath(testCase)
            % 测试路径指向不存在文件
            mbdc.SettingsManager.set('MCPBinaryPath', '/nonexistent/path/mcp-server');
            testCase.verifyFalse(mbdc.SettingsManager.hasMCPBinary());
        end

        function test_hasMCPBinary_withEmptyPath(testCase)
            % 测试空路径
            mbdc.SettingsManager.set('MCPBinaryPath', '');
            testCase.verifyFalse(mbdc.SettingsManager.hasMCPBinary());
        end

        %% === reset 测试 ===

        function test_reset(testCase)
            % 测试重置所有设置
            % 先设置一些自定义值
            mbdc.SettingsManager.set('APIKey', 'test-key');
            mbdc.SettingsManager.set('BaseURL', 'http://test.com');

            % 重置
            mbdc.SettingsManager.reset();

            % 验证恢复默认值
            settings = mbdc.SettingsManager.getAll();
            testCase.verifyEqual(settings.BaseURL, 'https://api.anthropic.com');
            testCase.verifyEqual(settings.Model, 'claude-sonnet-4-6');
        end

        %% === defaultSystemPrompt 测试 ===

        function test_defaultSystemPrompt_notEmpty(testCase)
            % 测试默认系统提示不为空
            prompt = mbdc.SettingsManager.defaultSystemPrompt();
            testCase.verifyNotEmpty(prompt);
            testCase.verifyInstanceOf(prompt, 'char');
        end

        function test_defaultSystemPrompt_containsKeyTopics(testCase)
            % 测试默认系统提示包含关键主题
            prompt = mbdc.SettingsManager.defaultSystemPrompt();

            testCase.verifyTrue(contains(prompt, 'MATLAB') || contains(prompt, 'Simulink'));
        end

        %% === 边界情况测试 ===

        function test_set_numericValue(testCase)
            % 测试设置数值类型
            mbdc.SettingsManager.set('TestNumber', 12345);
            value = mbdc.SettingsManager.get('TestNumber', 0);
            testCase.verifyEqual(value, 12345);
        end

        function test_set_logicalValue(testCase)
            % 测试设置逻辑类型
            mbdc.SettingsManager.set('TestBool', true);
            value = mbdc.SettingsManager.get('TestBool', false);
            testCase.verifyEqual(value, true);
        end

        function test_emptyKey(testCase)
            % 测试空键名应该抛出错误
            % MATLAB 不同的版本可能抛出不同的错误 ID
            testCase.verifyError(@() mbdc.SettingsManager.set('', 'value'), ...
                'MATLAB:AddField:InvalidFieldName');
        end

    end

end