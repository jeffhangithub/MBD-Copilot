% =============================================================================
% 文件: SimulinkContextReader.m
% 版本: 2026-04-11
% 路径: src/+mbdc/SimulinkContextReader.m
% -----------------------------------------------------------------------------
% 功能说明:
%   读取当前打开的 Simulink 模型状态，并格式化为文本描述供 Claude 使用。
%   获取模型名称、块数量、顶层块名称、求解器设置等信息。
%
% 被主程序调用:
%   是 - 被 AgentLoop.buildSystemPrompt() 调用
%   - AgentLoop.executeTool('get_simulink_context') 内部调用
%
% 死代码:
%   否 - 所有方法均被 AgentLoop 使用
% =============================================================================

classdef SimulinkContextReader
% mbdc.SimulinkContextReader  Read the state of currently-open Simulink
% models and format it for inclusion in Claude's system prompt.

    methods (Static)

        function info = getCurrentModelInfo()
        % getCurrentModelInfo  Return a struct describing all open Simulink models.
        %
        % Fields:
        %   .openModels  – cell array of model name strings
        %   .activeModel – bdroot(gcs), or '' if none
        %   .models      – struct array, one entry per open model

            info.openModels  = {};
            info.activeModel = '';
            info.models      = struct([]);

            % --- Collect open block diagrams ------------------------------ %
            try
                allBD = find_system('type', 'block_diagram');
                % Filter out the Simulink library itself
                mask = ~strcmp(allBD, 'simulink');
                allBD = allBD(mask);
            catch
                return
            end

            if isempty(allBD)
                return
            end
            info.openModels = allBD(:)';

            % --- Active model -------------------------------------------- %
            try
                info.activeModel = char(bdroot(gcs));
            catch
                if ~isempty(allBD)
                    info.activeModel = allBD{1};
                end
            end

            % --- Per-model details --------------------------------------- %
            modelStructs = cell(1, numel(allBD));
            for k = 1:numel(allBD)
                modelStructs{k} = mbdc.SimulinkContextReader.describeModel(allBD{k});
            end
            if ~isempty(modelStructs)
                info.models = [modelStructs{:}];
            end
        end

        function m = describeModel(modelName)
        % describeModel  Extract a concise JSON-friendly summary of one model.

            m.name       = modelName;
            m.blockCount = 0;
            m.blockTypes = struct();
            m.topLevelBlocks = {};
            m.lineCount  = 0;
            m.stopTime   = '';
            m.solver     = '';
            m.saved      = false;

            try
                % Saved flag
                m.saved = strcmp(get_param(modelName,'Dirty'), 'off');
            catch; end

            try
                % Solver / stop-time
                m.stopTime = get_param(modelName, 'StopTime');
                m.solver   = get_param(modelName, 'Solver');
            catch; end

            try
                % Blocks (top-level only for brevity)
                topBlocks = find_system(modelName, 'SearchDepth', 1, 'type', 'block');
                topBlocks(strcmp(topBlocks, modelName)) = []; % remove root
                names = cellfun(@(b) get_param(b,'Name'), topBlocks, ...
                                'UniformOutput', false);
                types = cellfun(@(b) get_param(b,'BlockType'), topBlocks, ...
                                'UniformOutput', false);
                m.topLevelBlocks = names(:)';
                m.blockCount = numel(topBlocks);

                % Count by type
                uTypes = unique(types);
                for t = 1:numel(uTypes)
                    key = matlab.lang.makeValidName(uTypes{t});
                    m.blockTypes.(key) = sum(strcmp(types, uTypes{t}));
                end
            catch; end

            try
                % Line count
                lines = find_system(modelName, 'FindAll', 'on', 'type', 'line');
                m.lineCount = numel(lines);
            catch; end
        end

        function str = toContextString(info)
        % toContextString  Build a compact text description for the system prompt.

            if isempty(info.openModels)
                str = 'No Simulink models are currently open in MATLAB.';
                return
            end

            lines = {};
            lines{end+1} = sprintf('Open Simulink models (%d):', numel(info.openModels));

            for k = 1:numel(info.models)
                m = info.models(k);
                marker = '';
                if strcmp(m.name, info.activeModel)
                    marker = ' [ACTIVE]';
                end
                lines{end+1} = sprintf('  - %s%s: %d blocks, %d lines, StopTime=%s, Solver=%s', ...
                    m.name, marker, m.blockCount, m.lineCount, m.stopTime, m.solver);
                if ~isempty(m.topLevelBlocks)
                    preview = strjoin(m.topLevelBlocks(1:min(8,end)), ', ');
                    if numel(m.topLevelBlocks) > 8
                        preview = [preview, ', ...'];
                    end
                    lines{end+1} = sprintf('    Top-level blocks: %s', preview);
                end
            end

            str = strjoin(lines, newline);
        end

    end % static methods
end
