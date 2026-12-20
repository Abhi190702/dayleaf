import OpenAI from "openai";
import { GoogleGenAI, Type } from "@google/genai";
import {
  proposal,
  input,
  guidance,
  type Chat,
  type Chunk,
} from "./contract.ts";
import type { Config } from "./config.ts";
const description =
  "Preview a new time limit in minutes per daily routine. Preserve locked steps.";
export async function* provider(
  c: Config,
  q: Chat,
  signal: AbortSignal,
): AsyncGenerator<Chunk> {
  const action = q.proposals && q.context.some((v) => v.type === "routine");
  if (q.provider === "openai") {
    const ai = new OpenAI({
      apiKey: c.OPENAI_API_KEY,
      maxRetries: 0,
      baseURL: "https://api.openai.com/v1",
    });
    const stream = await ai.responses.create(
      {
        model: c.OPENAI_MODEL,
        store: false,
        stream: true,
        max_output_tokens: c.MAX_OUTPUT,
        instructions: guidance,
        input: [
          ...q.history.map((m) => ({ role: m.role, content: m.text })),
          { role: "user", content: input(q) },
        ],
        tools: action
          ? [
              {
                type: "function",
                name: "propose_time",
                description,
                strict: true,
                parameters: {
                  type: "object",
                  additionalProperties: false,
                  properties: {
                    minutes: { type: "integer" },
                    reason: { type: "string" },
                  },
                  required: ["minutes", "reason"],
                },
              },
            ]
          : [],
        parallel_tool_calls: false,
      },
      { signal },
    );
    for await (const e of stream) {
      if (e.type === "response.output_text.delta") yield { text: e.delta };
      if (e.type === "response.refusal.delta") throw Error("safety");
      if (
        e.type === "response.output_item.done" &&
        e.item.type === "function_call"
      ) {
        if (!action || e.item.name !== "propose_time")
          throw Error("invalid_action");
        yield { change: proposal.parse(JSON.parse(e.item.arguments)) };
      }
      if (e.type === "response.completed") {
        const u = e.response.usage;
        yield {
          usage: { input: u?.input_tokens ?? 0, output: u?.output_tokens ?? 0 },
        };
        return;
      }
      if (["response.incomplete", "response.failed", "error"].includes(e.type))
        throw Error("interrupted");
    }
  } else {
    const ai = new GoogleGenAI({
      apiKey: c.GEMINI_API_KEY,
      vertexai: false,
      httpOptions: { retryOptions: { attempts: 1 } },
    });
    const stream = await ai.models.generateContentStream({
      model: c.GEMINI_MODEL,
      contents: [
        ...q.history.map((m) => ({
          role: m.role === "assistant" ? "model" : "user",
          parts: [{ text: m.text }],
        })),
        { role: "user", parts: [{ text: input(q) }] },
      ],
      config: {
        systemInstruction: guidance,
        abortSignal: signal,
        maxOutputTokens: c.MAX_OUTPUT,
        thinkingConfig: { thinkingBudget: 0 },
        tools: action
          ? [
              {
                functionDeclarations: [
                  {
                    name: "propose_time",
                    description,
                    parameters: {
                      type: Type.OBJECT,
                      properties: {
                        minutes: { type: Type.INTEGER },
                        reason: { type: Type.STRING },
                      },
                      required: ["minutes", "reason"],
                    },
                  },
                ],
              },
            ]
          : [],
      },
    });
    let complete = false,
      usage = { input: 0, output: 0 };
    for await (const e of stream) {
      const f = e.candidates?.[0]?.finishReason;
      if (e.promptFeedback?.blockReason || (f && f !== "STOP"))
        throw Error(f === "MAX_TOKENS" ? "interrupted" : "safety");
      for (const part of e.candidates?.[0]?.content?.parts ?? []) {
        if (part.text && !part.thought) yield { text: part.text };
        if (part.functionCall) {
          if (!action || part.functionCall.name !== "propose_time")
            throw Error("invalid_action");
          yield { change: proposal.parse(part.functionCall.args) };
        }
      }
      if (e.usageMetadata)
        usage = {
          input: e.usageMetadata.promptTokenCount ?? 0,
          output:
            (e.usageMetadata.candidatesTokenCount ?? 0) +
            (e.usageMetadata.thoughtsTokenCount ?? 0),
        };
      if (f === "STOP") complete = true;
    }
    if (complete) {
      yield { usage };
      return;
    }
  }
  throw Error("interrupted");
}
