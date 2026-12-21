From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH 0/4] Add support for PMI8950 2-channel SPMI flash LED
Date: Mon, 21 Dec 2026 11:34:11 +0100
Message-Id: <20261221-pmi8950-flash-led-v1-0-47b6344ae892@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/2WMSw7CMAwFr1J5jaUkgvK5CurCSR1iVEIVA0Kqe
 ncSWLKcpzezgHIRVjh1CxR+ico9V7CbDkKifGGUsTI443rrnMX5JofjzmCcSBNOPOI28J4j92S
 8herNhaO8v83z8GN9+iuHRwu1hydl9IVySG36S8K6fgCEf2eemQAAAA==
X-Change-ID: 20261221-pmi8950-flash-led-4ce7efe6a0b1
To: Lee Jones <lee@kernel.org>, Pavel Machek <pavel@kernel.org>, 
 Griffin Kroah-Hartman <griffin@kroah.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Fenglin Wu <quic_fenglinw@quicinc.com>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-leds@vger.kernel.org, 
 devicetree@vger.kernel.org, Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797849251; l=2181;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=MPISiaFWE+nNGsmX7l//Z38fRPIb0t7xF0yoZ4no9Ew=;
 b=GchGBfGE4tp7V3oZ9JgdEQW4HX90hwS6CVHPxYcybB72/oP7qp8bPu5oJ6go0aPJSvbJp/5cj
 Kmh+gif9e3ADtt9QPWSz8rswP0FYjE8Y+fBhLyndHn/u5Fsa3Pf9YDo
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
Devon Openheim (4):
      dt-bindings: leds: qcom,spmi-flash-led: Document PMI8950 flash LED
      leds: flash: leds-qcom-flash: Introduce hardware operations structure
      leds: flash: leds-qcom-flash: Add support for PMI8950 flash LED
      arm64: dts: qcom: pmi8950: Add flash LED node

 .../bindings/leds/qcom,spmi-flash-led.yaml         |  15 +-
 arch/arm64/boot/dts/qcom/pmi8950.dtsi              |   7 +
 drivers/leds/flash/Kconfig                         |   2 +-
 drivers/leds/flash/leds-qcom-flash.c               | 903 ++++++++++++++++++---
 4 files changed, 823 insertions(+), 104 deletions(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261221-pmi8950-flash-led-4ce7efe6a0b1

Best regards,
--  
Devon Openheim <devopenm@proton.me>

