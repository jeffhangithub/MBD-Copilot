% =============================================================================
% 文件: test_ToolRegistry.m
% 版本: 2026-04-15
% 功能说明:
%   ToolRegistry 类的单元测试
%   验证工具注册、工具定义、工具类型检测等功能
%
% 使用方法:
%   在 MATLAB 命令窗口运行: test_ToolRegistry
%   或使用 MATLAB 测试运行器: runtests test_ToolRegistry.m
% =============================================================================

classdef test_ToolRegistry < matlab.unittest.TestCase

    properties
        OriginalPath
    end

    methods (TestClassSetup)
        function setupClass(testCase)
            % 添加 src/+mbdc 到 MATLAB 路径
            testCase.OriginalPath = path;
            srcPath = fullfile(fileparts(mfilename('fullpath')), 'src');
            addpath(genpath(srcPath));
        end
    end

    methods (TestClassTeardown)
        function teardownClass(testCase)
            % 恢复原始路径
            path(testCase.OriginalPath);
        end
    end

    methods (Test)

        %% === getClaudeTools 测试 ===

        function test_getClaudeTools_returnsCell(testCase)
            % 测试返回 cell 数组
            tools = mbdc.ToolRegistry.getClaudeTools();
            testCase.verifyInstanceOf(tools, 'cell');
            testCase.verifyFalse(isempty(tools));
        end

        function test_getClaudeTools_count(testCase)
            % 测试返回工具数量
            tools = mbdc.ToolRegistry.getClaudeTools();
            testCase.verifyEqual(numel(tools), 5);
        end

        function test_getClaudeTools_containsExpectedTools(testCase)
            % 测试包含预期工具
            tools = mbdc.ToolRegistry.getClaudeTools();

            toolNames = cellfun(@(t) t.name, tools, 'UniformOutput', false);

            expectedTools = {'evaluate_matlab_code', 'run_matlab_file', ...
                            'detect_matlab_toolboxes', 'check_matlab_code', ...
                            'get_simulink_context'};

            for i = 1:numel(expectedTools)
                testCase.verifyTrue(ismember(expectedTools{i}, toolNames), ...
                    sprintf('Missing tool: %s', expectedTools{i}));
            end
        end

        function test_getClaudeTools_structure(testCase)
            % 测试工具结构完整性
            tools = mbdc.ToolRegistry.getClaudeTools();

            for i = 1:numel(tools)
                tool = tools{i};
                testCase.verifyTrue(isfield(tool, 'name'), sprintf('Tool %d missing name', i));
                testCase.verifyTrue(isfield(tool, 'description'), sprintf('Tool %d missing description', i));
                testCase.verifyTrue(isfield(tool, 'input_schema'), sprintf('Tool %d missing input_schema', i));
            end
        end

        %% === getClaudeToolDefinitions 测试 ===

        function test_getClaudeToolDefinitions_returnsCell(testCase)
            % 测试返回 cell 数组
            defs = mbdc.ToolRegistry.getClaudeToolDefinitions();
            testCase.verifyInstanceOf(defs, 'cell');
        end

        function test_getClaudeToolDefinitions_equalsGetClaudeTools(testCase)
            % 测试两种方法返回相同结果
            tools1 = mbdc.ToolRegistry.getClaudeTools();
            tools2 = mbdc.ToolRegistry.getClaudeToolDefinitions();
            testCase.verifyEqual(numel(tools1), numel(tools2));
        end

        %% === getToolNames 测试 ===

        function test_getToolNames_returnsStringArray(testCase)
            % 测试返回字符串数组
            names = mbdc.ToolRegistry.getToolNames();
            testCase.verifyInstanceOf(names, 'string');
        end

        function test_getToolNames_count(testCase)
            % 测试工具名称数量
            names = mbdc.ToolRegistry.getToolNames();
            testCase.verifyEqual(numel(names), 12);
        end

        function test_getToolNames_containsNewTools(testCase)
            % 测试包含新工具
            names = mbdc.ToolRegistry.getToolNames();

            newTools = {'simulink_create_model', 'simulink_get_model_context', ...
                        'simulink_add_block', 'simulink_connect_blocks', ...
                        'simulation_run'};

            for i = 1:numel(newTools)
                testCase.verifyTrue(ismember(newTools{i}, names), ...
                    sprintf('Missing new tool: %s', newTools{i}));
            end
        end

        %% === isMCPTool 测试 ===

        function test_isMCPTool_evaluateMatlabCode(testCase)
            % 测试 evaluate_matlab_code 是 MCP 工具
            testCase.verifyTrue(mbdc.ToolRegistry.isMCPTool('evaluate_matlab_code'));
        end

        function test_isMCPTool_runMatlabFile(testCase)
            % 测试 run_matlab_file 是 MCP 工具
            testCase.verifyTrue(mbdc.ToolRegistry.isMCPTool('run_matlab_file'));
        end

        function test_isMCPTool_detectMatlabToolboxes(testCase)
            % 测试 detect_matlab_toolboxes 是 MCP 工具
            testCase.verifyTrue(mbdc.ToolRegistry.isMCPTool('detect_matlab_toolboxes'));
        end

        function test_isMCPTool_checkMatlabCode(testCase)
            % 测试 check_matlab_code 是 MCP 工具
            testCase.verifyTrue(mbdc.ToolRegistry.isMCPTool('check_matlab_code'));
        end

        function test_isMCPTool_simulinkCreateModel(testCase)
            % 测试 simulink_create_model 不是 MCP 工具
            testCase.verifyFalse(mbdc.ToolRegistry.isMCPTool('simulink_create_model'));
        end

        function test_isMCPTool_simulationRun(testCase)
            % 测试 simulation_run 不是 MCP 工具
            testCase.verifyFalse(mbdc.ToolRegistry.isMCPTool('simulation_run'));
        end

        function test_isMCPTool_unknownTool(testCase)
            % 测试未知工具返回 false
            testCase.verifyFalse(mbdc.ToolRegistry.isMCPTool('nonexistent_tool'));
        end

        %% === 工具定义内容测试 ===

        function test_evaluateMatlabCode_schema(testCase)
            % 测试 evaluate_matlab_code 工具定义
            tools = mbdc.ToolRegistry.getClaudeTools();
            tool = tools{1};

            testCase.verifyEqual(tool.name, 'evaluate_matlab_code');
            testCase.verifyTrue(isfield(tool.input_schema.properties, 'code'));
            testCase.verifyEqual(tool.input_schema.properties.code.type, 'string');
        end

        function test_runMatlabFile_schema(testCase)
            % 测试 run_matlab_file 工具定义
            tools = mbdc.ToolRegistry.getClaudeTools();

            % 找到 run_matlab_file 工具
            toolNames = cellfun(@(t) t.name, tools, 'UniformOutput', false);
            idx = find(strcmp(toolNames, 'run_matlab_file'), 1);
            testCase.verifyFalse(isempty(idx));

            tool = tools{idx};
            testCase.verifyEqual(tool.name, 'run_matlab_file');
            testCase.verifyTrue(isfield(tool.input_schema.properties, 'script_path'));
        end

        function test_getSimulinkContext_noRequiredFields(testCase)
            % 测试 get_simulink_context 不需要输入参数
            tools = mbdc.ToolRegistry.getClaudeTools();

            % 找到 get_simulink_context 工具
            toolNames = cellfun(@(t) t.name, tools, 'UniformOutput', false);
            idx = find(strcmp(toolNames, 'get_simulink_context'), 1);
            testCase.verifyFalse(isempty(idx));

            tool = tools{idx};
            testCase.verifyEqual(tool.input_schema.required, {});
        end

        %% === 边界情况测试 ===

        function test_emptyToolName(testCase)
            % 测试空工具名
            testCase.verifyFalse(mbdc.ToolRegistry.isMCPTool(''));
        end

        function test_caseSensitive(testCase)
            % 测试工具名大小写敏感
            testCase.verifyTrue(mbdc.ToolRegistry.isMCPTool('evaluate_matlab_code'));
            testCase.verifyFalse(mbdc.ToolRegistry.isMCPTool('EVALUATE_MATLAB_CODE'));
        end

    end

end