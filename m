From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH v3 0/4] Add support for PMI8950 2-channel SPMI flash LED
Date: Tue, 22 Dec 2026 14:54:53 +0100
Message-Id: <20261222-pmi8950-flash-led-v3-0-c7502f8772c5@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XOQQ7CIBAF0Ks0rMUARdq68h7GBdCpxbTQQCWap
 ncX6sbERJd/8uflLyiANxDQsViQh2iCcTaFclcg3Ut7BWzalBEjTFDGKJ5GUzcHgrtBhh4P0GK
 uoYIOhCSKovQ3eejMYzPPl3cOd3UDPWcoN5QMgJWXVvf59EXmTm/C7PxzGxZptn5tiBQTzCslS
 s4l1A07Td7Nzu5HQHlDZH8FlgRSAsiKE2BKfArrur4AbB5SrCoBAAA=
X-Change-ID: 20261221-pmi8950-flash-led-4ce7efe6a0b1
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Fenglin Wu <quic_fenglinw@quicinc.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797947713; l=5062;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=3iSfJa0L27CP9YfNsub2QX9fvAAPxGPh0jIUj+NyavI=;
 b=k5BjrND0pnrdyS+PLxQZyw1pErjbMv95vU//A5VjyIyHWB9eVA9PCb2GI/SWWv6I6fGMj0yaI
 bXU/0kef9UwBVM6yK2ISo5/cYXUbN0gPJLJmlBdORUji1duYqnw0Z8X
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds support for the older 2-channel SPMI flash LED
controller found on Qualcomm PMI8950 PMICs (register block at 0xd300),
reusing the existing qcom-flash driver via a small hardware operations
table so MVFLASH support remains unchanged.

Patch overview:
1. Document the qcom,pmi8950-flash-led compatible in the existing
   qcom,spmi-flash-led DT binding.
2. Introduce a qcom_flash_hw_ops vtable in leds-qcom-flash for the
   existing MVFLASH implementation.
3. Add the PMI8950 2-channel flash/torch/external-strobe backend,
   including reaping timed-out flash strobes before enabling torch mode
   so subsequent torch requests do not get stuck returning -EBUSY.
4. Add the disabled-by-default pmi8950_flash node at 0xd300 to
   pmi8950.dtsi.

Board-level enablement for Motorola Moto G5S (montana) is kept separate
because its devicetree series is still under review.

Tested on Motorola Moto G5S (MSM8937 + PMI8950) running 7.4.0:
- Both torch channels (white:flash and white:flash-1) verified at low
  current (~25 mA) with regmap verification on 0-03 (0xd310/0xd342/
  0xd343/0xd346/0xd347/0xd3e4).
- Short flash strobe (250 mA, 100 ms safety timer) verified; hardware
  safety timer expires cleanly (flash-timeout-exceeded).
- Phosh Flashlight toggle via feedbackd verified on hardware.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Changes in v3:
- core: restore managed devm_mutex_init(),
  devm_led_classdev_flash_register_ext(), and devm_add_action_or_reset()
  for hardware shutdown and v4l2_flash_release() to guarantee LIFO
  teardown without a manual .remove callback or v4l2_flash tracking
  array; hold flash_data->lock across entire MVFLASH callbacks, reject
  all post-shutdown register accesses with -ESHUTDOWN (returning state
  false from strobe_get), and clear per-LED enabled and
  current_in_use_ma accounting on shutdown.
- core: explicitly document all intentional behavioral improvements in
  patch 2's commit message.
- pmi8950: narrow FLASH_2CH_STROBE_MASK to preserve PMIC OTP trigger
  bits [1:0]; track sw_strobe_mask separately from torch_chan_mask and
  hw_strobe_mask for strict 3-mode mutual exclusion and guard
  reset_timeout() against active HW strobe; deassert strobe bits before
  asserting them to force a rising edge on SW re-strobe; track
  active_timer_reg and return -EBUSY when a sibling channel requests a
  different shared safety timer; serialize fault_get() with
  flash_data->lock and -ESHUTDOWN and switch SEC_ACCESS + LED_TORCH
  writes to const regmap_multi_reg_write(); always invoke torch_reg_set
  on torch enable, disable ENABLE_CTRL_REG before LED_TORCH_REG on last
  torch off, and clear software masks whenever ENABLE_CTRL_REG is
  zeroed; guard timeout_ms and chan_ua against u32 underflow and
  validate DT lower bounds in qcom_flash_parse_led_dt().
- Link to v2: https://patch.msgid.link/20261221-pmi8950-flash-led-v2-0-03eea740e2b6@proton.me

Changes in v2:
- dt-bindings: scope PMI8950 led-sources, led-2/led-3 rejection, and
  12.5 mA current limits in an allOf if/then/else block so 3/4-channel
  bindings keep their original constraints.
- core: deduplicate shared MVFLASH setup in qcom_mvflash_setup(), add
  shutting_down guards across all enable paths under flash_data->lock,
  parse all DT children and run hw_ops->init() before registering LED
  and V4L2 devices, unregister LEDs/V4L2 explicitly before shutdown and
  mutex_destroy(), store per-LED limits in microamps, and use
  DIV_ROUND_CLOSEST() for V4L2 intensity conversion.
- pmi8950: read-compare LED_TORCH and write via SEC_ACCESS followed
  immediately by regmap_write(); make LED_OFF/strobe-off/external-off
  no-ops when not active; use DIV_ROUND_CLOSEST() for torch stepping;
  track hw_strobe_mask and clear FLASH_2CH_STROBE_HW only when unused;
  share flash programming helper between strobe_set and
  external_strobe_set; compute controller-wide max_flash_curr_reg;
  reset timeouts only when both channels are off and mask fault bits
  per channel; commit state and roll back ENABLE_CTRL_REG only on
  regmap success/failure.
- Link to v1: https://patch.msgid.link/20261221-pmi8950-flash-led-v1-0-47b6344ae892@proton.me

---
Devon Openheim (4):
      dt-bindings: leds: qcom,spmi-flash-led: Document PMI8950 flash LED
      leds: flash: leds-qcom-flash: Introduce hardware operations structure
      leds: flash: leds-qcom-flash: Add support for PMI8950 flash LED
      arm64: dts: qcom: pmi8950: Add flash LED node

 .../bindings/leds/qcom,spmi-flash-led.yaml         |   83 +-
 arch/arm64/boot/dts/qcom/pmi8950.dtsi              |    7 +
 drivers/leds/flash/Kconfig                         |    2 +-
 drivers/leds/flash/leds-qcom-flash.c               | 1454 ++++++++++++++++----
 4 files changed, 1278 insertions(+), 268 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261221-pmi8950-flash-led-4ce7efe6a0b1

Best regards,
--  
Devon Openheim <devopenm@proton.me>

