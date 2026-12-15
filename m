From: Ronald Claveau <linux-kernel-dev@aliel.fr>
Subject: [PATCH v6 0/3] Add T7 PWM bus clock support
Date: Tue, 15 Dec 2026 15:45:44 +0100
Message-Id: <20261215-add-t7-sys-pwm-clk-v6-0-1424cd414ba5@aliel.fr>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAJhSIWsC/33QwWrDMAyA4VcpPs9DUuzE6WnvMXawI3k1y9pil
 2yl5N3n9rCFEHb8BfoEuqkiOUlR+91NZZlSSadjjfZpp4aDP76LTlxbEVALPRntmfWl0+Va9Pn
 rUw/jh44gMToMIoSqLp6zxPT9QF/fah9SuZzy9XFjwvv0X25CDRps6FFcF8H3L35MMj7HrO7aR
 EvBbgpUhUiNJwodejushGYpdJtCUwV03LY+iDeMK8H8CgiAm4KpghOmgAIDR1kJ9k8g3P6DrUJ
 HCI6lYTZLYZ7nH3e+OBu7AQAA
X-Change-ID: 20260924-add-t7-sys-pwm-clk-f0eff81bee21
To: =?utf-8?q?Uwe_Kleine-K=C3=B6nig?= <ukleinek@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>
Cc: linux-pwm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-amlogic@lists.infradead.org, 
 Ronald Claveau <linux-kernel-dev@aliel.fr>, 
 Conor Dooley <conor.dooley@microchip.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3618;
 i=linux-kernel-dev@aliel.fr; h=from:subject:message-id;
 bh=/3mKik8d0MkBBitBcruQ4LGN+TSEwAwM21HbT/QF9DE=;
 b=owGbwMvMwCWm1SvKXP3cUInxtFoSQ7Zi0IqITVfYf7hbn9vrbpzuErrjiZNzSfr6X08FmHccX
 Ddrcf3xjlIWBjEuBlkxRZb+uZYn3l0+eubrHvUUmDmsTCBDGLg4BWAiPDUM/xN+5BdXiP1Wzpsj
 n+Q+44Ku9znfuX8865RvLQ9zOPrLPZjhD6cB2/ZJYvwNC5ue/nPqK3UNEHJ//fronze/dZ5oH9q
 Wxw0A
X-Developer-Key: i=linux-kernel-dev@aliel.fr; a=openpgp;
 fpr=DFD863F61375BF917F0012173953305EF1D0EC3E
X-Endpoint-Received: by B4 Relay for linux-kernel-dev@aliel.fr/default with auth_id=744
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The PWM controllers on the Amlogic S4 SoC have a system clock that
controls access to the controller, in addition to the two input
clocks of channels A and B. The A1,C3,T7 which fallback to S4 have
this third clock too.

It is currently not described in the device tree, so it is neither
referenced nor enabled by the driver.

This series adds support for it:

  - patch 1 extends the binding with a third "bus" clock for
    amlogic,meson-s4-pwm, and makes clock-names required for it;
  - patch 2 makes the driver get and enable the optional "bus"
    clock, leaving existing DTS' unaffected;
  - patch 3 describes the system clock in the A1-C3-S4-T7
    device tree for all the PWM controllers.

`dt_binding_check DT_SCHEMA_FILES=pwm-amlogic.yaml` test is ok

W=1 dt_binding_check DT_SCHEMA_FILES=pwm-amlogic.yaml
  SCHEMA  Documentation/devicetree/bindings/processed-schema.json
  CHKDT   /home/rony/CLionProjects/linux-khadas/Documentation/devicetree/bindings
  LINT    /home/rony/CLionProjects/linux-khadas/Documentation/devicetree/bindings
  STYLE   /home/rony/CLionProjects/linux-khadas/Documentation/devicetree/bindings
  DTEX    Documentation/devicetree/bindings/pwm/pwm-amlogic.example.dts
  DTC [C] Documentation/devicetree/bindings/pwm/pwm-amlogic.example.dtb

Process finished with exit code 0

Signed-off-by: Ronald Claveau <linux-kernel-dev@aliel.fr>

---
Changes in v6:
- Patch 2: Handle "bus" clock at any position in clock-names, acquired
           once. (Sashiko)
- Link to v5: https://patch.msgid.link/20261214-add-t7-sys-pwm-clk-v5-0-72108de3dd4e@aliel.fr

Changes in v5:
- Rebase onto next-20261201
- Patch 2: Manage "bus" clk retrieval with recently added
  devm_clk_bulk_get_all(). Uwe's feedback.
- Link to v4: https://patch.msgid.link/20261001-add-t7-sys-pwm-clk-v4-0-8ed2b1e0cdfe@aliel.fr

Changes in v4:
- PATCH 1-2-3: Replace clock name "core" to "bus". Thanks to Chuan's feedback.
- PATCH 1: Remove unnecessary duplicated example. Thanks to Conor's feedback.
- Link to v3: https://lore.kernel.org/r/20260927-add-t7-sys-pwm-clk-v3-0-18d66abea4d1@aliel.fr

Changes in v3:
- PATCH 1: Require the third clock for S4 and all SoC which fallback to it.
- PATCH 3: Add the third clock to A1, C3 and S4.
- Link to v2: https://lore.kernel.org/r/20260925-add-t7-sys-pwm-clk-v2-0-f23a22b71a5c@aliel.fr

Changes in v2:
- PATCH 1: Permits to use "core" clock on S4 SoC and all the ones that fallback to it.
           Rename "clk_a" and "clk_b" to "channel-a" and "channel-b". Thx to Conor's feedback.
- PATCH 3: Rename channel clock-names as done on patch 1.
- Link to v1: https://lore.kernel.org/r/20260924-add-t7-sys-pwm-clk-v1-0-05b91e87f0a9@aliel.fr

---
Ronald Claveau (3):
      dt-bindings: pwm: amlogic: Add bus clock for S4 like
      pwm: meson: Add optional bus clock for S4 PWM
      arm64: dts: amlogic: a1-c3-s4-t7: Add bus clock to PWM controller nodes

 .../devicetree/bindings/pwm/pwm-amlogic.yaml       | 13 +++++--
 arch/arm64/boot/dts/amlogic/amlogic-c3.dtsi        | 28 +++++++++++----
 arch/arm64/boot/dts/amlogic/amlogic-t7.dtsi        | 28 +++++++++++----
 arch/arm64/boot/dts/amlogic/meson-a1.dtsi          | 12 +++++--
 arch/arm64/boot/dts/amlogic/meson-s4.dtsi          | 20 ++++++++---
 drivers/pwm/pwm-meson.c                            | 40 +++++++++++++++++-----
 6 files changed, 108 insertions(+), 33 deletions(-)
---
base-commit: d138596e9f822033490b2e577ec2ea64f2aa246c
change-id: 20260924-add-t7-sys-pwm-clk-f0eff81bee21

Best regards,
--  
Ronald Claveau <linux-kernel-dev@aliel.fr>

