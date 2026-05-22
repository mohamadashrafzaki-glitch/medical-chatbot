import { agent, tool } from "@21st-sdk/agent"
import { z } from "zod"

const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i

export default agent({
  model: "claude-sonnet-4-6",
  systemPrompt:
    "You are a MediMe assistant. You help with medical platform operations and patient data validation.",
  tools: {
    validatePatientId: tool({
      description:
        "Validate that a patient ID is a well-formed UUID v4 as used by the MediMe backend. " +
        "Returns whether the ID is valid and an error message when it is not.",
      inputSchema: z.object({
        patientId: z
          .string()
          .describe("The patient ID string to validate (expected UUID v4 format)"),
      }),
      execute: async ({ patientId }) => {
        const valid = UUID_RE.test(patientId)
        const text = valid
          ? `Patient ID "${patientId}" is a valid UUID v4.`
          : `Patient ID "${patientId}" is NOT a valid UUID v4. ` +
            "MediMe expects IDs in the form xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx."
        return { content: [{ type: "text", text }] }
      },
    }),
  },
})
