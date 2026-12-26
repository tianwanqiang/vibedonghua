# Remotion video

Remotion project for this workspace. The `TerminalSimulator` composition uses the `@remocn/terminal-simulator` UI block.

## Commands

**Install Dependencies**

```console
npm i
```

**Start Preview**

```console
npm run dev
```

Open the `TerminalSimulator` composition in Remotion Studio.

**Render video**

```console
npx remotion render TerminalSimulator
```

## Terminal Simulator

The component source lives in `src/components/remocn/terminal-simulator/`. It types commands and logs in a console window and rolls older lines off the top.

```tsx
import { TerminalSimulator } from "@/components/remocn/terminal-simulator";

<TerminalSimulator
  lines={[
    { text: "npm run build", type: "command" },
    { text: "Compiled successfully", type: "success", delay: 14 },
  ]}
/>
```
