---
description: Wire up the LLM backend — the core integration command
---

This is the core command. It connects the component library to an LLM backend and creates the streaming pipeline.

Read `references/adapter-matrix.md` before starting — it contains the full adapter internals and compatibility details.

---

## Step 1 — Detect or ask the stack

Check the project for clues about the backend:
- Look for existing API routes (app/api/*, pages/api/*, server/*)
- Check package.json for `openai`, `@anthropic-ai/sdk`, `ai` (Vercel AI SDK), `@langchain/openai`
- Check for non-JS backends: requirements.txt (Python), go.mod (Go), Cargo.toml (Rust)

If the stack cannot be determined automatically, ask the user:
1. What is your backend language? (TypeScript/JavaScript, Python, Go, Rust)
2. What LLM provider or SDK? (OpenAI, Anthropic, Vercel AI SDK, LangChain, other)

---

## Step 2 — Follow the integration matrix

Read `references/adapter-matrix.md` for the full adapter details.

### TypeScript / JavaScript backends

**OpenAI SDK (Chat Completions):**
- Frontend adapter: `openAIReadableStreamAdapter()`
- Frontend format: `openAIMessageFormat`
- Read and adapt: `templates/api-route-openai.ts.template`
- Install: `npm install openai`

**Anthropic SDK (Claude):**
- Frontend adapter: `openAIAdapter()`
- Frontend format: `openAIMessageFormat`
- Read and adapt: `templates/api-route-anthropic.ts.template`
- Install: `npm install @anthropic-ai/sdk`
- Note: The backend converts Anthropic streaming events into OpenAI-compatible SSE (`data: {json}\n\n` lines terminated by `data: [DONE]`)

**Vercel AI SDK:**
- Frontend: native (uses `useChat` + `Renderer`)
- Read and adapt: `templates/api-route-vercel-ai.ts.template`
- Install: `npm install ai @ai-sdk/openai`
- Note: Uses `streamText` + `toUIMessageStreamResponse()`

**LangChain / LangGraph:**
- Frontend adapter: `openAIAdapter()`
- Frontend format: `openAIMessageFormat`
- Read and adapt: `templates/api-route-langchain.ts.template`
- Install: `npm install @langchain/openai @langchain/core`
- Note: The backend converts LangChain stream chunks into OpenAI-compatible SSE

### Non-JavaScript backends

Default: the backend emits SSE (`data: {json}\n\n`) and the frontend uses `openAIAdapter()`. An NDJSON variant (`openAIReadableStreamAdapter()`) is shown in `references/backend-patterns.md`; either works, as long as the frontend adapter matches the backend body. Backend loads system-prompt.txt and streams the LLM response.

Read `references/backend-patterns.md` for complete examples.

**Python (FastAPI):**
- Read and adapt: `templates/handler-python.py.template`
- Install: `pip install fastapi uvicorn openai`

**Go:**
- Read and adapt: `templates/handler-go.go.template`
- Uses net/http + OpenAI API with SSE passthrough

**Rust (Axum):**
- Read and adapt: `templates/handler-rust.rs.template`
- Dependencies: axum, tokio, reqwest, serde_json, async-stream, futures

---

## Step 3 — Generate the integration

1. **Install missing dependencies** for the detected stack
2. **Read the correct template file** from the templates/ directory for this stack
3. **Adapt the template:**
   - Replace all `${VARIABLES}` with actual values (model name, paths, API key env var)
   - Adjust import paths to match the project structure
   - Set the system prompt loading path (file path for non-JS, import for JS)
4. **Create the backend route/handler** in the appropriate location:
   - Next.js: `app/api/chat/route.ts`
   - Vite: `server/chat.ts` or `api/chat.ts`
   - Python: `main.py` or `app/routes/chat.py`
   - Go: `cmd/server/main.go` or `handlers/chat.go`
   - Rust: `src/handlers/chat.rs`
5. **Choose the page that reads the backend response.**
   - OpenAI-compatible SSE uses `templates/page-fullscreen.tsx.template` with `openAIAdapter()`.
   - OpenAI SDK NDJSON uses `templates/page-ndjson.tsx.template` with `openAIReadableStreamAdapter()`.
   - Vercel AI SDK uses the `useChat` and `Renderer` example in `skills/openui-forge-vercel/SKILL.md`.
   - Set the route URL and render with the library used to generate the server prompt.

---

## Step 4 — Validate

Run `/openui:validate` for the source checks. Send a test message and verify the expected component renders from the live response.

---

## CRITICAL RULES

- **Match the adapter to the backend body.** SSE (`data: {json}\n\n`, terminated by `data: [DONE]`) pairs with `openAIAdapter()` — the default for non-JS backends. Raw NDJSON (one JSON object per line, no `data:` prefix) pairs with `openAIReadableStreamAdapter()` — produced by OpenAI's `response.toReadableStream()` and the `backend-patterns.md` examples. Each chunk:
  ```json
  {"id":"...","object":"chat.completion.chunk","choices":[{"index":0,"delta":{"content":"token text"},"finish_reason":null}]}
  ```
  Final chunk must have `"finish_reason":"stop"` and empty delta.

- **One adapter per integration.** Never mix adapters. The frontend adapter must match the backend's output format exactly.

- **System prompt stays server-side.** Never send it to the frontend client. Load it in the API route or backend handler.

- **Always pass componentLibrary.** The `AgentInterface` component must receive the library so the renderer knows which components to render.
