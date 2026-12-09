From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH net-next v8 0/3] Add Cortina Systems CS7542 MDIO controller
 support
Date: Wed, 09 Dec 2026 21:56:39 +0300
Message-Id: <20261209-b4-cs7542-mdio-v8-0-d94db449281a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33QzU7EIBAH8FfZcBYDw/BRT76H8VDosItxW1Nqs
 2bTd5fWg02JHiczv/8M3FmmMVFmT6c7G2lOOQ19KdzDiYVL25+Jp67UDAQYKUFxjzxkqxH4tUs
 Dp4BIVltygKygj5Fium2BL6ynifd0m9jrTyd/+jcK05q3zl5Snobxa9s9y038tWaWXHADphOtI
 OWxez5f2/T+GIbrFj7D/xwKVwKNJqek0+rI1Z6biquVa6uaVkQFoI8c99xWHAsvZ9sYREDbVVz
 /chBYcV14aHzjtfRRu+rtZs91xU3hAI6UhBgl+iO3e14fb9efD0IJ6cFSG/d8WZZvWn3/MUICA
 AA=
X-Change-ID: 20261123-b4-cs7542-mdio-ec44e757e824
To: "David S. Miller" <davem@davemloft.net>, 
 Eric Dumazet <edumazet@kernel.org>, Jakub Kicinski <kuba@kernel.org>, 
 Paolo Abeni <pabeni@redhat.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andrew Lunn <andrew@lunn.ch>, 
 Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, Andrew Lunn <andrew+netdev@lunn.ch>
Cc: Willem de Bruijn <willemb@google.com>, netdev@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796842599; l=3879;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=z84gKxAidD0DpNB4dZ0lwTs02Zvr5GvCDTf8opuVhFY=;
 b=sO7sPBeD73+7j+8yZIF2gK4riFKi/Qg0BfaYVLmhpPAm7kga20YdRH0tMVFKr77VECNfCkJqL
 WBKFHtakPkhB4PUXbjtXiMkW0LgiR6rEDRIYypdfqRHDU6bWBe6LjIH
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a Clause 22 MDIO controller with an APB input clock and bounded,
sleepable polling. The driver accepts a requested MDC frequency and
preserves a nonzero firmware divider when the board omits it.

Changes in v8:
- Allow the standard clock-frequency property and size the transaction
  timeout for the selected divider.
- Drain late completions and read the data register before acknowledging
  DONE. Reject firmware auto-poll without writing the controller.
- Restore the divider after system sleep. On Almond+ the requested 1 MHz
  selected divider 75 with the 150 MHz APB clock. Verified read/write,
  timeout recovery and device PM callbacks with a perturbed divider in
  a RAM boot. USB Debian automatically resumed after the RAM test.
- Link to v7: https://patch.msgid.link/20261207-b4-cs7542-mdio-v7-0-6c0301b27eaf@gmail.com

Changes in v7:
- Clarify how the binding treats firmware-set MDC and the absence of preamble suppression.
- Simplify the driver commit message to describe the final behavior.
- Drop report trailers from new code as requested by Andrew Lunn.
- The driver source is unchanged.
- Link to v6: https://patch.msgid.link/20261205-b4-cs7542-mdio-v6-0-228e312ff14b@gmail.com

Changes in v6:
- Give the scheduler a 6 to 20 us delay window between MDIO polls.
  Keep the initial register read and the 10 ms timeout.
- Verify immediate completion, normal completion and timeout using the
  Linux polling macros. Build the ARM driver built-in and for OpenWrt
  as a module.
- Link to the report: https://lore.kernel.org/all/sashiko-outbox-251027@kernel.org/
- Reject clock-frequency in the binding while keeping firmware-set MDC.
  Validate the Almond+ DTB and reject one with clock-frequency added.
- Link to the binding review: https://lore.kernel.org/all/179644615714.3146.7992850630581806957@kernel.org/
- Link to v5: https://patch.msgid.link/20261204-b4-cs7542-mdio-v5-0-c9b9b51bf58d@gmail.com

Changes in v5:
- Rebase onto current net-next after the HiSilicon FEMAC MDIO driver
  was removed (Willem de Bruijn).
- Pick up Rob Herring's Reviewed-by on the unchanged binding.
- Link to v4: https://patch.msgid.link/20261127-b4-cs7542-mdio-v4-0-0e37fc0c47d5@gmail.com

Changes in v4:
- Enable the required APB input before accessing MDIO registers and keep it
  enabled through bus teardown.
- Clarify MANUAL transaction selection and preservation of the firmware
  MDC prescaler.
- Link to v3: https://lore.kernel.org/all/20261126-b4-cs7542-mdio-v3-0-35739a0f3225@gmail.com/

Changes in v3:
- Use sleepable polling in the MDIO bus callbacks.
- Describe the experimentally established APB input and allow the inherited
  optional clock-frequency property.
- Remove the unused private mii_bus pointer.
- Link to v2: https://lore.kernel.org/all/20261123-b4-cs7542-mdio-v2-0-30465e831853@gmail.com/

Changes in v2:
- Drop pending-frame state after Andrew Lunn's review.
- Sort Kconfig/Makefile entries and retain Andrew's Reviewed-by on the
  MAINTAINERS patch only.
- Link to v1: https://lore.kernel.org/all/20261123-b4-cs7542-mdio-v1-0-626d0a0e3b4d@gmail.com/

---
Fil Dunsky (3):
      dt-bindings: net: Add Cortina CS7542 MDIO controller
      net: mdio: Add Cortina CS7542 bus controller
      MAINTAINERS: Add Cortina CS7542 MDIO controller entry

 .../bindings/net/cortina,cs7542-mdio.yaml          |  56 +++++
 MAINTAINERS                                        |   7 +
 drivers/net/mdio/Kconfig                           |  12 ++
 drivers/net/mdio/Makefile                          |   1 +
 drivers/net/mdio/mdio-cs75xx.c                     | 230 +++++++++++++++++++++
 5 files changed, 306 insertions(+)
---
base-commit: aea6deaf6b3c8a204242a4ca1fdb26e8e74de5fc
change-id: 20261123-b4-cs7542-mdio-ec44e757e824

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

