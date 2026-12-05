From: Fil Dunsky <filipp.dunsky@gmail.com>
Subject: [PATCH v4 0/3] ARM: dts: cortina: Enable CS7542 Almond+
 peripherals
Date: Sat, 05 Dec 2026 22:51:43 +0300
Message-Id: <20261205-b4-cs7542-peripherals-dts-v4-0-f4e93d42533a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/41VXY8bNwz8Kwc/dwt+SJR0KIr+j6IPJCXltsmdL
 7bjJAjy30vf5YrzoknzYBtr7IzIGQ71ZXcch3Ucd7c3X3aHcV6P6/4hHtIvNzu/04c3Y1l7PO8
 ISBCJF0uLH0tOtDwG8vFuHPTdcemn+Ewl0Owl1bkL/ONhzPXTE/effz0/Hz/Y38NPF8JvbxzG+
 w9x6On5tZ3pcSy+v79fT7c3JtqmcvKRsBY3aZ0916rJbE5n9JG7PR92P45Hfar29ua3b8XSS7G
 fPi3ntsCC09EaWIdW/nhzr+u7X+Os37+Hhxfw+nDy5ZyDYZKNkj2PVvz/GbC9MLx5XPfLWYKBi
 46uoPHdf6KGfxtYKUqoQdChAliTUqv8BAEuerhfTh/78rGfLjLgUhFrh1R99vFTJbww+Lu9v10
 e9qd1ruOwnDHIhBpzLqCDtpo+6snvnqiozEEZcjbXbuw8zatdWpjhIk0rDfvkeo3SIc2yu8pMA
 qkVYgCtLSFad4Wh2NRyuUbl3D1NHC3crpkTeEpEiStRnhlmn8JSWrtGicw4aBTSOltGdRgDK6U
 Go9WcWCc163WDKtNGS5BJ8pjccbhQqJswaxIHENTZi2/6gjIqZLj89DzAsYOMDDHsc0Rhs3VBM
 86bvhiQIwIhySyikiHGMA5BE7aJIJzGhWGDGlXmUGhUS1OJYkeZ0Go38c5J1DPmyhsNUxuaSht
 SzfuMuJVGo8QwMRiRW3OnzmXT17gIVAoJV+99SCFIM9RrErOWmaDQrFPSNYoFSLWicEjOIXpvD
 OTEbppbT5WHtl7xGoUFuUQbFTtjgh7v1KirQiwH9aZKpFEgbCrU8MjcYoak9gLQay1ZGs8wMWa
 sS89Kz379dxRio7x3rW8jD/vFPp/GchekEYb1YT09J8IlJaAc62rqdxMRHQ1vpTEpOmvyhF27p
 EgRS+rcwrhK6JuuLTYsixABQzWsksKS2CWTNHNoiIAzxn0zb5rDO8hGZjWlWKAjtFNCtRLbVbV
 5j4mVa5RBZZBc0WYk6qJMxMAgTCoZIf6SEiblzZSKT0OfAqXPSbnE1EVek3MEmWprl0VhRXWDi
 ohHNBvHSsLBfRL2kixTHj6jYBrZIRe7RtXey6QuuUG8F/zdwVzEcswSxoJLHMQdd5fb5249nva
 Hz08X3RmfLptvppYf3GlhKCzFB6VQjoxfGfrEeqbXTPVHTBRMsWKssaqXMrdM/IqJ4UdMfLmIW
 ldkLBGy+prp69ev/wB8i/gL1AcAAA==
X-Change-ID: 20261123-b4-cs7542-peripherals-dts-dfa20a5c748f
To: Russell King <linux@armlinux.org.uk>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Kees Cook <kees@kernel.org>, 
 Tony Luck <tony.luck@intel.com>, 
 "Guilherme G. Piccoli" <gpiccoli@igalia.com>
Cc: linux-arm-kernel@lists.infradead.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Fil Dunsky <filipp.dunsky@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796500303; l=7347;
 i=filipp.dunsky@gmail.com; s=20260930; h=from:subject:message-id;
 bh=OrL5gMNa2DWW5/ZJ3VkXoF+AP903jk014MrRkgBKhEE=;
 b=b9VbkXBOUh87jx/jpcQCjILAMkg6a7qlHCcklLz0ljaoH4ORMs5etutKDzCdfbIZ4idmRmT5i
 1JCSL93DnckD/qxh7ZxNM5ez/+uszUKz9TiqmudbdaRmv4o/Kjuga2c
X-Developer-Key: i=filipp.dunsky@gmail.com; a=ed25519;
 pk=JAYP8e2rJ54DHOmhNtXud8rl1igAaAXoOHxtJmVXI1g=
X-Endpoint-Received: by B4 Relay for filipp.dunsky@gmail.com/20260930 with auth_id=1085
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the CS7542 controllers in cs7542.dtsi and the Almond+ wiring in
cs7542-securifi-almondplus.dts. Enable the peripheral drivers in
multi_v7_defconfig. Platform v9 supplies the minimal bootable SoC and board
descriptions; this series completes them using the subsystem bindings.

Use the global syscon for clocks and seven independent network-engine
resets. Describe all three PCIe Root Ports, with one owner for GPIO92
shared by the Wi-Fi endpoints. Put endpoint addresses and factory NVMEM
cells on the actual PCI children. Both QCA8337 CPU links use rgmii-id,
matching the tested board wiring. The MDIO input is the APB clock, as
confirmed by a differentiating clock-domain measurement on Almond+.

The NAND node describes the AXI clock, interrupt, data aperture and
separate flash reset from the vendor resources and posted NAND v5 binding.
The NAND driver has passed the recorded Almond+ checks; that is driver
evidence, not execution of this publication commit. The board properties
follow the tested OpenWrt integration.

Validation: the final sources pass unsuppressed preprocessing/dtc and
complete board schema validation. Reset/clock specifiers, PCIe addresses,
shared PERST ownership and NVMEM cells were checked explicitly. The final
dependency stack is checked with b4 against the base commit below.
Earlier combined revisions passed full native ARM builds and RAM tests;
no new hardware result is claimed for these DT-only changes.

Clock/reset/pinctrl v6, MDIO v4, Ethernet v4, NAND v5 and PCIe v4 are now
posted. Prerequisites select their published code and binding patches;
independent MAINTAINERS-only additions are not needed by this DTS stack.
The bindings and drivers can proceed through their subsystem trees, with
this board series following once those dependencies are available.
No offload-specific overrides or personal LCD package are included.

Signed-off-by: Fil Dunsky <filipp.dunsky@gmail.com>
---
Changes in v4:
- Refresh the PCIe host dependency to the published v4 driver.
- Drop the deprecated NAND ECC mode property. The existing on-host
  Hamming-256 format comes from the NAND core and Cortina driver.
- Link to v3: https://lore.kernel.org/r/20261130-b4-cs7542-peripherals-dts-v3-0-f9da13176728@gmail.com

Changes in v3:
- Use the published v6 global-control bindings and reset provider.
  The symbolic DTS reset references are unchanged.
- Clock/reset/pinctrl v6: https://lore.kernel.org/all/20261129-cs7542-syscon-v6-0-553dc4c01460@gmail.com/
- Link to v2: https://patch.msgid.link/20261128-b4-cs7542-peripherals-dts-v2-0-ccab93aac77f@gmail.com

Changes in v2:
- Remove the board APB-rate override in the same patch that replaces the
  fixed APB provider, keeping the DTB buildable after every commit
  (sashiko-bot).
- Clarify that the existing watchdog node changes its clock provider; it
  is not newly introduced (sashiko-bot).
- Validate the Almond+ DTB after each of the three patches; final tree
  contents are unchanged from v1.
- Link to v1: https://patch.msgid.link/20261127-b4-cs7542-peripherals-dts-v1-0-7ce24b842b3a@gmail.com

To: Fil Dunsky <filipp.dunsky@gmail.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Kees Cook <kees@kernel.org>
To: Tony Luck <tony.luck@intel.com>
To: "Guilherme G. Piccoli" <gpiccoli@igalia.com>
To: Russell King <linux@armlinux.org.uk>
Cc: linux-arm-kernel@lists.infradead.org
Cc: devicetree@vger.kernel.org
Cc: linux-kernel@vger.kernel.org

---
Fil Dunsky (3):
      ARM: dts: cortina: Describe CS7542 peripheral controllers
      ARM: dts: cortina: Enable Almond+ board peripherals
      ARM: multi_v7_defconfig: Enable CS7542 board peripherals

 .../dts/cortina/cs7542-securifi-almondplus.dts     | 341 ++++++++++++++++++++-
 arch/arm/boot/dts/cortina/cs7542.dtsi              | 321 ++++++++++++++++++-
 arch/arm/configs/multi_v7_defconfig                |  16 +
 3 files changed, 665 insertions(+), 13 deletions(-)
---
base-commit: b6a9fa34ce4187cb69d3c588a4bbffc31ce5db8f
change-id: 20261123-b4-cs7542-peripherals-dts-dfa20a5c748f
prerequisite-message-id: <20261122-b4-cs75xx-v9-0-1fc1b90bd097@gmail.com>
prerequisite-patch-id: 104c6fb668f30ac8c2c5b3b6c524c18caa8808c4
prerequisite-patch-id: e7d503348cbec7558cd084162133f8e34df1c1bc
prerequisite-patch-id: 1d5770db02b983d012f6c58806fbf3f5291a06c9
prerequisite-patch-id: 8515988ae3509d4289a8d845803353f5ed412982
prerequisite-patch-id: 6c0137d52f201d8ec085ee6cc7b2d49af15583d8
prerequisite-patch-id: f591d13e0d394441e3cd28149633c1133bfb79ee
prerequisite-patch-id: b3dad3ee0f7e08ea9e942fd83f3d2a06ff8fb164
prerequisite-patch-id: 4fdf33aaedc9ca7f4d7a59b48e4ae55c497462e4
prerequisite-patch-id: 9b4a468b7b74861017ef533ba0a5574bc14b212e
prerequisite-patch-id: 1f232c94dd3fc0d862203b7c0c1449e6ba9a6859
prerequisite-message-id: <20261120-cs75xx-intc-v5-0-f2be75c5e97c@gmail.com>
prerequisite-patch-id: d1aa6857057b1e76a68ba14d4ea17352ffa90c7e
prerequisite-patch-id: 1fd32c18f2d4a7700528bf45da72b30b62744171
prerequisite-message-id: <20261119-cs75xx-gpio-v6-0-37aeda0aaedd@gmail.com>
prerequisite-patch-id: 7189d6a033e0e18b87b72f3f9b49a1c71a97a2b8
prerequisite-patch-id: a70999df9edd8fbb4ea81ca7e782aa89f52b4a06
prerequisite-message-id: <20261124-cs75xx-i2c-v8-0-d0800b967886@gmail.com>
prerequisite-patch-id: 1ccad6a46a6b3391a0244edbdbc4949b6614e271
prerequisite-patch-id: ac9ec16b2e96d5580a256823ab1330098380ae32
prerequisite-message-id: <20261121-arm-twd-wdt-v9-1-8118d048cfde@gmail.com>
prerequisite-patch-id: e8d416021a43d45b01ac95877bb1c42a46d30153
prerequisite-message-id: <20261124-arm-twd-clock-notifier-v1-1-62933570ae27@gmail.com>
prerequisite-patch-id: 66eb0299dcb45847726974805c675a856fea149d
prerequisite-patch-id: 27fe25055bcadb3c3fbc8b6788f31c2fb791df38
prerequisite-patch-id: ae69b5cca6f4604972300a89411bdca0ea19ab57
prerequisite-patch-id: 55dc4f1e91fc85340c4422438225f50fdf636799
prerequisite-patch-id: 66fccae72a8f951ac0ee182490e98543af29bd89
prerequisite-patch-id: 7fbe9405265ef3d1ec62811415a46c0061afd7c8
prerequisite-patch-id: 07e805007e8d5e0c1d06e50a9ffe799f9d61bb35
prerequisite-patch-id: 5301369d9b5f76a650c5e6c01b63bf10634e9ffe
prerequisite-patch-id: 5e86fea092879a6940e7f098db6cd346ac515837
prerequisite-patch-id: 49ea479e68bcdf4bb792e712130b22cb9cc2d378
prerequisite-patch-id: ebd89772638cdde67204f9859648c532072f8f64
prerequisite-patch-id: 3602aa81630ee3e18d9302c23cba59d483ea9d81
prerequisite-patch-id: 1713798d81d3140dea98cb980a4bac9aa22a3780
prerequisite-patch-id: ead1ebcb89468d700d8875693f405460d6d5a2c8
prerequisite-message-id: <20261124-b4-qca8k-two-byte-header-init-v1-1-c644025b69fa@gmail.com>
prerequisite-patch-id: 48d4c38319b803b22db91864e3321abdb6ab32b0
prerequisite-patch-id: 9d8ec97932a1c3a4c41dad64e27364d395e8821c
prerequisite-patch-id: 1b20a366220308b1864130aaef2a53816101f442
prerequisite-patch-id: 0a571205b2bb84488ae379a21ab734caa9cd15a6
prerequisite-patch-id: b08306581bf5dcd6d5543b00ee75105dc67c2355
prerequisite-patch-id: 6cfb1cf607dff2578799414c3b5c289970aeb7aa
prerequisite-patch-id: 6a6f50f93cfd1e3df21d74b525ecf4882e5c057b
prerequisite-patch-id: 8dd7f2d65905ec5c2dc0bc66b56301048436a6d1

Best regards,
--  
Fil Dunsky <filipp.dunsky@gmail.com>

