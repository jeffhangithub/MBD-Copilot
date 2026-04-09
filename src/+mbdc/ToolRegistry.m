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

        function names = getToolNames()
        % getToolNames  Return a string array of all tool names.
            names = [
                "evaluate_matlab_code"
                "run_matlab_file"
                "detect_matlab_toolboxes"
                "check_matlab_code"
                "get_simulink_context"
            ];
        end

        function isMCPTool = isMCPTool(toolName)
        % isMCPTool  True if the tool should be routed through MCPBridge.
        %            False means it is handled internally by the App.
            mcpTools = ["evaluate_matlab_code", "run_matlab_file", ...
                        "detect_matlab_toolboxes",  "check_matlab_code"];
            isMCPTool = any(mcpTools == string(toolName));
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

    end % private static
end
