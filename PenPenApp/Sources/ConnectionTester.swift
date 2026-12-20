import EchoCore
import Foundation

struct ConnectionTestResult: Equatable, Sendable {
    let success: Bool
    let message: String
}

enum ConnectionTester {
    /// Probes the Alibaba Cloud DashScope Realtime ASR WebSocket handshake and authentication.
    static func testASR(config: ASRConfig) async -> ConnectionTestResult {
        let key = config.resolvedAPIKey()
        guard !key.isEmpty else {
            return ConnectionTestResult(success: false, message: "请先填写阿里云百炼 API Key")
        }

        let endpoint = config.endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: endpoint, encodingInvalidCharacters: false),
              ["ws", "wss"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, !host.isEmpty else {
            return ConnectionTestResult(success: false, message: "WebSocket 地址格式无效，请以 wss:// 开头")
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("realtime=v1", forHTTPHeaderField: "OpenAI-Beta")

        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.timeoutIntervalForRequest = 10
        sessionConfig.timeoutIntervalForResource = 12
        let session = URLSession(configuration: sessionConfig)
        let socket = session.webSocketTask(with: request)
        let started = ContinuousClock.now
        socket.resume()

        defer {
            socket.cancel(with: .normalClosure, reason: nil)
            session.invalidateAndCancel()
        }

        return await withTaskGroup(of: ConnectionTestResult.self) { group in
            group.addTask {
                do {
                    let message = try await socket.receive()
                    let text: String
                    switch message {
                    case .string(let str):
                        text = str
                    case .data(let data):
                        text = String(data: data, encoding: .utf8) ?? ""
                    @unknown default:
                        text = ""
                    }

                    let event = RealtimeEventParser.parse(jsonString: text)
                    let elapsed = started.duration(to: .now).components
                    let ms = max(1, Int(elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000))

                    switch event {
                    case .sessionCreated, .sessionUpdated:
                        return ConnectionTestResult(
                            success: true,
                            message: "连接成功（耗时 \(ms) ms），百炼实时语音通道已就绪。"
                        )
                    case .serverError(let code, let msg):
                        let detail = (code?.isEmpty == false) ? "[\(code!)] \(msg)" : msg
                        return ConnectionTestResult(success: false, message: "服务端报错：\(detail)")
                    default:
                        return ConnectionTestResult(
                            success: true,
                            message: "握手成功（耗时 \(ms) ms），实时通道响应正常。"
                        )
                    }
                } catch {
                    let nsError = error as NSError
                    if nsError.code == NSURLErrorCancelled {
                        return ConnectionTestResult(success: false, message: "连接超时，请检查网络或端点地址")
                    }
                    return ConnectionTestResult(
                        success: false,
                        message: "连接失败：\(error.localizedDescription)"
                    )
                }
            }

            group.addTask {
                try? await Task.sleep(for: .seconds(10))
                return ConnectionTestResult(success: false, message: "连接超时（10 秒内未收到握手响应），请检查网络或 API Key")
            }

            let first = await group.next() ?? ConnectionTestResult(success: false, message: "连接测试中断")
            group.cancelAll()
            return first
        }
    }

    /// Probes the configured OpenAI-compatible Chat Completions endpoint with a minimal request.
    static func testLLM(config: LLMConfig) async -> ConnectionTestResult {
        let key = config.resolvedAPIKey()
        guard !key.isEmpty else {
            return ConnectionTestResult(success: false, message: "请先填写 LLM API Key")
        }

        let cleanBase = config.baseUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/ "))
        let model = config.model.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else {
            return ConnectionTestResult(success: false, message: "请先填写模型名称（如 deepseek-chat）")
        }

        let endpointString = cleanBase.hasSuffix("/chat/completions")
            ? cleanBase
            : "\(cleanBase)/chat/completions"

        guard let url = URL(string: endpointString),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              let host = url.host, !host.isEmpty else {
            return ConnectionTestResult(success: false, message: "Base URL 格式无效：\(ErrorSanitizer.endpointSummary(cleanBase))")
        }

        var body: [String: Any] = [
            "model": model,
            "messages": [
                ["role": "user", "content": "Reply OK"]
            ],
            "max_tokens": 8,
            "temperature": 0,
            "stream": false
        ]

        let lowerBase = cleanBase.lowercased()
        if config.disableThinking {
            if lowerBase.contains("dashscope") {
                body["enable_thinking"] = false
            } else if lowerBase.contains("deepseek.com") {
                body["thinking"] = ["type": "disabled"]
            }
        }

        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
            return ConnectionTestResult(success: false, message: "构造测试请求失败")
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 15
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = httpBody

        let sessionConfig = URLSessionConfiguration.ephemeral
        sessionConfig.timeoutIntervalForRequest = 15
        sessionConfig.timeoutIntervalForResource = 20
        let session = URLSession(configuration: sessionConfig)
        defer { session.invalidateAndCancel() }

        let started = ContinuousClock.now
        do {
            let (data, response) = try await session.data(for: request)
            let elapsed = started.duration(to: .now).components
            let ms = max(1, Int(elapsed.seconds * 1000 + elapsed.attoseconds / 1_000_000_000_000_000))

            guard let http = response as? HTTPURLResponse else {
                return ConnectionTestResult(success: false, message: "未收到有效的 HTTP 响应")
            }

            guard (200..<300).contains(http.statusCode) else {
                let rawBody = String(data: data, encoding: .utf8) ?? ""
                let summary = ErrorSanitizer.httpSummary(rawBody, apiKey: key)
                return ConnectionTestResult(
                    success: false,
                    message: "接口返回 HTTP \(http.statusCode)：\(summary)"
                )
            }

            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let choices = json["choices"] as? [[String: Any]], !choices.isEmpty {
                return ConnectionTestResult(
                    success: true,
                    message: "连接成功（耗时 \(ms) ms），模型 \(model) 响应正常。"
                )
            }

            return ConnectionTestResult(
                success: true,
                message: "连接成功（耗时 \(ms) ms），接口已返回有效数据。"
            )
        } catch {
            return ConnectionTestResult(
                success: false,
                message: "请求失败：\(error.localizedDescription)"
            )
        }
    }
}
