<!--
================================================================================
文件: MCP_Connection_Troubleshooting.md
版本: 2026-04-11
路径: Doc/MCP_Connection_Troubleshooting.md
--------------------------------------------------------------------------------
功能说明:
  MCP 连接问题排查与解决文档。详细说明:
  - MCP 服务器启动正常但客户端超时的问题
  - JSON-RPC 响应等待超时的排查过程
  - 语法错误等初步诊断结果

被主程序调用:
  否 - 纯文档文件，不被任何代码引用

死代码:
  否 - 文档文件
================================================================================
-->

# MCP 连接问题排查与解决

## 问题概述

MBD Copilot 在初始化 MCP (Model Context Protocol) 连接时遇到超时问题。MCP 服务器启动正常，但客户端一直收不到 JSON-RPC 响应，最终在 `readUntilId` 中等待超时。

## 排查过程

### 1. 初步诊断：语法错误

**问题**：
```
错误: 文件: MBDCopilot.m 行: 293 列: 35
意外的 '['。调用函数或对变量进行索引时，请使用圆括号。
```

**原因**：
`MBDCopilot.m` 文件中存在重复的代码块（line 293-302），导致语法错误。

**解决**：
删除重复的代码片段，保留正确的 `initBackend` 函数结束部分。

---

### 2. 类路径问题

**问题**：
```
错误使用 MBDCopilot.run (第 768 行)
定义类 'MBDCopilot' 的属性 'Session' 时出错。'mbdc.ConversationSession' 未识别为类。
```

**原因**：
`src` 文件夹（包含 `+mbdc` 包）没有添加到 MATLAB 路径中。

**解决**：
运行 `startup_MBDCopilot.m` 脚本，将必要的文件夹添加到 MATLAB 路径：
```matlab
run('startup_MBDCopilot.m')
```

---

### 3. 核心问题：Java 字节流读取失败

这是最关键也最隐蔽的问题。

#### 3.1 问题现象

```
[MCP stderr] {"time":"...","level":"INFO","msg":"Application startup complete"}
[MCP stderr] {"time":"...","level":"INFO","msg":"Added tools to MCP SDK server","count":5}
Sending initialize request to MCP server...
[MCP stdout] Received 1668 bytes
Still waiting for response (id=1), elapsed: 10s...
Still waiting for response (id=1), elapsed: 20s...
...
```

- MCP 服务器日志显示启动成功
- 客户端显示收到 1668 字节
- 但解析不到任何 JSON 响应
- 最终超时失败

#### 3.2 深入调试

添加调试代码查看原始字节：

```matlab
fprintf('[DEBUG] First 10 raw int8 values: %s\n', mat2str(javaBytes(1:min(10,nRead))));
```

输出：
```
[DEBUG] First 10 raw int8 values: [0 0 0 0 0 0 0 0 0 0]
[MCP stdout] Buffer hex (first 100 bytes): 00 00 00 00 00 00 00 00 ...
```

**结论**：收到的 1668 字节全是 `0x00`（null），不是有效的 JSON 数据。

#### 3.3 根本原因

原始代码：
```matlab
function pumpBuffer(obj)
    avail = obj.StdOutBuf.available();
    if avail <= 0, return; end
    
    % 创建 MATLAB int8 数组
    javaBytes = zeros(1, avail, 'int8');
    
    % 尝试让 Java 写入 MATLAB 数组
    nRead = obj.StdOutBuf.read(javaBytes, 0, avail);
    
    % 转换为字符
    newChars = char(uint8(javaBytes(1:nRead)));
    obj.ReadBuf = [obj.ReadBuf, newChars];
end
```

**问题所在**：
- `zeros(1, avail, 'int8')` 创建的是 **MATLAB 数组**，不是 Java 原生字节数组
- Java 的 `InputStream.read(byte[], offset, length)` 方法需要 **Java 原生 byte[]**
- Java 无法直接修改 MATLAB 数组的内容
- 结果：`read()` 返回读取了 1668 字节，但实际数据没有写入数组

#### 3.4 尝试的解决方案

**方案 1**：使用 `typecast` 转换
```matlab
javaBytes = zeros(1, avail, 'int8');
nRead = obj.StdOutBuf.read(javaBytes, 0, avail);
bytes = typecast(javaBytes(1:nRead), 'uint8');  // 还是全 0
```
❌ 失败：问题在读取阶段，转换无济于事

**方案 2**：手动循环转换 signed/unsigned
```matlab
for i = 1:nRead
    b = double(javaBytes(i));
    if b < 0
        bytes(i) = uint8(256 + b);
    else
        bytes(i) = uint8(b);
    end
end
```
❌ 失败：`javaBytes` 本身就是全 0

**方案 3**：创建 Java 对象数组
```matlab
javaBytes = javaArray('java.lang.Byte.TYPE', avail);
```
❌ 失败：`未在 Java 类路径中找到类 java.lang.Byte.TYPE`

**方案 4**：创建 Java Byte 包装类数组
```matlab
javaBytes = javaArray('java.lang.Byte', avail);
```
❌ 失败：`没有为类 'java.io.BufferedInputStream' 找到具有匹配签名的方法 'read'`
（`read()` 需要原始类型 `byte[]`，不是包装类 `Byte[]`）

#### 3.5 最终解决方案

使用 `read()` 的无参数版本，逐字节读取：

```matlab
function pumpBuffer(obj)
    avail = obj.StdOutBuf.available();
    if avail <= 0, return; end

    % 逐字节读取（虽然慢但可靠）
    bytes = uint8(zeros(1, avail));
    for i = 1:avail
        b = obj.StdOutBuf.read();  % 无参数版本，返回单个 int
        if b == -1  % EOF
            bytes = bytes(1:i-1);
            break;
        end
        % Java 返回的是 0-255 的 int，但如果原始是负数会返回 -1
        % 实际上 read() 无参数版本返回 0-255，不需要转换
        if b < 0
            bytes(i) = uint8(256 + b);
        else
            bytes(i) = uint8(b);
        end
    end

    if ~isempty(bytes)
        newChars = char(bytes);
        obj.ReadBuf = [obj.ReadBuf, newChars];
    end
end
```

✅ **成功**：能够正确读取 JSON 数据

**验证输出**：
```
[MCP stdout] Received 1668 bytes, buffer now 1668 chars
[MCP stdout] First 500 chars:
{"jsonrpc":"2.0","method":"notifications/resources/list_changed","params":{}}
{"jsonrpc":"2.0","method":"notifications/tools/list_changed","params":{}}
{"jsonrpc":"2.0","id":1,"result":{"capabilities":{"logging":{},"resources":...
```

---

### 4. 次要优化

#### 4.1 增加等待时间

```matlab
% 启动后等待时间：5s → 20s
pause(20.0);

% 响应超时时间：300s → 600s
timeout_s = 600;
```

**原因**：MATLAB 首次启动（尤其是 desktop 模式）可能需要较长时间初始化。

#### 4.2 优化初始化流程

```matlab
function initialize(obj)
    % ... 发送 initialize 请求 ...
    resp = obj.sendRequest('initialize', p);
    
    % 等待服务器处理完成
    pause(2.0);
    
    % 再发送 initialized notification
    obj.sendNotification('notifications/initialized', struct());
end
```

**原因**：某些 MCP 服务器需要时间处理 `initialize` 请求，立即发送 `initialized` 可能导致问题。

#### 4.3 改进调试输出

```matlab
% 显示完整的 JSON 内容（前 500 字符）
fprintf('[MCP stdout] First 500 chars:\n%s\n', obj.ReadBuf(1:500));

% 显示第一行 JSON
nlIdx = find(obj.ReadBuf == char(10), 1);
if ~isempty(nlIdx)
    firstLine = strtrim(obj.ReadBuf(1:nlIdx-1));
    fprintf('[MCP stdout] First line: %s\n', firstLine);
end
```

---

### 5. 工具列表解析问题

**问题**：
```
FAILED: 串联的结构体数组中的字段数不匹配。
```

**原因**：
MCP 返回的工具列表中，不同工具的字段不完全一致：
- 有些工具有 `outputSchema` 字段
- 有些工具没有 `outputSchema` 字段

原始代码：
```matlab
tools = [raw{:}];  % 尝试直接串联 cell 数组中的结构体
```

这会因为字段不匹配而失败。

**解决**：
手动循环构建统一的结构体数组：

```matlab
function tools = fetchToolList(obj)
    resp  = obj.sendRequest('tools/list', struct());
    tools = struct([]);
    if isfield(resp,'result') && isfield(resp.result,'tools')
        raw = resp.result.tools;
        if iscell(raw) && ~isempty(raw)
            % 手动构建，确保字段统一
            tools = struct([]);
            for i = 1:numel(raw)
                tools(i).name = raw{i}.name;
                tools(i).description = raw{i}.description;
                if isfield(raw{i}, 'inputSchema')
                    tools(i).inputSchema = raw{i}.inputSchema;
                else
                    tools(i).inputSchema = struct();
                end
            end
        elseif isstruct(raw) && ~isempty(raw)
            tools = raw;
        end
    end
end
```

---

## 最终结果

```
>> debug_mcp
Starting MCP server...
Waiting for MATLAB MCP server to initialize...
Sending initialize request to MCP server...
[MCP stdout] Received 1668 bytes, buffer now 1668 chars
[MCP stdout] First 500 chars:
{"jsonrpc":"2.0","method":"notifications/resources/list_changed","params":{}}
...
Sending initialized notification...
MCP server initialized successfully.
SUCCESS: MCP initialized
Available tools: 5
  - check_matlab_code
  - detect_matlab_toolboxes
  - evaluate_matlab_code
  - run_matlab_file
  - run_matlab_test_file
```

✅ MCP 连接成功！

---

## 关键教训

### 1. MATLAB 与 Java 互操作的陷阱

**核心问题**：MATLAB 数组和 Java 数组是不同的内存模型

- ❌ **错误做法**：
  ```matlab
  matlabArray = zeros(1, 100, 'int8');
  javaStream.read(matlabArray, 0, 100);  // Java 无法写入
  ```

- ✅ **正确做法**：
  ```matlab
  % 方案 1：逐字节读取
  for i = 1:n
      byte = javaStream.read();  // 返回 int (0-255 或 -1)
  end
  
  % 方案 2：使用 Java 原生数组（复杂，不推荐）
  javaBytes = javaMethod('newInstance', ...
      java.lang.reflect.Array, java.lang.Byte.TYPE, 100);
  ```

### 2. 调试策略

1. **从表象到本质**：
   - 表象：超时等待响应
   - 本质：字节读取失败

2. **逐步细化**：
   - 先看是否收到数据（字节数）
   - 再看数据内容（hex dump）
   - 最后定位到具体的 API 调用问题

3. **不要盲目重试**：
   - 增加等待时间只是缓解症状
   - 必须找到根本原因

### 3. MCP 协议细节

- 使用 **newline-delimited JSON**（每行一个 JSON 对象）
- 需要区分：
  - **Notifications**：无 `id` 字段，不需要响应
  - **Responses**：有 `id` 字段，对应之前的请求
- 工具列表的字段可能不统一，需要容错处理

### 4. MATLAB 特有问题

- Java 互操作的文档不够详细
- 错误信息有时不够明确（如 "read returned 1668" 但实际没读到）
- 需要通过实验验证行为

---

## 相关文件

- `src/+mbdc/MCPBridge.m` - MCP 客户端实现
- `debug_mcp.m` - 调试脚本
- `startup_MBDCopilot.m` - 路径配置脚本

---

## 参考资源

- [Model Context Protocol Specification](https://modelcontextprotocol.io/)
- [MATLAB Java Integration](https://www.mathworks.com/help/matlab/java-packages.html)
- [JSON-RPC 2.0 Specification](https://www.jsonrpc.org/specification)
