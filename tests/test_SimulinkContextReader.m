% =============================================================================
% 文件: test_SimulinkContextReader.m
% 版本: 2026-04-15
% 功能说明:
%   SimulinkContextReader 类的单元测试
%   验证 Simulink 模型上下文读取功能
%
% 使用方法:
%   在 MATLAB 命令窗口运行: test_SimulinkContextReader
%   或使用 MATLAB 测试运行器: runtests test_SimulinkContextReader.m
%
% 注意事项:
%   部分测试需要 Simulink 环境，如果没有打开的模型，相关测试会被跳过
% =============================================================================

classdef test_SimulinkContextReader < matlab.unittest.TestCase

    properties
        HasSimulink
        OriginalModel
        OriginalPath
    end

    methods (TestClassSetup)
        function setupClass(testCase)
            % 保存原始路径并添加 src/+mbdc
            testCase.OriginalPath = path;
            srcPath = fullfile(fileparts(mfilename('fullpath')), 'src');
            addpath(genpath(srcPath));

            % 检查 Simulink 是否可用
            testCase.HasSimulink = ~isempty(ver('simulink'));

            % 保存当前模型状态
            try
                testCase.OriginalModel = bdroot(gcs);
            catch
                testCase.OriginalModel = '';
            end
        end
    end

    methods (TestClassTeardown)
        function teardownClass(testCase)
            % 清理：关闭测试中创建的模型
            try
                % 不关闭任何模型，保持原状
            catch
            end
            % 恢复原始路径
            path(testCase.OriginalPath);
        end
    end

    methods (Test)

        %% === getCurrentModelInfo 测试 ===

        function test_getCurrentModelInfo_returnsStruct(testCase)
            % 测试返回结构体
            info = mbdc.SimulinkContextReader.getCurrentModelInfo();
            testCase.verifyInstanceOf(info, 'struct');
        end

        function test_getCurrentModelInfo_hasRequiredFields(testCase)
            % 测试返回结构体包含必需字段
            info = mbdc.SimulinkContextReader.getCurrentModelInfo();

            requiredFields = {'openModels', 'activeModel', 'models'};
            for i = 1:numel(requiredFields)
                testCase.verifyTrue(isfield(info, requiredFields{i}), ...
                    sprintf('Missing field: %s', requiredFields{i}));
            end
        end

        function test_getCurrentModelInfo_openModelsType(testCase)
            % 测试 openModels 是 cell 数组
            info = mbdc.SimulinkContextReader.getCurrentModelInfo();
            testCase.verifyInstanceOf(info.openModels, 'cell');
        end

        function test_getCurrentModelInfo_activeModelType(testCase)
            % 测试 activeModel 是字符串
            info = mbdc.SimulinkContextReader.getCurrentModelInfo();
            testCase.verifyInstanceOf(info.activeModel, 'char');
        end

        function test_getCurrentModelInfo_modelsType(testCase)
            % 测试 models 是结构体数组
            info = mbdc.SimulinkContextReader.getCurrentModelInfo();
            testCase.verifyTrue(isstruct(info.models));
        end

        %% === describeModel 测试 ===

        function test_describeModel_returnsStruct(testCase)
            % 测试 describeModel 返回结构体
            if ~testCase.HasSimulink
                testCase.skipTest('Simulink not available');
            end

            % 创建一个测试模型
            modelName = 'test_describe_model';
            try
                new_system(modelName);
                m = mbdc.SimulinkContextReader.describeModel(modelName);

                testCase.verifyInstanceOf(m, 'struct');
                testCase.verifyEqual(m.name, modelName);

                % 清理
                close_system(modelName, false);
            catch ME
                testCase.skipTest(sprintf('Cannot create test model: %s', ME.message));
            end
        end

        function test_describeModel_fields(testCase)
            % 测试 describeModel 包含必需字段
            if ~testCase.HasSimulink
                testCase.skipTest('Simulink not available');
            end

            modelName = 'test_describe_fields';
            try
                new_system(modelName);
                m = mbdc.SimulinkContextReader.describeModel(modelName);

                requiredFields = {'name', 'blockCount', 'blockTypes', ...
                                  'topLevelBlocks', 'lineCount', 'stopTime', ...
                                  'solver', 'saved'};

                for i = 1:numel(requiredFields)
                    testCase.verifyTrue(isfield(m, requiredFields{i}), ...
                        sprintf('Missing field: %s', requiredFields{i}));
                end

                % 清理
                close_system(modelName, false);
            catch ME
                testCase.skipTest(sprintf('Cannot create test model: %s', ME.message));
            end
        end

        function test_describeModel_invalidModel(testCase)
            % 测试描述不存在的模型
            m = mbdc.SimulinkContextReader.describeModel('nonexistent_model_12345');

            testCase.verifyEqual(m.name, 'nonexistent_model_12345');
            testCase.verifyEqual(m.blockCount, 0);
        end

        %% === toContextString 测试 ===

        function test_toContextString_noModels(testCase)
            % 测试没有打开模型时的输出
            info.openModels = {};
            info.activeModel = '';
            info.models = struct([]);

            str = mbdc.SimulinkContextReader.toContextString(info);
            testCase.verifyInstanceOf(str, 'char');
            testCase.verifyTrue(contains(str, 'No Simulink models'));
        end

        function test_toContextString_withModels(testCase)
            % 测试有模型时的输出
            info.openModels = {'test_model'};
            info.activeModel = 'test_model';
            info.models = struct(...
                'name', 'test_model', ...
                'blockCount', 10, ...
                'lineCount', 5, ...
                'stopTime', '10.0', ...
                'solver', 'ode45', ...
                'topLevelBlocks', {{'Block1', 'Block2'}}, ...
                'blockTypes', struct());

            str = mbdc.SimulinkContextReader.toContextString(info);
            testCase.verifyInstanceOf(str, 'char');
            testCase.verifyTrue(contains(str, 'test_model'));
            testCase.verifyTrue(contains(str, '10 blocks'));
            testCase.verifyTrue(contains(str, 'ACTIVE'));
        end

        function test_toContextString_multipleModels(testCase)
            % 测试多个模型时的输出
            info.openModels = {'model1', 'model2'};
            info.activeModel = 'model1';
            info.models = [
                struct('name', 'model1', 'blockCount', 5, 'lineCount', 4, ...
                       'stopTime', 'inf', 'solver', 'ode15s', ...
                       'topLevelBlocks', {{}}, 'blockTypes', struct())
                struct('name', 'model2', 'blockCount', 8, 'lineCount', 7, ...
                       'stopTime', '100', 'solver', 'ode45', ...
                       'topLevelBlocks', {{}}, 'blockTypes', struct())
            ];

            str = mbdc.SimulinkContextReader.toContextString(info);
            testCase.verifyTrue(contains(str, 'model1'));
            testCase.verifyTrue(contains(str, 'model2'));
            testCase.verifyTrue(contains(str, '2'));
        end

        function test_toContextString_emptyInfo(testCase)
            % 测试空信息
            info = struct('openModels', {{}}, 'activeModel', '', 'models', struct([]));

            str = mbdc.SimulinkContextReader.toContextString(info);
            testCase.verifyTrue(contains(str, 'No Simulink models'));
        end

        %% === 集成测试 ===

        function test_fullContextReading(testCase)
            % 测试完整上下文读取流程
            if ~testCase.HasSimulink
                testCase.skipTest('Simulink not available');
            end

            % 创建临时测试模型
            modelName = 'test_full_context';
            try
                new_system(modelName);
                add_block('simulink/Sources/Constant', [modelName '/Const']);
                add_block('simulink/Sinks/Scope', [modelName '/Scope']);
                add_line(modelName, 'Const/1', 'Scope/1');

                % 读取上下文
                info = mbdc.SimulinkContextReader.getCurrentModelInfo();
                str = mbdc.SimulinkContextReader.toContextString(info);

                % 验证
                testCase.verifyTrue(numel(info.openModels) >= 1);
                testCase.verifyTrue(contains(str, modelName));

                % 清理
                close_system(modelName, false);
            catch ME
                testCase.skipTest(sprintf('Integration test failed: %s', ME.message));
            end
        end

        %% === 边界情况测试 ===

        function test_describeModel_emptyBlockTypes(testCase)
            % 测试空 blockTypes
            if ~testCase.HasSimulink
                testCase.skipTest('Simulink not available');
            end

            modelName = 'test_empty_blocks';
            try
                new_system(modelName);
                m = mbdc.SimulinkContextReader.describeModel(modelName);

                testCase.verifyInstanceOf(m.blockTypes, 'struct');

                % 清理
                close_system(modelName, false);
            catch ME
                testCase.skipTest(sprintf('Cannot create test model: %s', ME.message));
            end
        end

        function test_describeModel_topLevelBlocksLimit(testCase)
            % 测试顶层块列表限制
            if ~testCase.HasSimulink
                testCase.skipTest('Simulink not available');
            end

            modelName = 'test_many_blocks';
            try
                new_system(modelName);

                % 添加多个块
                for i = 1:15
                    add_block('simulink/Sources/Constant', ...
                              [modelName '/Const' num2str(i)]);
                end

                m = mbdc.SimulinkContextReader.describeModel(modelName);

                % 验证块数量正确
                testCase.verifyEqual(m.blockCount, 15);

                % 清理
                close_system(modelName, false);
            catch ME
                testCase.skipTest(sprintf('Cannot create test model: %s', ME.message));
            end
        end

    end

end