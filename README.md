![A dithered forge turning a stream of pixels into a chart and controls](media/banner.png)

# OpenUI Forge

**Turn model replies into interfaces people can use.**

OpenUI Forge is a **generative UI skill for Codex, Claude Code, Cursor, and other coding agents**. Point it at an existing React app. Forge helps your agent find the right files, connect your model’s stream to typed UI components, and verify that the interface renders.

In SiteQuote, the tenant has already bought one of the two window handles. Open the correction and watch the estimate go from €96 to €72. The spare stays on hold while the fitter checks that the tenant’s part fits. [Try SiteQuote](https://sacred-vault-q7xt.here.now/sitequote/)

[Find the skill on skills.sh](https://skills.sh/OthmanAdi/openui-forge) · [Listed in the official OpenUI integrations directory](https://www.openui.com/docs/integrations#miscellaneous)

## Try it in your browser

[Explore ten interactive demos](https://sacred-vault-q7xt.here.now/). The gallery uses fixture data, so you can try each decision without a provider key.

- **Will the sofa turn?** Switch to a loveseat, add a low beam, and see how much clearance is left when you lift it.
- **Can the show keep moving?** Cue the pianist when a prop repair needs 150 seconds and the stage changeover gives you 90.
- **Who buys the second handle?** Open the tenant’s correction and decide whether the spare belongs on the quote.

## Install

```bash
npx skills add OthmanAdi/openui-forge --skill openui-forge -g
```

Open your project in your coding agent and give it this first task.

> Use the openui-forge skill to inspect this project. Show what OpenUI wiring already exists and recommend the next step.

Use Node.js 22 or newer for Forge’s React setup. To run live generation, configure a model endpoint and supply the credentials your provider requires.

## What your agent does

Forge looks for OpenUI dependencies, a component library, a generated prompt, a streaming route, a frontend page, and styles. The Bash and PowerShell scripts skip build output such as `.next` and `dist` so your agent gets paths it can edit. They recognize `AgentInterface`, the standalone React `Renderer`, and older chat layouts. [Detection and validation tests](https://github.com/OthmanAdi/openui-forge/blob/main/scripts/test-detection.sh)

| Workflow | What it does |
| --- | --- |
| `/openui` | Inspect the repo and recommend the next step. |
| `/openui:scaffold` | Add OpenUI to an existing React app or start a new project with the upstream CLI. |
| `/openui:component` | Define a Zod schema and React renderer, then register the component in the library. |
| `/openui:integrate` | Connect the backend route to the frontend with the matching stream protocol. |
| `/openui:prompt` | Generate or refresh the system prompt from the component library. |
| `/openui:validate` | Walk the ten integration checks and show what needs fixing. |

Use the workflow names in your prompt. Slash command availability depends on the agent and how you installed Forge. [Full skill and workflow instructions](https://github.com/OthmanAdi/openui-forge/blob/main/skills/openui-forge/SKILL.md)

## Supported stacks

Forge includes **12 backend integration paths**, **14 installable skills** (the full skill, 12 stack variants, and a Chinese-language edition), and repository support for **11 agent platforms**.

| Backend | Stream and React integration |
| --- | --- |
| OpenAI SDK and OpenAI-compatible Chat Completions | The template returns NDJSON via `response.toReadableStream()`. Use `openAIReadableStreamAdapter()`. |
| Anthropic SDK, LangChain / LangGraph | The templates convert provider events to OpenAI-compatible SSE. Use `openAIAdapter()`. |
| Vercel AI SDK | Use the native UI message stream from `toUIMessageStreamResponse()`, with AI SDK `useChat` and OpenUI’s `Renderer`. |
| Python (FastAPI), Go (net/http), Rust (Axum), C# (ASP.NET Core), Java (Spring WebFlux), Ruby (Rails), PHP (Laravel), Elixir (Phoenix) | The handler templates use OpenAI-compatible SSE. Use `openAIAdapter()`. |

**Match the adapter to the bytes your route returns.** SSE frames carry a `data:` prefix. NDJSON sends a raw JSON object on each line. The Vercel example follows the AI SDK’s native protocol. [Adapter matrix](https://github.com/OthmanAdi/openui-forge/blob/main/skills/openui-forge/references/adapter-matrix.md) · [Backend patterns](https://github.com/OthmanAdi/openui-forge/blob/main/skills/openui-forge/references/backend-patterns.md) · [Templates](https://github.com/OthmanAdi/openui-forge/tree/main/skills/openui-forge/templates)

**React frontend.** The current chat examples use `AgentInterface` with `fetchLLM`. They target `@openuidev/react-ui` and `@openuidev/react-headless` 0.20.3, with `@openuidev/react-lang` 1.3.0. If your app uses `FullScreen`, check its installed package versions before changing the chat surface. [SSE page](https://github.com/OthmanAdi/openui-forge/blob/main/skills/openui-forge/templates/page-fullscreen.tsx.template) · [NDJSON page](https://github.com/OthmanAdi/openui-forge/blob/main/skills/openui-forge/templates/page-ndjson.tsx.template)

**Agent platforms.** Claude Code, Codex CLI, Cursor, Gemini CLI, CodeBuddy, Factory, OpenCode, Pi, Mastra, Kiro, and Continue. The repo supplies dedicated steering and rules files for Kiro and Continue. [Platform setup](https://github.com/OthmanAdi/openui-forge/blob/main/AGENTS.md)

## How the integration works

```text
Component library → system prompt → model → streamed OpenUI Lang → renderer
```

Your app defines the components and their inputs. Forge helps your agent generate the system prompt from that library and connect the model route. The model streams [OpenUI Lang](https://www.openui.com/docs/openui-lang/overview), which OpenUI parses and renders progressively using the registered components. [Component patterns](https://github.com/OthmanAdi/openui-forge/blob/main/skills/openui-forge/references/component-patterns.md)

## What validation checks

The ten-step workflow covers installed dependencies, React version, component library, Zod prop descriptions, system prompt, backend route, frontend page, styles, transport, and cross-origin requests.

The Bash and PowerShell scripts automate source checks. They use provider imports as clues. Verify the actual transport by sending a message through your configured route and watching a component render. CI runs both shells against source and build-output fixtures and checks skill installation. [Bash validator](https://github.com/OthmanAdi/openui-forge/blob/main/skills/openui-forge/scripts/validate.sh) · [PowerShell validator](https://github.com/OthmanAdi/openui-forge/blob/main/skills/openui-forge/scripts/validate.ps1) · [Skill validation workflow](https://github.com/OthmanAdi/openui-forge/actions/workflows/skill-validation.yml)

## FAQ

**When should I use Forge with the official OpenUI tools?**

Use Forge when your coding agent needs to inspect an existing project and wire together a React frontend and a specific backend. For a new project, Forge can call the official CLI, which scaffolds a Next.js app and can generate prompts and library specs. The upstream skill is a reference for OpenUI Lang, component design, rendering, and debugging. [OpenUI CLI](https://www.openui.com/docs/api-reference/cli) · [Official OpenUI skill](https://www.openui.com/docs/mcp)

**Can I use a different model provider?**

For a compatible Chat Completions endpoint, set `OPENAI_BASE_URL`, `OPENAI_MODEL`, and the provider’s credential in `OPENAI_API_KEY` when required. Check the provider’s Chat Completions compatibility before reusing a template. Azure OpenAI needs Azure-specific configuration and a deployment name. [Provider setup](https://github.com/OthmanAdi/openui-forge/blob/main/skills/openui-forge/SKILL.md#provider-routing-openai_base_url)

**Can I use Vue or Svelte?**

OpenUI ships upstream bindings for Vue 3 and Svelte 5 on `@openuidev/lang-core`. Forge’s complete frontend scaffolds target React. For Vue or Svelte, use the upstream renderer with Forge’s backend and stream guidance. [Upstream renderer integrations](https://www.openui.com/docs/integrations#renderers)

**Can I install just the skill for my stack?**

Yes. Use its name as the `--skill` value in the install command. For example, use `openui-forge-python` for FastAPI or `openui-forge-vercel` for Vercel AI SDK. [All skills](https://github.com/OthmanAdi/openui-forge/tree/main/skills)

**Which version should I install in Pi?**

Pi can load the [npm package](https://www.npmjs.com/package/openui-forge), which is at version 1.0.0. Use the GitHub install above for the current React examples and workflow updates.

## Support

Report Forge issues with your frontend, backend, package versions, and the relevant validation output. [Open an issue](https://github.com/OthmanAdi/openui-forge/issues/new) · [OpenUI docs](https://www.openui.com/docs) · [Docs for agents](https://www.openui.com/llms.txt)

[MIT license](https://github.com/OthmanAdi/openui-forge/blob/main/LICENSE) · Maintained by [Ahmad Othman Adi](https://github.com/OthmanAdi)
