From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH net-next v9 0/3] Add Cortina Systems CS7542 MDIO controller
 support
Date: Fri, 11 Dec 2026 17:35:09 +0300
Message-Id: <20261211-b4-cs7542-mdio-v9-0-a51569316896@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33QzU7EIBAH8FfZcBYDw/BRT76H8VBg2MW4rWlrs
 2bTd5fWg02JHiczv/8M3NlIQ6aRPZ3ubKA5j7nvStE8nFi4tN2ZeI6lZiDASAmKe+RhtBqBX2P
 uOQVEstqSA2QFfQyU8m0LfGEdTbyj28Refzrjp3+jMK156+wlj1M/fG27Z7mJv9bMkgtuwETRC
 lIe4/P52ub3x9Bft/AZ/udQuBJoNDklnVZHrvbcVFytXFvVtCIpAH3kuOe24lh4OdumIALaWHH
 9y0FgxXXhofGN19In7aq3mz3XFTeFAzhSElKS6I/c7nl9vF1/PgglpAdLbTpyt+dNxV3hscHoE
 Rtwst3zZVm+AZbgZASBAgAA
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796999710; l=2244;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=0lgshRHrtUnOoy4IZemRNF2hNqmoMIACPxoHxmx4NdI=;
 b=k6WN0DppAu9TIR/oJPUyll7g1eWU1tgU9ioYdMfoe/+6JL88Ki4tBj0303+5WGPKkauyJ3H8I
 VgL8mZcoLfUD/DxJARIuqyyK5PJclgQYi9BnxZAFw374Oh8qiWJbGZY
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a Clause 22 MDIO controller with an APB input clock and bounded,
sleepable polling. The driver accepts an optional upper limit for MDC
and preserves a nonzero firmware divider when the board omits it.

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

 .../bindings/net/cortina,cs7542-mdio.yaml          |  60 ++++++
 MAINTAINERS                                        |   7 +
 drivers/net/mdio/Kconfig                           |  12 ++
 drivers/net/mdio/Makefile                          |   1 +
 drivers/net/mdio/mdio-cs75xx.c                     | 221 +++++++++++++++++++++
 5 files changed, 301 insertions(+)
---
base-commit: 71a58f7ebc7cdd7a9aa4de60749280058e1044a7
change-id: 20261123-b4-cs7542-mdio-ec44e757e824

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

