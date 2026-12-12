From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH net-next v15 0/3] Add Cortina Systems CS7542 network engine
 support
Date: Sat, 12 Dec 2026 17:58:04 +0300
Message-Id: <20261212-b4-cs7542-ethernet-v15-0-97afd80ff2b3@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33S227cIBAG4FdZ+bquGGA4rKqq71H1gsOQddX1J
 saxEkX77sVOoiIb9ZLTx8D8b12maaDcnU9v3UTLkIfbWAaAX05duLjxgfohlomOM64AuOi97EP
 WKHlP84WmkeYebQCMPmjS1JWDjxOl4WVTf3brhpFe5u7X+0p+9r8pzKv5sXeip+dy8fxxwLtMf
 bhdr8N8PhmOijkdCGPUwjEwqDyUQiQZSNEoQ9onlCt1pZzdVvD59G2rlzPzWWx+zeE29ovuWW+
 lD8KjUVaZHw9XN/z5Wu77vlV4GfJ8m163D1lgK+h/T1+geCl6JBN4RFZ5G7fwmsAmwQsRGTkRF
 HmhcU+ImlBNQhSidACj0JzAxz0ha0I3CVkIcjKaEBUlODwE/xGcQZPAQrDAtE02GA9+T6ia4E1
 CFcKZAJYhJWfTntA10e6I3v7COpWS9sGqPWFqQjYJUwjpFcdANpHhe8LWRLupthAm+aRJCJDu0
 FRgtdHuKrA1Gdo4G6Qt4bAHBGqk3VdYExocJUPRSevEAeE1YtvImlFhSsa5lRwYHJAqpGW9jaw
 pZRx9SlYh6CMia6SdMVhzyi1yYURJqmQ1cr/f/wKqou1P0gQAAA==
X-Change-ID: 20261123-b4-cs7542-ethernet-59c15dbc7e7e
To: Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Linus Walleij <linusw@kernel.org>
Cc: Philipp Zabel <p.zabel@pengutronix.de>, 
 Hans Ulli Kroll <ulli.kroll@googlemail.com>, 
 Russell King <linux@armlinux.org.uk>, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, Willem de Bruijn <willemb@google.com>, 
 netdev@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797087484; l=3857;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=cbeSgimzlEbhJhNU4MEnvqsCOC7oXHhkRcwIA5nzBLM=;
 b=mi9NU4sBqBa3N2rrXruF+4iJ8p4d9HqW7wilqXWpf+JhDhDv35BU1560hRI2B/x+iyslmlj69
 Borjd+YWvn2A/xnYYLWR1ONuTuA6kc+8tQJKaNh0j8bs9SsNVXm9/SE
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds the three-GMAC network engine used by Cortina CS7542.
It depends on the reset IDs and provider in CS7542 global-controls v7.

I tested the RX changes on Almond+ with three RAM boots. Each run
completed 128 TCP connections via LAN1 with verified replies. Neither
the CPU port nor LAN1 recorded RX errors, drops or FIFO errors. This
was a functional test on one port. I did not measure throughput or
contention between ports.

Changes in v15:
- Use one lock per RX pool to claim buffers and hand them back to
  the queue manager. Keep a shared lock for the FIFO and refill lists.
- Defer RX tail and ownership retries with a per-port timer. Preserve
  the settling time for DMA and report the actual NAPI work done.
- Add MODULE_AUTHOR() and keep review links in the cover letter.
- Review: https://lore.kernel.org/netdev/sashiko-outbox-265579@kernel.org/
- Link to v14: https://patch.msgid.link/20261211-b4-cs7542-ethernet-v14-0-2952383cd640@gmail.com

Changes in v14:
- Drop the RESET_CONTROLLER Kconfig dependency following Philipp
  Zabel's review. Probe continues to require the seven exclusive reset
  controls. The ARM module also builds with reset support disabled.
- Follow DT property order in the binding and example, and separate
  the fixed-link node from the preceding property.
- Expedite an already pending RX refill when the batch budget is
  exhausted. Keep the existing retry when the hardware FIFO is full.
- Preserve the DDR tail settle delay and limit it to once per NAPI
  poll. Repoll before waiting on a second tail.
- Link to v13: https://patch.msgid.link/20261210-b4-cs7542-ethernet-v13-0-025bff965171@gmail.com

Changes in v13:
- Refer to global-controls v7 in the binding and describe hardware.
- Gate the driver on CS7542 or COMPILE_TEST.
- Verify RX buffer ownership before claiming an RX descriptor and
  require rebinding if ownership cannot be established.
- Let phylink handle carrier and fixed-link GPIO. Apply RX-only PAUSE
  to full-duplex asymmetric fixed links in the MAC.
- Preserve the unused QM MTU field and document the XRAM and VOQ setup.
- Recheck the XRAM tail before completing NAPI, batch QM FIFO refills
  and keep RX interrupt coalescing disabled.

Series dependencies: https://patch.msgid.link/20261208-cs7542-syscon-v7-0-94bc3b586968@gmail.com
Review: https://lore.kernel.org/netdev/c6ff9d655a384d2d8d0a1932fbf45306656f4f8f.camel@pengutronix.de/

---
Fil Dunsky (3):
      dt-bindings: net: Add Cortina CS7542 network engine
      net: cortina: Add CS7542 CPU network datapath
      MAINTAINERS: Add CS7542 network engine support

 .../bindings/net/cortina,cs7542-ethernet.yaml      |  162 ++
 MAINTAINERS                                        |    7 +
 drivers/net/ethernet/cortina/Kconfig               |   14 +
 drivers/net/ethernet/cortina/Makefile              |    3 +
 drivers/net/ethernet/cortina/cs752x_fe.c           |  475 +++++
 drivers/net/ethernet/cortina/cs752x_ne.c           | 2119 ++++++++++++++++++++
 drivers/net/ethernet/cortina/cs752x_ne.h           |   13 +
 drivers/net/ethernet/cortina/cs752x_sch_tm.c       |  690 +++++++
 8 files changed, 3483 insertions(+)
---
base-commit: 82560a7ce5dd73a01856b11124e81fd868e7bf54
change-id: 20261123-b4-cs7542-ethernet-59c15dbc7e7e
prerequisite-message-id: <20261208-cs7542-syscon-v7-0-94bc3b586968@gmail.com>
prerequisite-patch-id: 27fe25055bcadb3c3fbc8b6788f31c2fb791df38
prerequisite-patch-id: 3a72bfb97a8b8d54a532e67116fac24ef8e4cddf
prerequisite-patch-id: ba09f70c0f7c0acf2fe012c5ef8e06a05710657a
prerequisite-patch-id: 66fccae72a8f951ac0ee182490e98543af29bd89
prerequisite-patch-id: 7fbe9405265ef3d1ec62811415a46c0061afd7c8
prerequisite-patch-id: dc663ae1878ed0321a83eb8062ecf4fc379f122b

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

