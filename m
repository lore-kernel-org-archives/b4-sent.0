From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH net-next v11 0/3] Add Cortina Systems CS7542 MDIO
 controller support
Date: Sun, 13 Dec 2026 20:51:54 +0300
Message-Id: <20261213-b4-cs7542-mdio-v11-0-bf2c61c09dd7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33SzU7EIBAH8FfZcBbDDMOXJ9/DeCgUdjFua9rar
 Nnsu0vXg6REj3z8/jNDuLI5TjnO7OlwZVNc85zHoSwAHg4snLrhGHnuywZDgRoAJffEw2wUIT/
 3eeQxEEWjTLRIrKCPKaZ8uSe+sCEufIiXhb3+nMyf/i2GZcvb7p7yvIzT1734CnfxV5kVuOAad
 S86EaWn/vl47vL7YxjP9/AV/+dYuBSkVbQSrJJ7LmuuGy43rox0nUgSUe051dw0nAovbZsURCD
 TN1z9chTUcFV4cN55BT4p28yua64argtHtFECpgTk99zUvG3ebC8fhBTg0cQu7bmtuWu4Lbx31
 Hsihxa6PXcVB2i4K7xToLSToK3Tew6i9tj+G7EFhJTI2ai9EHXA7Xb7BmlNXM4CAwAA
X-Change-ID: 20261123-b4-cs7542-mdio-ec44e757e824
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andrew Lunn <andrew@lunn.ch>, 
 Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, Andrew Lunn <andrew+netdev@lunn.ch>
Cc: Markus Elfring <Markus.Elfring@web.de>, 
 Willem de Bruijn <willemb@google.com>, netdev@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797184314; l=3969;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=GIJhuXDUEi81/xdF4rmeBeDwEqxUDmSwOrOwHipMvnw=;
 b=myYsIVXR3UeTy0sF1rJ1wOz/gwgEouXxMmqqMEl8PyVt2EfXrDjQAyD6ARO2TIjm/3j6BxTju
 cl0senLqsj7CyiySeTQajpvVzkm4paGQ4Ol+9YBDIPSN8KXIt11a7tL
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds a Clause 22 MDIO controller with an APB input clock.
It uses bounded, sleepable polling. The driver accepts an optional
MDC frequency limit and preserves a nonzero firmware divider when the
board omits that limit.

On Almond+ I slowed down a PHY ID read by setting the MDC divider to
65535 while keeping the normal software timeout. START stayed set
when the read timed out. A second request timed out waiting for idle
and left the address intact. After the first command completed and I
restored the divider, a fresh read of the other ID register returned
the expected 0xd036. I also checked PHY ID reads between the driver's
suspend and resume callbacks.

Changes in v11:
- Wait for START to clear before changing the divider or issuing a
  command. Discard a late DONE before starting the next transfer.
- Keep PHY reads available during system sleep transitions. Check
  manual mode and restore a lost divider under the MDIO bus lock.
- Require COMMON_CLK and describe MDC rate selection in Kconfig.
- Review: https://lore.kernel.org/netdev/179717394912.3136.14724983774892054825@kernel.org/
- Link to v10: https://patch.msgid.link/20261212-b4-cs7542-mdio-v10-0-acff498e6b00@gmail.com

Changes in v10:
- Require a positive clock-frequency when specified. The binding
  example passes with the property omitted, at 1 Hz and at 2.5 MHz.
  The schema now rejects 0 Hz as the driver already does.
- Add MODULE_AUTHOR() as suggested by Markus Elfring.
- Move review references out of the commit messages. There are no
  changes to the transfer or power management paths.
- Reviews:
  https://lore.kernel.org/netdev/b7cb6261-3aee-4449-8756-79775ed712cb@web.de/
  https://lore.kernel.org/netdev/sashiko-outbox-265657@kernel.org/
  https://lore.kernel.org/netdev/sashiko-outbox-265658@kernel.org/
- Link to v9: https://patch.msgid.link/20261211-b4-cs7542-mdio-v9-0-a51569316896@gmail.com

Changes in v9:
- Drop the pending flag and drain path. No late completion was observed
  with the normal divider and matching transaction timeout on Almond+.
- Serialize system sleep transitions with the MDIO bus lock and resume
  access after restoring the divider. Document that resume requires
  retained manual mode.
- Describe how the optional clock-frequency property selects MDC when
  supplied, and how the controller selects a rate when it is absent.
- Exercise the v9 system sleep callbacks on Almond+ using
  pm_test=devices and freeze. With the controller suspended, the test
  changes its divider from 75 to 512 and leaves manual mode enabled.
  Resume restores 75, and PHY ID reads and a PHY register write/read
  succeed before and after the cycle. This test exercises device PM
  without entering a platform sleep state.
- Link to v8: https://patch.msgid.link/20261209-b4-cs7542-mdio-v8-0-d94db449281a@gmail.com

Changes in v8:
- Accept a maximum MDC via clock-frequency and derive a frame budget
  from the APB rate and divider.
- Reject active firmware auto-polling and restore the divider on resume.

Changes in v7:
- Describe firmware-set MDC and the absence of preamble suppression.
- Simplify the driver commit message to describe the final behavior.

---
Fil Dunsky (3):
      dt-bindings: net: Add Cortina CS7542 MDIO controller
      net: mdio: Add Cortina CS7542 bus controller
      MAINTAINERS: Add Cortina CS7542 MDIO controller entry

 .../bindings/net/cortina,cs7542-mdio.yaml          |  61 +++++
 MAINTAINERS                                        |   7 +
 drivers/net/mdio/Kconfig                           |  12 +
 drivers/net/mdio/Makefile                          |   1 +
 drivers/net/mdio/mdio-cs75xx.c                     | 257 +++++++++++++++++++++
 5 files changed, 338 insertions(+)
---
base-commit: a53bed0517b24acc34c90244e81c675f9afa6056
change-id: 20261123-b4-cs7542-mdio-ec44e757e824

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

