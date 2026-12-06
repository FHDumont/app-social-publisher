import { describe, expect, it } from "vitest"

import {
  postContentSchema,
  type PostContent,
  type Schedule,
} from "@/domain/content"
import type { ChannelResult, PostState } from "@/domain/post"
import {
  canRetry,
  decideOnApprove,
  decideOnReceive,
  isAutomatic,
  isDueNow,
  isScheduleDue,
  isScheduledFuture,
  settleState,
} from "@/domain/state-machine"

const NOW = "2026-12-06T17:00:00.000Z"
const FUTURE = "2026-12-06T18:00:00.000Z"
const PAST = "2026-12-06T16:00:00.000Z"

function content(
  overrides: {
    autoPublish?: boolean
    schedule?: Schedule
  } = {}
): PostContent {
  return postContentSchema.parse({
    schemaVersion: 1,
    deliveryId: "00000000-0000-4000-8000-000000000001",
    origin: "manual",
    createdAt: NOW,
    channels: ["x-main"],
    base: { text: "olá", media: [] },
    schedule: overrides.schedule ?? { mode: "now" },
    autoPublish: overrides.autoPublish ?? false,
  })
}

describe("isAutomatic", () => {
  it("só libera automático quando autoPublish é true", () => {
    expect(isAutomatic(content())).toBe(false)
    expect(isAutomatic(content({ autoPublish: false }))).toBe(false)
    expect(isAutomatic(content({ autoPublish: true }))).toBe(true)
  })
})

describe("isScheduledFuture e isDueNow", () => {
  it("mode now nunca é futuro e está vencido", () => {
    const c = content({ schedule: { mode: "now" } })
    expect(isScheduledFuture(c, NOW)).toBe(false)
    expect(isDueNow(c, NOW)).toBe(true)
  })

  it("mode at no futuro é agendado e ainda não está vencido", () => {
    const c = content({ schedule: { mode: "at", at: FUTURE } })
    expect(isScheduledFuture(c, NOW)).toBe(true)
    expect(isDueNow(c, NOW)).toBe(false)
  })

  it("mode at já vencido não é futuro e está devido", () => {
    const c = content({ schedule: { mode: "at", at: PAST } })
    expect(isScheduledFuture(c, NOW)).toBe(false)
    expect(isDueNow(c, NOW)).toBe(true)
  })
})

describe("decideOnReceive", () => {
  it("sem autoPublish fica em aRevisar e não publica", () => {
    expect(decideOnReceive(content(), NOW)).toEqual({
      state: "aRevisar",
      publishNow: false,
    })
    expect(
      decideOnReceive(
        content({
          autoPublish: false,
          schedule: { mode: "at", at: FUTURE },
        }),
        NOW
      )
    ).toEqual({ state: "aRevisar", publishNow: false })
  })

  it("auto + horário futuro vai para agendado", () => {
    expect(
      decideOnReceive(
        content({
          autoPublish: true,
          schedule: { mode: "at", at: FUTURE },
        }),
        NOW
      )
    ).toEqual({ state: "agendado", publishNow: false })
  })

  it("auto + now ou horário vencido dispara a publicação", () => {
    expect(
      decideOnReceive(
        content({ autoPublish: true, schedule: { mode: "now" } }),
        NOW
      )
    ).toEqual({ state: "aRevisar", publishNow: true })
    expect(
      decideOnReceive(
        content({
          autoPublish: true,
          schedule: { mode: "at", at: PAST },
        }),
        NOW
      )
    ).toEqual({ state: "aRevisar", publishNow: true })
  })
})

describe("decideOnApprove", () => {
  it("horário futuro vai para agendado, mesmo sem autoPublish", () => {
    expect(
      decideOnApprove(content({ schedule: { mode: "at", at: FUTURE } }), NOW)
    ).toEqual({ state: "agendado", publishNow: false })
  })

  it("now ou horário vencido dispara a publicação", () => {
    expect(
      decideOnApprove(content({ schedule: { mode: "now" } }), NOW)
    ).toEqual({ state: "aRevisar", publishNow: true })
    expect(
      decideOnApprove(content({ schedule: { mode: "at", at: PAST } }), NOW)
    ).toEqual({ state: "aRevisar", publishNow: true })
  })
})

describe("settleState", () => {
  function result(
    status: ChannelResult["status"],
    channel = "x-main"
  ): ChannelResult {
    return { channel, status }
  }

  it("publicado só quando nenhum canal falhou", () => {
    expect(settleState([result("publicado")])).toBe("publicado")
    expect(
      settleState([
        result("publicado", "x-main"),
        result("publicado", "ig-main"),
      ])
    ).toBe("publicado")
  })

  it("qualquer canal falhou deixa o post em falhou", () => {
    expect(
      settleState([
        result("publicado", "x-main"),
        { channel: "ig-main", status: "falhou", error: "limite" },
      ])
    ).toBe("falhou")
    expect(
      settleState([{ channel: "x-main", status: "falhou", error: "x" }])
    ).toBe("falhou")
  })
})

describe("canRetry", () => {
  it("só um post em falhou pode ser republicado", () => {
    const states: PostState[] = ["aRevisar", "agendado", "publicado", "falhou"]
    expect(states.filter(canRetry)).toEqual(["falhou"])
  })
})

describe("isScheduleDue", () => {
  it("só um agendamento at vencido está devido", () => {
    expect(
      isScheduleDue(content({ schedule: { mode: "at", at: PAST } }), NOW)
    ).toBe(true)
    expect(
      isScheduleDue(content({ schedule: { mode: "at", at: FUTURE } }), NOW)
    ).toBe(false)
    expect(isScheduleDue(content({ schedule: { mode: "now" } }), NOW)).toBe(
      false
    )
  })
})
