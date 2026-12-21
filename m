From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v3 0/2] phy: samsung-usb2: Add Exynos7420 HSIC support
Date: Mon, 21 Dec 2026 00:35:10 +0000
Message-Id: <20261221-phy-samsung-usb2-exynos7420-hsic-v3-0-e13d378aa7ba@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5WQy26EMAxFfwVl3VSJCWQ6q/5H1UUeDqQqMI0BD
 Rrx7/UwXXTZLo9snXvtmyAsGUmcq5souGbK08hQP1Ui9G7sUObILEBBqwGUvPSbJDfQMnZyIQ8
 Sr9s4kTU86ykH6aENqq4TNuAEay4FU74eEW/vD6bFf2CY796fjYJfC2fPjzXhHaEM0zDk+VypA
 D5YtDadnOESTWyjq61T5sSU0MZoPIIRd3ufaZ7Kdtyz6kP29+qrlkoawKbRFpNS+rUbXP585ia
 HfIX/CoGFjXmxLX/EGh1/C/d9/wbee57GfwEAAA==
X-Change-ID: 20261220-phy-samsung-usb2-exynos7420-hsic-b26c033fe52a
To: robh@kernel.org, s.nawrocki@samsung.com, peter.griffin@linaro.org, 
 conor+dt@kernel.org, krzk+dt@kernel.org, vkoul@kernel.org
Cc: devicetree@vger.kernel.org, neil.armstrong@linaro.org, 
 linux-arm-kernel@lists.infradead.org, linux-phy@lists.infradead.org, 
 m.szyprowski@samsung.com, linux-kernel@vger.kernel.org, 
 alim.akhtar@samsung.com, mani@kernel.org, linux-samsung-soc@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813310; l=2304;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=PvMQqxP/vLf/cToZUqad3bULoy1A/9sMmTW302DESYU=;
 b=NHbFXJ/wdlJSEc76b+LxxSO9QPI+E+Bl9mYm5kbHBQ7xOUTGpvJafadXT+8lv87rDZUyB1DrO
 BVAoNka9MmMDRzlFzHwGzL1bEyAkw4TjEFdJOP9QODYOzeHu4MBW1L9
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the nine PHY inputs and add the power sequence for the
internal modem link. This series builds without the FSYS0 clock
changes. A board using the modem also needs the separate Exynos7
FSYS0 clock series to provide the inputs.

Samsung universal7420 lists the bus and bridge clocks on both host
and PHY nodes in arch/arm64/boot/dts/exynos7420.dtsi. The PHY also
programs the EHCI interface during power-up. Keep these clocks for
the full sequence. The default Exynos7420 CAL implementation releases
host reset before setting up HSIC without a separate reset pulse.
The older Exynos5250 implementation uses a different sequence.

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
Jiang Tianyou (2):
      dt-bindings: phy: samsung,usb2-phy: Describe Exynos7420 HSIC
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

