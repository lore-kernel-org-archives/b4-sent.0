From: Peng Shun <pengshun2007@gmail.com>
Subject: [PATCH v2 0/3] Add CAN support for SpacemiT K3
Date: Mon, 21 Dec 2026 16:34:59 +0800
Message-Id: <20261221-k3-flexcan-v2-0-1fbf9acd43e6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22OTQ6CMBCFr0K6dkxbSwFX3sOwKGWAUSimRYIh3
 F2KW5ffy/tbWUBPGNg1WZnHmQKNbgd5SpjtjGsRqN6ZSS61kKKA5wWaHhdrHCiVK1Nokdc6Y3v
 g5bGh5Si7lz8O7+qBdooN0VGZgFB542wXpYhR7ihMo/8cJ2YR43/3ZgEclORNymVqdKZv7WCoP
 9txYOW2bV8qcx//zQAAAA==
X-Change-ID: 20261219-k3-flexcan-4484a9618d67
To: Marc Kleine-Budde <mkl@pengutronix.de>, Yixun Lan <dlan@kernel.org>
Cc: Vincent Mailhol <mailhol@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Troy Mitchell <troy.mitchell@linux.spacemit.com>, 
 Paul Walmsley <pjw@kernel.org>, Palmer Dabbelt <palmer@dabbelt.com>, 
 Albert Ou <aou@eecs.berkeley.edu>, Alexandre Ghiti <alex@ghiti.fr>, 
 linux-can@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-riscv@lists.infradead.org, 
 spacemit@lists.linux.dev, Liu Changjie <liucj1228@outlook.com>, 
 Peng Shun <pengshun2007@gmail.com>, 
 Conor Dooley <conor.dooley@microchip.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797842107; l=2657;
 i=pengshun2007@gmail.com; h=from:subject:message-id;
 bh=QmjgKKE/X644g5EzE3pEpIxz3OkaroLxt/JYPX5tsUQ=;
 b=fbDAd8Gswao89IjFGCHrr8JN4e/IUKd3Fx84uv73I/2xAVqrsmfsXnBYVybQiCGNpBb7S3kq9
 VCpaJKg/lGfD/oRhb76XoO9criZTOyzIl1qaamg+ajyAGuEk9XFn2wd
X-Developer-Key: i=pengshun2007@gmail.com; a=ed25519;
 pk=PcxB1P611n3ND8UiPiuKGNas9VBq2nchxephyca3YYk=
X-Endpoint-Received: by B4 Relay for pengshun2007@gmail.com/default with auth_id=1927
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the five FlexCAN controllers in the application processor domain
of the SpacemiT K3. The separate RCPU controllers are out of scope.

Patches 1 and 2 are based on the K1 series [1] in Marc's
flexcan-spacemit branch (3e4f6134a287). Please take them through
the CAN tree. Patch 3 also applies to SpacemiT for-next
(88a521f887ab) and can go through the SpacemiT tree once the
binding is in place.

I tested the unchanged binding and DTS on a K3 BS01DCMA with a
7.4-rc1 based kernel and the K1 driver. I enabled all five ports
in a test copy of the RV2768 DTB and ran internal loopback on each
in turn. With SocketCAN local echo disabled, each port passed 100
Classical CAN frames, 100 CAN FD frames without BRS and 100 with
BRS (500 kbit/s nominal, 2 Mbit/s data). No RX/TX errors or drops
were reported. I had no external bus.

I also tested CAN0 on the vendor kernel with an instrumented
FlexCAN module. With local echo disabled, the RX mailbox received
100 standard and 100 extended RTR frames in internal loopback.

The K3 interrupt table [2] lists INT0 and INT1 for each port.
Only INT0 fired during CAN0 loopback. I couldn't trigger a warning
or error-passive transition with the pins disconnected, so I left
both interrupt columns as '?' and asked SpacemiT about INT1.

The binding and DTS passed dt_binding_check for fsl,flexcan.yaml
and riscv dtbs_check in v1.

I used OpenAI Codex to compare the BSP with the K1 series, draft the
patches and commit messages, and run tests over SSH and serial.

[1] https://lore.kernel.org/r/CH5PR19MB997156F41FAD95AC9CE2D38588AC4C2@CH5PR19MB997156.namprd19.prod.outlook.com/
[2] https://github.com/spacemit-com/docs-chip/blob/main/en/key_stone/k3/k3_docs/k3_usermanual/07_interrupts.md

---
Changes in v2:
- Add the K3 hardware feature row to flexcan.h at Marc's request.
- Pick up Conor's Acked-by on the binding.
- No changes to the binding or DTS diffs.
- Link to v1: https://patch.msgid.link/20261219-k3-flexcan-v1-0-420f5025a676@gmail.com

---
Peng Shun (3):
      dt-bindings: can: flexcan: Document the SpacemiT K3 controller
      can: flexcan: document SpacemiT K3 hardware features
      riscv: dts: spacemit: k3: Describe the five AP CAN controllers

 .../devicetree/bindings/net/can/fsl,flexcan.yaml   |  3 ++
 arch/riscv/boot/dts/spacemit/k3.dtsi               | 60 ++++++++++++++++++++++
 drivers/net/can/flexcan/flexcan.h                  |  1 +
 3 files changed, 64 insertions(+)
---
base-commit: 3e4f6134a287b47d13b6a67841be2e3b50f2c837
change-id: 20261219-k3-flexcan-4484a9618d67

Best regards,
--  
Peng Shun <pengshun2007@gmail.com>

