// NOTE: This Next.js app scaffold is NOT yet part of the pnpm workspace.
// pnpm-workspace.yaml contains no `packages:` entries — only `allowBuilds`.
//
// To run this app standalone:
//   1. cd app
//   2. Create a package.json:  pnpm init
//   3. Install deps:           pnpm add @21st-sdk/nextjs @ai-sdk/react next react react-dom
//   4. Add API_KEY_21ST to .env.local
//   5. pnpm next dev
//
// To add it to the workspace, add to pnpm-workspace.yaml:
//   packages:
//     - 'app'
// then run `pnpm install` from the repo root.

"use client"

import { AgentChat, createAgentChat } from "@21st-sdk/nextjs"
import { useChat } from "@ai-sdk/react"

const chat = createAgentChat({
  agent: "agent",
  tokenUrl: "/api/an-token",
})

export default function Page() {
  const { messages, input, handleInputChange, handleSubmit, status, stop, error } = useChat({ chat })
  
  return (
    <AgentChat
      messages={messages}
      onSend={() => handleSubmit()}
      status={status}
      onStop={stop}
      error={error ?? undefined}
    />
  )
}
