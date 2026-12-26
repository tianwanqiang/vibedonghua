import { Composition } from "remotion";
import { TerminalSimulator } from "@/components/remocn/terminal-simulator";

const TerminalSimulatorScene = () => (
  <TerminalSimulator
    lines={[
      { text: "npm run build", type: "command" },
      { text: "Compiled successfully", type: "success", delay: 14 },
    ]}
  />
);

export const MyComposition = () => {
  return (
    <Composition
      id="TerminalSimulator"
      component={TerminalSimulatorScene}
      durationInFrames={480}
      fps={60}
      width={1280}
      height={720}
    />
  );
};
