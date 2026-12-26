From: Vladlen Grachev <webholt@gmail.com>
Subject: [PATCH 0/3] arm64: dts: qcom: msm8996-oneplus3t: Boot and USB
 fixes
Date: Sat, 26 Dec 2026 20:32:05 +0000
Message-Id: <20261226-op3t-boot-usb-v1-0-e1592444dcf2@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyMz3fwC4xLdpPz8Et3S4iRdE0OTRBNzw0SLVAtzJaCegqLUtMwKsHn
 RsbW1ADotNWVfAAAA
X-Change-ID: 20261226-op3t-boot-usb-414a471a8e87
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Vladlen Grachev <webholt@gmail.com>, 
 Martin Lillepuu <martin@mlp.ee>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798317136; l=1558;
 i=webholt@gmail.com; s=20261029; h=from:subject:message-id;
 bh=cY5JS/akOEw1Hq9WcbmojWaX9hn1/gYd5+fB76YEAps=;
 b=bnmmtyUCa1SOAv52m6GFJ6w4LpaNdpKx9AciVuJGBTrkkbnLmqcu/eyZT6b87vanXnFa97GXo
 k/5vJLEAS6cA3XEPQeLSqtdWHZIqEEBpZ7X9pmaohsUXNVc0glU5Goz
X-Developer-Key: i=webholt@gmail.com; a=ed25519;
 pk=8kq937AiLEx3pRQ9J+BUXm28cQqT4RyMTPY5dyb04kc=
X-Endpoint-Received: by B4 Relay for webholt@gmail.com/20261029 with auth_id=1356
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The stock bootloader of the OnePlus 3T does not pick its upstream device
tree, and once booted, the phone does not show up as a USB device. This
series fixes that:

- add qcom,msm-id, without which the bootloader does not pick the dtb;
- set USB to peripheral mode, as there is no upstream driver for the
  Type-C controller to switch the role;
- disable USB2 LPM in gadget mode, which delays USB networking by up to
  a second.

The missing CPU OPPs of the 3T are not fixed here: the CPR3 series by
Dmitry Baryshkov already switches it to msm8996pro.dtsi [1]. These
patches do not depend on it, but patch 1 and that patch change
neighbouring lines of msm8996-oneplus3t.dts, so whichever is applied
second needs a three-way merge (git am -3).

Tested on a OnePlus 3T with next-20261204. The USB changes are in
msm8996-oneplus-common.dtsi, so they also apply to the OnePlus 3.

[1] https://lore.kernel.org/all/20261219-cpr3-gfx-v16-54-34de6f321794@oss.qualcomm.com/

---
Vladlen Grachev (3):
      arm64: dts: qcom: msm8996-oneplus3t: Add qcom,msm-id
      arm64: dts: qcom: msm8996-oneplus-common: Set USB to peripheral mode
      arm64: dts: qcom: msm8996-oneplus-common: Disable USB2 LPM in gadget mode

 arch/arm64/boot/dts/qcom/msm8996-oneplus-common.dtsi | 2 ++
 arch/arm64/boot/dts/qcom/msm8996-oneplus3t.dts       | 1 +
 2 files changed, 3 insertions(+)
---
base-commit: fe13a9e3e62e03e2d6daa2754c77a6377b1b12da
change-id: 20261226-op3t-boot-usb-414a471a8e87

Best regards,
-- 
Vladlen Grachev <webholt@gmail.com>

