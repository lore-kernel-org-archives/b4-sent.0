From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v4 0/5] phy: samsung-usb2: Add Exynos7420 HSIC support
Date: Mon, 21 Dec 2026 13:27:41 +0000
Message-Id: <20261221-phy-samsung-usb2-exynos7420-hsic-v4-0-322e6107aad7@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5XQwW6DMAwG4Fepcl6mxAmE9bT3mHZwEgOZBrQYU
 FHFuy+lO1Q7dcdfsT7/8VUwjYlYHA9XMdKSOA19DvblIEKLfUMyxZwFKCg1gJKndpWMHc99I2f
 2IOmy9gM7m99aTkF6KIMypqYCUGTmNFKdLvuKj8975tl/UZhu7u/ESOc5757uY8IjkwxD16Xpe
 FABfHDkXF2hzSWKWEY0DpWtcqrJxWg9gRU3vU08DeO6/2fRO/Z89UVLJS1QUWhHtVL6vekwfb/
 mJju+wH9ByGBh31yZL+Ksjn9B8wjqJ0CTQdImGlchOo+P4LZtP0gUgobQAQAA
X-Change-ID: 20261220-phy-samsung-usb2-exynos7420-hsic-b26c033fe52a
To: robh@kernel.org, s.nawrocki@samsung.com, krzk+dt@kernel.org, 
 vkoul@kernel.org, conor+dt@kernel.org, peter.griffin@linaro.org
Cc: linux-kernel@vger.kernel.org, alim.akhtar@samsung.com, 
 m.szyprowski@samsung.com, mani@kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-samsung-soc@vger.kernel.org, 
 linux-phy@lists.infradead.org, devicetree@vger.kernel.org, 
 neil.armstrong@linaro.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859661; l=3277;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=85uSF7DwoJjH+/iX44PuS5DzYDbMtdlsBNVZFL7jTAI=;
 b=sEdcZOWMY1IS6NR0otrEulsJIc7nsVSZxZ5XFKNToGxDhR/vF8gDUz6TnF/HfIAr/7M7S25XD
 brOYUhhdnEgDVmY82tqgRxYjsD+p80g1AutY98VYEwTYuJ0imZ6JMEY
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the nine PHY inputs and add the power sequence for the
internal modem link. This series builds without the FSYS0 clock
changes. A board using the modem also needs the separate Exynos7
FSYS0 clock series to provide the inputs.

Samsung's EHCI, OHCI and USB2 PHY nodes all list the bus and bridge
clocks [1]. The PHY programs the EHCI interface as part of power-up.
Keeping a PHY reference to those shared clocks lets it run that
sequence independently of the host driver's probe and suspend order.

The Exynos7420 CAL code releases host reset before setting up HSIC
and does not issue the separate PHY reset pulse used on Exynos5250
[2]. The last patch follows the Exynos7420 sequence.

[1] https://github.com/project289/android_kernel_samsung_universal7420/blob/cfd6a2f80d15ff7b8e71a8a3c85b4d174c4bf378/arch/arm64/boot/dts/exynos7420.dtsi#L1127-L1155
[2] https://github.com/project289/android_kernel_samsung_universal7420/blob/cfd6a2f80d15ff7b8e71a8a3c85b4d174c4bf378/drivers/usb/phy/phy-samsung-usb2-cal.c#L28-L66

Changes in v4
- Split locking, clock handling and VBUS handling from the new SoC.
- Drop the frequency from the reference clock description.
- Link the downstream clock lists and reset implementation. Keep
  clock ownership and the Exynos7420 reset sequence unchanged.
- Link to v3: https://lore.kernel.org/r/20261221-phy-samsung-usb2-exynos7420-hsic-v3-0-e13d378aa7ba@gmail.com

Changes in v3
- Split the PHY from the clocks as requested by Krzysztof Kozlowski.
- Restore host then HSIC and wait 50 us after a failed isolation.
- Exclude VBUS from the internal HSIC link. Keep the clock assignment
  and normal reset sequence unchanged.
- Link to v2: https://lore.kernel.org/r/20261220-phy-samsung-usb2-exynos7420-hsic-v2-0-54976033741d@gmail.com

Changes in v2
- Rename the two 60 MHz inputs to free and hsic_phy.
- Select a separate Exynos7420 object and explain the reset sequence
  and shared clock requirements.
- Link to v1: https://lore.kernel.org/r/20261220-phy-samsung-usb2-exynos7420-hsic-v1-0-42e5517ef001@gmail.com

Sashiko flagged issues in v2. OpenAI Codex (GPT-6) assisted with
review, code, commit messages and local testing. The changes were
built on v7.4-rc7. They have not been tested on hardware.

---
Jiang Tianyou (5):
      dt-bindings: phy: samsung,usb2-phy: Describe Exynos7420 HSIC
      phy: samsung-usb2: Serialize power callbacks with a mutex
      phy: samsung-usb2: Support additional clocks and rate checks
      phy: samsung-usb2: Allow internal links without VBUS
      phy: samsung-usb2: Add Exynos7420 HSIC support

 .../devicetree/bindings/phy/samsung,usb2-phy.yaml  |  53 ++++++-
 drivers/phy/samsung/Kconfig                        |   5 +
 drivers/phy/samsung/Makefile                       |   1 +
 drivers/phy/samsung/phy-exynos7420-usb2.c          | 158 +++++++++++++++++++++
 drivers/phy/samsung/phy-samsung-usb2.c             |  85 +++++++++--
 drivers/phy/samsung/phy-samsung-usb2.h             |  15 +-
 6 files changed, 301 insertions(+), 16 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-phy-samsung-usb2-exynos7420-hsic-b26c033fe52a

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

