From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH net-next v10 0/3] Add Cortina Systems CS7542 MDIO
 controller support
Date: Sat, 12 Dec 2026 17:58:09 +0300
Message-Id: <20261212-b4-cs7542-mdio-v10-0-acff498e6b00@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/33QzU7DMAwH8FeZciYodpwvTrwH4tCk7hbEWtSWa
 mjau5OOA1UjOMbJ7287VzHxmHkST4erGHnJUx76cgD1cBDp1PRHlrktBYEKLQBqGUmmyRlCeW7
 zIDkRsTOOPZIo6GPkLl/uiS+i51n2fJnF68/N9BnfOM1r3vr2lKd5GL/uzRe4i7/aLCCVtGhb1
 SjWkdrn47nJ749pON/DF/yfY+FakTXsNXij91xvua24XrlxOjSq04hmz2nLXcWp8DK265JK5Nq
 Km1+OiipuCk8hhmggdsZXu9stNxW3hSN61oBdBxT33G15Pbxbfz4prSCi46bbc7/loeK+8DZQG
 4kCemj2PGw4QMVD4Y0BY4MG64Pd8tvt9g0F+Xr9wQIAAA==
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797087489; l=2952;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=GFZgQckrHB1SeHN1/tTiBo78f4OQAMzGbQVt8hhtONw=;
 b=wn/MBMV/dZGj/jXt86ySDDzyGGKyCLeTO4J+vu7ypXhZkpQv96n1N9d2snVdbg2WASelWeorf
 Oafc87FgA4zDNMBI+D8B5dxw5jd2iH0cU1oL2gkhj+kMaokXYfJYUHH
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a Clause 22 MDIO controller with an APB input clock and bounded,
sleepable polling. The driver accepts an optional upper limit for MDC
and preserves a nonzero firmware divider when the board omits it.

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

 .../bindings/net/cortina,cs7542-mdio.yaml          |  61 ++++++
 MAINTAINERS                                        |   7 +
 drivers/net/mdio/Kconfig                           |  12 ++
 drivers/net/mdio/Makefile                          |   1 +
 drivers/net/mdio/mdio-cs75xx.c                     | 222 +++++++++++++++++++++
 5 files changed, 303 insertions(+)
---
base-commit: 82560a7ce5dd73a01856b11124e81fd868e7bf54
change-id: 20261123-b4-cs7542-mdio-ec44e757e824

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

