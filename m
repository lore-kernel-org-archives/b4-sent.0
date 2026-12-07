From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH net-next v7 0/3] Add Cortina Systems CS7542 MDIO controller
 support
Date: Mon, 07 Dec 2026 10:54:40 +0300
Message-Id: <20261207-b4-cs7542-mdio-v7-0-6c0301b27eaf@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33PwU7EIBAG4FfZcBYDwwCtJ9/DeCgw7GJsa0pt1
 mz67tJ6sFmix8nM98/MjWWaEmX2dLqxiZaU0ziUwj6cmL90w5l4CqVmIMBICYo75D5bjcD7kEZ
 OHpGsttQAsoI+Jorpuge+sIFmPtB1Zq8/nfzp3sjPW942e0l5Hqevffcid/HXmkVywQ2YIDpBy
 mF4Pvdden/0Y7+HL/A/h8KVQKOpUbLR6p6rIzcVVxvXVrWdiApA33M8cltxLLycbaMXHm2ouP7
 lILDiunDfutZp6aJuqt/NkeuKm8IBGlISYpTojnxd12+ZSOWCAwIAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796630080; l=4883;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=UARhLP80h8G4lxpJP1UJMu6xHXvS3lquOVmIzWuSTKY=;
 b=ANNTQqzDtdJsCFcnUn8l2ZoeGkv+FYcJPXEvapwiJp6X2veMXevg8oK0O3LBjWFgB7TkaD+Df
 eMzHziFbaqUAWj/Rhv7kyD6z2xA3i94/jnZZqIXwSF1fm/6KoYDxzAR
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the CS7542 Clause 22 MDIO controller with bounded, sleepable polling.
The driver is independent of the pending platform series and COMPILE_TEST.
It retains the firmware MDC prescaler while enabling software-initiated
transactions.

Since v4, the driver acquires and enables the APB input required by the binding
before the first register access. The managed clock remains enabled until
the managed MDIO bus is unregistered. Clock lookup or enable failures,
including probe deferral, return before touching registers. No clock-rate
or MDC-divisor programming is added.

The APB source was established previously on Almond+ by changing APB from
150 to 100 MHz while AXI stayed at 150 MHz and comparing MDIO transaction
timing. The binding describes that source. This version excludes the generic
clock-frequency property because the driver retains the firmware divisor.
The exact prescaler encoding remains unestablished.

Validation for v4:
- The actual probe passes 10 allocation, map, clock, registration and
  cleanup-order cases with GCC/Clang ASan/UBSan. The pre-fix probe reproduces
  an MMIO access without an enabled clock under the same helpers.
- Native ARM driver=y object and exact Linux 6.18 driver=m module compile
  with W=1 and KCFLAGS=-Werror; existing configurations are unchanged.
- A read-only consumer probe on the running Almond+ obtained and enabled
  cs7542-apb at 150 MHz. MDIO CFG stayed 00200001; all references were dropped,
  the same OpenWrt boot continued and its watchdog/settings were preserved.
  This exercises the consumer/provider path, not a full live bus reprobe.

Earlier v2/v3 full independent builds, binding checks and RAM PHY read/write
results remain recorded. The transaction logic and firmware prescaler are
unchanged here; the old hardware matrix was not repeated.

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

 .../bindings/net/cortina,cs7542-mdio.yaml          |  55 +++++++++
 MAINTAINERS                                        |   7 ++
 drivers/net/mdio/Kconfig                           |  12 ++
 drivers/net/mdio/Makefile                          |   1 +
 drivers/net/mdio/mdio-cs75xx.c                     | 128 +++++++++++++++++++++
 5 files changed, 203 insertions(+)
---
base-commit: aea6deaf6b3c8a204242a4ca1fdb26e8e74de5fc
change-id: 20261123-b4-cs7542-mdio-ec44e757e824

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

