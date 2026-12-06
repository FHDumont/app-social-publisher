import { describe, expect, it } from "vitest"

import type { MediaKind, PostBody } from "@/domain/content"
import {
  NETWORK_IDS,
  NETWORK_LIST,
  NETWORKS,
  validateBodyForNetwork,
  type NetworkId,
} from "@/domain/networks"

function body(text: string): PostBody {
  return { text, media: [] }
}

function media(...kinds: MediaKind[]): { kind: MediaKind }[] {
  return kinds.map((kind) => ({ kind }))
}

function issuesOf(networkId: NetworkId, text: string, kinds: MediaKind[] = []) {
  return validateBodyForNetwork(
    body(text),
    NETWORKS[networkId],
    media(...kinds)
  )
}

describe("registro de redes", () => {
  it("lista as redes na ordem dos ids", () => {
    expect(NETWORK_LIST.map((n) => n.id)).toEqual([...NETWORK_IDS])
    for (const id of NETWORK_IDS) {
      expect(NETWORKS[id].id).toBe(id)
    }
  })
})

describe("validateBodyForNetwork", () => {
  it("recusa texto acima do limite da rede", () => {
    const issues = issuesOf("x", "a".repeat(281))
    expect(issues).toEqual([
      {
        level: "error",
        message: "Texto com 281 caracteres excede o limite de 280 do X.",
      },
    ])
  })

  it("avisa quando o texto passa de 90% do limite", () => {
    const issues = issuesOf("x", "a".repeat(253))
    expect(issues).toEqual([
      {
        level: "warning",
        message: "Texto perto do limite (253/280).",
      },
    ])
  })

  it("não emite questão quando o texto está abaixo de 90% do limite", () => {
    expect(issuesOf("x", "a".repeat(252))).toEqual([])
  })

  it("não limita caracteres no WordPress", () => {
    expect(issuesOf("wordpress", "a".repeat(20_000))).toEqual([])
  })

  it("recusa mais mídias do que a rede aceita", () => {
    const issues = issuesOf("youtube", "", ["video", "video"])
    expect(issues).toContainEqual({
      level: "error",
      message: "2 mídias excedem o máximo de 1 do YouTube.",
    })
  })

  it("recusa tipo de mídia que a rede não aceita", () => {
    const issues = issuesOf("x", "oi", ["document"])
    expect(issues).toEqual([
      {
        level: "error",
        message: "X não aceita: document.",
      },
    ])
  })

  it("agrega tipos inválidos sem repetir", () => {
    const issues = issuesOf("youtube", "desc", ["image", "document", "image"])
    expect(issues).toContainEqual({
      level: "error",
      message: "YouTube não aceita: image, document.",
    })
  })

  it("exige um vídeo no YouTube", () => {
    expect(issuesOf("youtube", "desc")).toEqual([
      {
        level: "error",
        message: "YouTube exige um vídeo.",
      },
    ])
    expect(issuesOf("youtube", "desc", ["video"])).toEqual([])
  })

  it("aceita um post válido no Instagram com carrossel de imagens", () => {
    expect(issuesOf("instagram", "foto", ["image", "image"])).toEqual([])
  })
})
