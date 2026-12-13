From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH net-next v16 0/3] Add Cortina Systems CS7542 network engine
 support
Date: Sun, 13 Dec 2026 20:51:59 +0300
Message-Id: <20261213-b4-cs7542-ethernet-v16-0-0cf059deb94b@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33TS27bMBAG4KsYWlcFh+8xiqD3KLogh8NYRWw3k
 mIkCHz3UmqKshLRpfj4OOT8eu8mHgeeuuPhvRv5NkzD9VI+wH46dHQKl0fuh1QGOimkBZCqj7q
 nyRkte55PPF547g0SmBTJseOubPw5ch5eV/Vbtyy48Ovcff89M73EH0zzYn6sHfn5pRw8f2yIY
 eKerufzMB8PwajISRhwUepApDShkFqzB7LOZAw5WGHsQp15msJa8PHwZa1XCv+n2Oltouulv7l
 e9KgjqWi8Reu/Pp7D8PS5nPewVngapvk6vq0PcoO1oP9d/QbFyyka9iSTEZW3cjdZE6ZJyEIkw
 UGR5aic2RKqJmyTUIUoHTBJOckQ05bQNeGahC4EB508JcsZdhcxfwkpoEmYQggSDjOSjxC3hK0
 J2SRsIYInQGE4B8xbwtVEuyNufQsMNmcXCe2W8DWhm4QvhI5WGmLM7OWWwJpoNxUL4XPMjpUCH
 XZNBVEb7a6CWJLhfEDSWMKBOwRqpN1XWBJKgbPnFDQGtUNkjWAbWTKqfMm4RC1BwA6pQlrm28i
 SUiFNzBlt+aP3iK6RdsZgyalEI5VXJala7JA6qNBOGSxJRRdy8iJnGf95k/v9/guDNhxuFwUAA
 A==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797184319; l=5048;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=IgiV1Y/B1ZMMXTDsbuE3uMPrneVaE309bYqHbwbqDy0=;
 b=O65koX+xgvmz2j71nmtJ7nlgf2xwn3++BdLaZxqiCIJ/sPBUdFq3Hh6Hfl+5bykV04TXSS/lq
 FhJAoRZdOG7BKzWXIhJlyEN9SfNkQz6OvZC2idOWs9Tzvu4PeWFwABD
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the three GMACs in the Cortina CS7542
network engine. It depends on the reset IDs and provider in CS7542
global-controls v7.

On Almond+ I got 128 out of 128 TCP replies over LAN1 at 1 Gbit/s
before unbinding the switch and network engine and another 128 out
of 128 after rebinding both. The sampled TX pointers matched and the
queue manager reported an empty address FIFO and no pending flush.
The test did not cover a stuck DMA engine. Both fixed links reported
RX pause and the MAC settings agreed. I did not inject pause frames.

Changes in v16:
- Describe all 14 interrupts and retain the three-interrupt layout.
  Limit port numbers to 0 through 2 and clarify the shared reset.
- Preserve GMAC drive strength and wait for FE memory initialization.
- Disable TX skb sharing, clear RX pages before their first mapping
  and give each RX pool lock its own cache line.
- Wait once per RX producer snapshot and keep the same boundary
  across NAPI polls so later arrivals cannot shorten the wait.
- Drain TX before stopping the last MAC. Check the queues and queue
  manager before reset. Retain mappings if shutdown fails.
- Let phylink resolve RX pause on full-duplex fixed links with an
  asymmetric-only partner. Keep TX pause disabled.
- Reviews:
  https://lore.kernel.org/netdev/sashiko-outbox-266875@kernel.org/
  https://lore.kernel.org/netdev/179717527748.3136.17904285689990900818@kernel.org/
  https://lore.kernel.org/netdev/179717527587.3136.4918588885641847150@kernel.org/
- Link to v15: https://patch.msgid.link/20261212-b4-cs7542-ethernet-v15-0-97afd80ff2b3@gmail.com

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

 .../bindings/net/cortina,cs7542-ethernet.yaml      |  212 ++
 MAINTAINERS                                        |    7 +
 drivers/net/ethernet/cortina/Kconfig               |   14 +
 drivers/net/ethernet/cortina/Makefile              |    3 +
 drivers/net/ethernet/cortina/cs752x_fe.c           |  477 +++++
 drivers/net/ethernet/cortina/cs752x_ne.c           | 2225 ++++++++++++++++++++
 drivers/net/ethernet/cortina/cs752x_ne.h           |   13 +
 drivers/net/ethernet/cortina/cs752x_sch_tm.c       |  690 ++++++
 8 files changed, 3641 insertions(+)
---
base-commit: a53bed0517b24acc34c90244e81c675f9afa6056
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

