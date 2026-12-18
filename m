From: Peng Shun <pengshun2007@gmail.com>
Subject: [PATCH 0/2] Add CAN support for SpacemiT K3
Date: Sat, 19 Dec 2026 01:38:46 +0800
Message-Id: <20261219-k3-flexcan-v1-0-420f5025a676@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ6CMBAE0F8he3YTW5sK/orhsC2LrJpqumpIC
 P9Oi8c3mZkFlLOwwqVZIPNPVF6pwBwaiBOlG6MMxWCP1htrOnyccHzyHCmhc62jzpt28Gcog3f
 mUeb97Nr/rd9w5/ipD7URSBlDphSnGlXCum5O3dPXhQAAAA==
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
 Peng Shun <pengshun2007@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797615530; l=2112;
 i=pengshun2007@gmail.com; h=from:subject:message-id;
 bh=0mt7VulGHRaDLHnUOFM/2YkKbPva5MpoG1/v70nuDGs=;
 b=u8HCGtFinEwtH4ORowFszfdENH5qNspFUFr/6cj0jQG4EkXvt5UBVRygV6Mi+1OVZnIJUL1xt
 p8/vygsAS/mAz6kjmfxojurRbGG2XCWhzhwuXgdMALfGJVeXAI7NgOy
X-Developer-Key: i=pengshun2007@gmail.com; a=ed25519;
 pk=PcxB1P611n3ND8UiPiuKGNas9VBq2nchxephyca3YYk=
X-Endpoint-Received: by B4 Relay for pengshun2007@gmail.com/default with auth_id=1927
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the five FlexCAN controllers in the application processor domain
of the SpacemiT K3. The separate RCPU controllers are out of scope.

The binding builds on Liu Changjie's K1 series [1] in Marc's
flexcan-spacemit branch (3e4f6134a287). The DTS change is against
SpacemiT for-next (88a521f887ab). Please take the binding through
the CAN tree and the DTS through the SpacemiT tree once the binding
dependency is in place.

I booted a K3 BS01DCMA with a 7.4-rc1 based kernel combining the
SpacemiT tree, the FlexCAN driver and binding from [1], and these
changes. I enabled all five controllers in a test copy of the RV2768
DTB and ran internal loopback on each in turn. With SocketCAN local
echo disabled, each port passed 100 Classical CAN frames, 100 CAN FD
frames without BRS and 100 with BRS (500 kbit/s nominal, 2 Mbit/s
data). No RX/TX errors or drops were reported. I had no external bus.

The K3 interrupt table [2] lists INT0 and INT1 per port. The vendor
DTS uses INT0, and all five INT0 lines delivered interrupts in the
test. I couldn't find the event mapping for INT1. Does anyone have
documentation on that line?

Checks: dt_binding_check for fsl,flexcan.yaml and riscv dtbs_check.

I used OpenAI Codex to compare the BSP with the K1 series, draft the
binding, DTS and commit messages, and build and run the tests over
SSH and serial.

[1] https://lore.kernel.org/r/CH5PR19MB997156F41FAD95AC9CE2D38588AC4C2@CH5PR19MB997156.namprd19.prod.outlook.com/
[2] https://github.com/spacemit-com/docs-chip/blob/main/en/key_stone/k3/k3_docs/k3_usermanual/07_interrupts.md

---
Peng Shun (2):
      dt-bindings: can: flexcan: Document the SpacemiT K3 controller
      riscv: dts: spacemit: k3: Describe the five AP CAN controllers

 .../devicetree/bindings/net/can/fsl,flexcan.yaml   |  3 ++
 arch/riscv/boot/dts/spacemit/k3.dtsi               | 60 ++++++++++++++++++++++
 2 files changed, 63 insertions(+)
---
base-commit: 3e4f6134a287b47d13b6a67841be2e3b50f2c837
change-id: 20261219-k3-flexcan-4484a9618d67

Best regards,
-- 
Peng Shun <pengshun2007@gmail.com>

