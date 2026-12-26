From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v5 0/5] phy: samsung-usb2: Add Exynos7420 HSIC support
Date: Sat, 26 Dec 2026 11:50:02 +0000
Message-Id: <20261226-phy-samsung-usb2-exynos7420-hsic-v5-0-e116e4d745e1@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/5XQwW6DMAwG4FdBOS9T4gTMetp7TDs4iSmZBrQEU
 FHVd19Kd6h6ao+/Yn3+47NIPEZOYlecxchLTHHocyjfCuFb6vcsY8hZgIJKAyh5aFeZqEtzv5d
 zciD5tPZDQpvf2hS9dFB5ZUzDJZDIzGHkJp62FV/ft5xm98N+urr/EyMf57x7uo0JR4mlH7ouT
 rtCeXAeGbGpyeYSZagCGSRl65waxhCsY7DiqrcxTcO4bv9Z9IY9X33RUkkLXJYauVFKf+47ir/
 vucmGL/AqCBks7QdW+SJodXgEzT2onwBNBlmbYLAmQkePoH0VtBk0AFxphUQB78HL5fIHpOBG4
 CECAAA=
X-Change-ID: 20261220-phy-samsung-usb2-exynos7420-hsic-b26c033fe52a
To: robh@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, 
 vkoul@kernel.org, peter.griffin@linaro.org, s.nawrocki@samsung.com
Cc: m.szyprowski@samsung.com, linux-arm-kernel@lists.infradead.org, 
 neil.armstrong@linaro.org, linux-kernel@vger.kernel.org, 
 linux-samsung-soc@vger.kernel.org, devicetree@vger.kernel.org, 
 alim.akhtar@samsung.com, linux-phy@lists.infradead.org, mani@kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285802; l=4603;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=kgGIWChHY4tF42UrZEQeqZKadI/8KhVpL+7fjdw0uDE=;
 b=PolIOwtdRB5RC7mUu9yNpyfRGWf385spwuXqC2lMDIReMyZRNt1vCpXekcH0JZqV1F055hT5c
 8d3tfJUh6EnD6XONg/kG2mQrVkuxtqsKngyC6cHOhq9dEnpFOmVbuq+
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Describe the nine PHY inputs and add the power sequence for the
internal modem link. This series builds without the FSYS0 clock
changes. A board using the modem also needs the separate Exynos7
FSYS0 clock series to provide the inputs.

Samsung's downstream exynos7420.dtsi lists all nine gates on the EHCI,
OHCI and USB2 PHY nodes [1]. Clock ownership across host and PHY
remains open for review.

The Exynos7420 CAL code releases host reset before setting up HSIC
and does not issue the separate PHY reset pulse used on Exynos5250
[2]. The last patch follows the Exynos7420 sequence.

[1] https://github.com/project289/android_kernel_samsung_universal7420/blob/cfd6a2f80d15ff7b8e71a8a3c85b4d174c4bf378/arch/arm64/boot/dts/exynos7420.dtsi#L1127-L1155
[2] https://github.com/project289/android_kernel_samsung_universal7420/blob/cfd6a2f80d15ff7b8e71a8a3c85b4d174c4bf378/drivers/usb/phy/phy-samsung-usb2-cal.c#L28-L67

Changes in v5
- Rename example phandle host_aclk to phy_aclk and align binding commit
  message with the downstream clock evidence.
- Set and verify extra clock rates and ref_rate before enabling PHY
  clocks, snapshot every rate-configured extra clock before changing rates, roll
  back modified rates in dependency order on any power_on() failure, and
  restore them when the last powered instance powers off.
- Use devm_regulator_get_optional() so non-ENODEV errors propagate.
- Program HOSTOVRCURCTL after releasing HOSTPHYCTRL0_PHYSWRSTALL so the
  override is not lost while the host block is held in reset (Samsung's
  drivers/usb/phy/phy-samsung-usb2.c:242-252 writes it before
  samsung_exynos5_cal_usb2phy_enable() with a REVISIT comment asking to
  move it below that call; this driver follows that recommendation), and
  reuse the full configure sequence when PMU isolation fails on
  power-off.
- Log clock rate mismatches and restore failures, keeping rates_changed
  set until every clock restores, and roll back ref_rate/ref_reg_val on
  power_on() failure.
- Add a Kconfig prompt, COMPILE_TEST coverage and MAINTAINERS entry for
  phy-exynos7420-usb2.c. Cite the vendor CAL commit and lines.
- Preserve the nine-clock interface and Exynos7420 CAL reset sequence.
- Link to v4: https://lore.kernel.org/r/20261221-phy-samsung-usb2-exynos7420-hsic-v4-0-322e6107aad7@gmail.com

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

Sashiko flagged issues in v2 and v4. This revision has not been tested on
hardware.

---
Jiang Tianyou (5):
      dt-bindings: phy: samsung,usb2-phy: Describe Exynos7420 HSIC
      phy: samsung-usb2: Serialize power callbacks with a mutex
      phy: samsung-usb2: Support additional clocks and rate checks
      phy: samsung-usb2: Allow internal links without VBUS
      phy: samsung-usb2: Add Exynos7420 HSIC support

 .../devicetree/bindings/phy/samsung,usb2-phy.yaml  |  53 ++++-
 Documentation/driver-api/phy/samsung-usb2.rst      |  13 +-
 MAINTAINERS                                        |   1 +
 drivers/phy/samsung/Kconfig                        |  11 ++
 drivers/phy/samsung/Makefile                       |   1 +
 drivers/phy/samsung/phy-exynos7420-usb2.c          | 177 +++++++++++++++++
 drivers/phy/samsung/phy-samsung-usb2.c             | 218 +++++++++++++++++++--
 drivers/phy/samsung/phy-samsung-usb2.h             |  19 +-
 8 files changed, 474 insertions(+), 19 deletions(-)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-phy-samsung-usb2-exynos7420-hsic-b26c033fe52a

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

