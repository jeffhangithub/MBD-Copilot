% =============================================================================
% 文件: ToolRegistry.m
% 版本: 2026-04-11
% 路径: src/+mbdc/ToolRegistry.m
% -----------------------------------------------------------------------------
% 功能说明:
%   定义暴露给 Claude 的工具。将工具定义传递给 Claude API，使其知道可以调用哪些工具。
%   每个工具对应 MATLAB MCP Core Server 的官方工具之一。
%
% 被主程序调用:
%   是 - 被 AgentLoop.runInternal() 调用
%   - AgentLoop.buildSystemPrompt() 获取工具列表
%   - AgentLoop.executeTool() 检查工具是否为 MCP 工具
%
% 死代码:
%   否 - 所有方法均被 AgentLoop 使用
% =============================================================================

classdef ToolRegistry
% mbdc.ToolRegistry  Defines the tools exposed to Claude.
%
% These tool definitions are passed to the Claude API so Claude knows what
% it can call.  Each tool maps to one of the official MATLAB MCP Core Server
% tools (evaluate_matlab_code, run_matlab_file, etc.).
%
% Usage:
%   tools = mbdc.ToolRegistry.getClaudeTools();   % cell array of tool structs

    methods (Static)

        function tools = getClaudeTools()
        % getClaudeTools  Return all tool definitions as a cell array.
            tools = {
                mbdc.ToolRegistry.toolEvaluateMatlabCode()
                mbdc.ToolRegistry.toolRunMatlabFile()
                mbdc.ToolRegistry.toolDetectToolboxes()
                mbdc.ToolRegistry.toolCheckMatlabCode()
                mbdc.ToolRegistry.toolGetSimulinkContext()
            };
        end

        function isMCPTool = isMCPTool(toolName)
            % 无论是旧的通用工具，还是新的封装工具，
            % 只要它们最终需要交给 MATLAB 执行，都必须在这个名单里。
            mcpTools = [ ...
                "evaluate_matlab_code", "run_matlab_file", ...   % 旧工具
                "detect_matlab_toolboxes", "check_matlab_code", ... % 旧工具
                "matlab_execute", ...                              % 执行工具
                "simulink_create_model", ...                       % 新工具：创建模型
                "simulink_get_model_context", ...                  % 新工具：获取模型上下文
                "simulink_add_block", ...                          % 新工具：添加模块
                "simulink_connect_blocks", ...                     % 新工具：连接模块
                "simulink_set_param", ...                          % 新工具：设置参数
                "simulation_run" ...                               % 新工具：运行仿真
            ];
            isMCPTool = any(mcpTools == string(toolName));
        end

        function definitions = getClaudeToolDefinitions()
        % getClaudeToolDefinitions  Return tool definitions in Claude 3.5 tool_use JSON schema.
        %
        %   Returns a MATLAB cell array containing tool definitions for:
        %     - matlab_execute: Execute arbitrary MATLAB commands
        %     - simulink_create_model: Create a new Simulink model
        %     - simulink_get_model_context: Get model component summary
        %     - simulink_add_block: Add a block to a model
        %     - simulink_connect_blocks: Connect two blocks with a signal line
        %     - simulink_set_param: Set block/model parameter
        %     - simulation_run: Run Simulink simulation
        %
        %   Format:符合 Claude 3.5 tool_use JSON schema
        %
        %   Usage:
        %     definitions = mbdc.ToolRegistry.getClaudeToolDefinitions();
        %     disp(jsonencode(definitions{1}));  % 查看第一个工具定义

            definitions = {
                mbdc.ToolRegistry.toolMatlabExecute()
                mbdc.ToolRegistry.toolSimulinkCreateModel()
                mbdc.ToolRegistry.toolSimulinkGetModelContext()
                mbdc.ToolRegistry.toolSimulinkAddBlock()
                mbdc.ToolRegistry.toolSimulinkConnectBlocks()
                mbdc.ToolRegistry.toolSimulinkSetParam()
                mbdc.ToolRegistry.toolSimulationRun()
            };
        end

        function names = getToolNames()
        % getToolNames  Return a string array of all tool names.
            names = [
                % 旧工具 (MCP)
                "evaluate_matlab_code"
                "run_matlab_file"
                "detect_matlab_toolboxes"
                "check_matlab_code"
                "get_simulink_context"
                % 新工具 (Claude API)
                "matlab_execute"
                "simulink_create_model"
                "simulink_get_model_context"
                "simulink_add_block"
                "simulink_connect_blocks"
                "simulink_set_param"
                "simulation_run"
            ];
        end

    end % public static

    % ------------------------------------------------------------------ %
    methods (Static, Access = private)

        function t = toolEvaluateMatlabCode()
            t.name        = 'evaluate_matlab_code';
            t.description = ['Execute MATLAB code in the live MATLAB session and return the output. ' ...
                'Use this tool to create and modify Simulink models (add_block, add_line, set_param, ' ...
                'open_system, sim, etc.), read workspace variables, and perform any MATLAB operation. ' ...
                'The code runs in the base workspace of the running MATLAB desktop.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.code.type        = 'string';
            t.input_schema.properties.code.description = ...
                'Valid MATLAB code to execute. Keep each call focused on one logical step.';
            t.input_schema.properties.project_path.type        = 'string';
            t.input_schema.properties.project_path.description = ...
                'Optional: absolute path to the project directory. MATLAB will cd there before running.';
            t.input_schema.required = {'code'};
        end

        function t = toolRunMatlabFile()
            t.name        = 'run_matlab_file';
            t.description = ['Execute a MATLAB script file (.m) and return its output. ' ...
                'Use this when you have written a complete script file to disk and want to run it.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.script_path.type        = 'string';
            t.input_schema.properties.script_path.description = ...
                'Absolute path to a .m script file to execute.';
            t.input_schema.required = {'script_path'};
        end

        function t = toolDetectToolboxes()
            t.name        = 'detect_matlab_toolboxes';
            t.description = ['Return a list of installed MATLAB toolboxes and their version numbers. ' ...
                'Call this first if you need to check whether Simulink, Control System Toolbox, ' ...
                'or any other toolbox is available before using it.'];
            t.input_schema.type       = 'object';
            t.input_schema.properties = struct();  % no inputs required
            t.input_schema.required   = {};
        end

        function t = toolCheckMatlabCode()
            t.name        = 'check_matlab_code';
            t.description = ['Perform static code analysis on a MATLAB script file. ' ...
                'Returns style warnings, potential errors, deprecated functions, and best-practice ' ...
                'violations WITHOUT executing the script. Useful for reviewing generated code before running.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.script_path.type        = 'string';
            t.input_schema.properties.script_path.description = ...
                'Absolute path to a .m file to analyse.';
            t.input_schema.required = {'script_path'};
        end

        function t = toolGetSimulinkContext()
            t.name        = 'get_simulink_context';
            t.description = ['Read the current state of all open Simulink models in the MATLAB GUI. ' ...
                'Returns model names, block counts, top-level block names, solver settings, and ' ...
                'which model is currently active. Call this at the start of a conversation about ' ...
                'an existing model to understand what is already there.'];
            t.input_schema.type       = 'object';
            t.input_schema.properties = struct();
            t.input_schema.required   = {};
        end

        function t = toolMatlabExecute()
        % toolMatlabExecute  Tool definition for matlab_execute
            t.name        = 'matlab_execute';
            t.description = ['Execute arbitrary MATLAB code in the live MATLAB session and return the output. ' ...
                'Use this tool for any MATLAB operations: calculations, data manipulation, file I/O, ' ...
                'variable inspection, etc. The code runs in the base workspace of the running MATLAB desktop.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.code.type        = 'string';
            t.input_schema.properties.code.description = ...
                ['MATLAB code to execute. Can be a single command or multiple statements. ' ...
                'Example: "a = 5; b = 10; disp(a + b)" or "whos" to list workspace variables.'];
            t.input_schema.properties.project_path.type        = 'string';
            t.input_schema.properties.project_path.description = ...
                'Optional: absolute path to project directory. MATLAB will cd there before running.';
            t.input_schema.required = {'code'};
        end

        function t = toolSimulinkCreateModel()
        % toolSimulinkCreateModel  Tool definition for simulink_create_model
            t.name        = 'simulink_create_model';
            t.description = ['Create a new Simulink model. ' ...
                'Creates an empty model with the specified name and optionally saves it to a path. ' ...
                'Use this at the start of a new modeling task.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.modelName.type        = 'string';
            t.input_schema.properties.modelName.description = ...
                ['Name for the new model (without .slx or .mdl extension). ' ...
                'Must be a valid MATLAB identifier. ' ...
                'Example: "myController" or "thermalModel".'];
            t.input_schema.properties.savePath.type        = 'string';
            t.input_schema.properties.savePath.description = ...
                ['Optional: absolute path where the model will be saved. ' ...
                'If not specified, the model is created in memory only. ' ...
                'Example: "C:/Projects/MBD/model.slx" or "models/myModel.mdl".'];
            t.input_schema.properties.template.type        = 'string';
            t.input_schema.properties.template.description = ...
                ['Optional: name of a model template to use as a starting point. ' ...
                'Common templates: "blank" (default empty model), "AUTOSAR" (for AUTOSAR models).'];
            t.input_schema.required = {'modelName'};
        end

        function t = toolSimulinkGetModelContext()
        % toolSimulinkGetModelContext  Tool definition for simulink_get_model_context
            t.name        = 'simulink_get_model_context';
            t.description = ['Get a summary of all blocks, connections, and parameters in a Simulink model. ' ...
                'Returns block names, block types, port information, line connections, and key parameters. ' ...
                'Use this to understand the structure of an existing model before modifying it.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.modelName.type        = 'string';
            t.input_schema.properties.modelName.description = ...
                ['Name of the Simulink model (without .mdl extension). ' ...
                'Example: "test_model" or "myController".'];
            t.input_schema.required = {'modelName'};
        end

        function t = toolSimulinkAddBlock()
        % toolSimulinkAddBlock  Tool definition for simulink_add_block
            t.name        = 'simulink_add_block';
            t.description = ['Add a block to a Simulink model. ' ...
                'Creates a new block of the specified type at the target location.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.blockType.type        = 'string';
            t.input_schema.properties.blockType.description = ...
                ['Type of block to add (Simulink library block type). ' ...
                'Examples: "simulink/Sources/Constant", "simulink/Sinks/Scope", ' ...
                '"simulink/Math Operations/Gain", "simulink/Discrete/Discrete PID Controller".'];
            t.input_schema.properties.targetPath.type        = 'string';
            t.input_schema.properties.targetPath.description = ...
                ['Full path where the block will be created. ' ...
                'Format: "modelName/ParentBlock/BlockName". ' ...
                'Example: "test_model/My Subsystem/Gain1".'];
            t.input_schema.properties.name.type        = 'string';
            t.input_schema.properties.name.description = ...
                ['Name for the new block (optional, defaults to block type name). ' ...
                'Must be a valid MATLAB identifier.'];
            t.input_schema.required = {'blockType', 'targetPath'};
        end

        function t = toolSimulinkConnectBlocks()
        % toolSimulinkConnectBlocks  Tool definition for simulink_connect_blocks
            t.name        = 'simulink_connect_blocks';
            t.description = ['Connect two blocks (or ports) in a Simulink model with a signal line. ' ...
                'Creates a connection between a source port and a destination port. ' ...
                'This is the preferred tool for connecting blocks after adding them.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.modelName.type        = 'string';
            t.input_schema.properties.modelName.description = ...
                'Name of the Simulink model containing the blocks.';
            t.input_schema.properties.srcBlock.type        = 'string';
            t.input_schema.properties.srcBlock.description = ...
                ['Source block name or path. Format: "BlockName" or "Subsystem/BlockName". ' ...
                'Example: "Constant" or "MySubsystem/Gain1".'];
            t.input_schema.properties.srcPort.type        = 'number';
            t.input_schema.properties.srcPort.description = ...
                ['Source port number (1-based). Default is 1 (first output port). ' ...
                'Example: 1 for the first output port.'];
            t.input_schema.properties.dstBlock.type        = 'string';
            t.input_schema.properties.dstBlock.description = ...
                ['Destination block name or path. Format: "BlockName" or "Subsystem/BlockName". ' ...
                'Example: "Scope" or "MySubsystem/PID".'];
            t.input_schema.properties.dstPort.type        = 'number';
            t.input_schema.properties.dstPort.description = ...
                ['Destination port number (1-based). Default is 1 (first input port). ' ...
                'Example: 1 for the first input port.'];
            t.input_schema.required = {'modelName', 'srcBlock', 'dstBlock'};
        end

        function t = toolSimulinkAddLine()
        % toolSimulinkAddLine  Tool definition for simulink_add_line
            t.name        = 'simulink_add_line';
            t.description = ['Connect two blocks (or ports) in a Simulink model with a signal line. ' ...
                'Creates a connection between a source port and a destination port.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.modelName.type        = 'string';
            t.input_schema.properties.modelName.description = ...
                'Name of the Simulink model containing the blocks.';
            t.input_schema.properties.srcPort.type        = 'string';
            t.input_schema.properties.srcPort.description = ...
                ['Source port specification. Format: "BlockName/PortNumber" or "BlockName/OutputPortName". ' ...
                'Examples: "Gain1/1" for first output port, "Constant/1".'];
            t.input_schema.properties.dstPort.type        = 'string';
            t.input_schema.properties.dstPort.description = ...
                ['Destination port specification. Format: "BlockName/PortNumber" or "BlockName/InputPortName". ' ...
                'Examples: "Scope/1" for first input port.'];
            t.input_schema.required = {'modelName', 'srcPort', 'dstPort'};
        end

        function t = toolSimulinkSetParam()
        % toolSimulinkSetParam  Tool definition for simulink_set_param
            t.name        = 'simulink_set_param';
            t.description = ['Set a parameter value on a Simulink block or model. ' ...
                'Use this to configure block properties like gain, sample time, dimensions, etc.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.path.type        = 'string';
            t.input_schema.properties.path.description = ...
                ['Full path to the block or model. Format: "modelName/BlockPath". ' ...
                'Use "modelName" alone for model-level parameters. ' ...
                'Examples: "test_model/Gain1", "test_model".'];
            t.input_schema.properties.paramName.type        = 'string';
            t.input_schema.properties.paramName.description = ...
                ['Name of the parameter to set. ' ...
                'Common parameters: "Gain", "Value", "SampleTime", "Position", "BackgroundColor". ' ...
                'Example: "Gain" for gain blocks.'];
            t.input_schema.properties.value.type        = 'string';
            t.input_schema.properties.value.description = ...
                ['New value for the parameter. Must be a valid value for the parameter type. ' ...
                'Examples: "2" for gain, "0.01" for sample time, "[100 50]" for position.'];
            t.input_schema.required = {'path', 'paramName', 'value'};
        end

        function t = toolSimulationRun()
        % toolSimulationRun  Tool definition for simulation_run
            t.name        = 'simulation_run';
            t.description = ['Run a Simulink simulation. ' ...
                'Starts the simulation from time 0 to the specified stop time.'];
            t.input_schema.type = 'object';
            t.input_schema.properties.modelName.type        = 'string';
            t.input_schema.properties.modelName.description = ...
                'Name of the Simulink model to simulate (without .mdl extension).';
            t.input_schema.properties.stopTime.type        = 'string';
            t.input_schema.properties.stopTime.description = ...
                ['Simulation stop time. Default is the model StopTime parameter. ' ...
                'Examples: "10" for 10 seconds, "inf" for infinite.'];
            t.input_schema.required = {'modelName'};
        end

    end % private static
end
