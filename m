From: David Heidelberg <david@ixit.cz>
Subject: [PATCH v8 0/9] input: Add support for the Qualcomm PMI8998 and
 PM660 haptics
Date: Mon, 30 Nov 2026 01:13:47 +0100
Message-Id: <20261130-qcom-pmi8998-haptics-v8-0-a64ecd72d3bb@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDQAxA0atI1gZSKTLjVcSFTWNNQZ1OrAji3
 R11+Rb/b2ASVQyqbIMoi5pOY4LLM+C+HT+C+k6GgoqSPHn88TRgGNR577Bvw6xsyM+S3UOIOiF
 IaYjS6Xpt6+a2/V9f4fl8wb4fOokrTXgAAAA=
X-Change-ID: 20260909-qcom-pmi8998-haptics-c46c81e00fe0
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 David Heidelberg <david@ixit.cz>
Cc: David Collins <david.collins@oss.qualcomm.com>, 
 Subbaraman Narayanamurthy <subbaraman.narayanamurthy@oss.qualcomm.com>, 
 Kamal Wadhwa <kamal.wadhwa@oss.qualcomm.com>, 
 Fenglin Wu <fenglin.wu@oss.qualcomm.com>, 
 Casey Connolly <casey@connolly.tech>, linux-arm-msm@vger.kernel.org, 
 linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4107; i=david@ixit.cz;
 h=from:subject:message-id; bh=lv0lO7pekkHUZy//la+EDrE0+XQEo/37HQpQiDD8ywc=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrDL/ETQd0yKGaBM9CbzujKVlpMIMY1XHt/jq7q
 cbTZNLxXGSJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCawy/xAAKCRBgAj/E00kg
 ctNpEACJXSLw0xSNvB6deRU7cJNrqZdgSofrbjcrKr37DUoEmNeYQtx+Ql7vdidv03Wo9w92vrT
 U7jEh/sGZCmrKB9OXFeq/iCvfSfnLpkXCIqD+tJ9um8JUh8969i9kSP/Drv0T8X4ABQtd4A/Gfo
 FJlLPNDuD9APFWLXOafJ4pEaFyVh+ujv+JtaoFO+HBd1UPTbRA1VCpdighjlZnrpodtv5BPIX6E
 xUQJZzDexaMt22TMESagfbQRLGRq0mDVpeus4jXvady4Vr4xosMXBlO9m6nh5DyiQQks1wmHT17
 7PMw64u7Y7fHUhGSXVAl9PIyo8bNLvtZ46K8Gg4VKzRnhEFyX36O4BozEiaZlWxgVg9NYGRazBk
 UKENonGbQaCEUe0pBYjomkDTQT7kDEEBUvTsgot914/pMAV0TzZpwRfL1yuktWneCIgWuhQZq9b
 VDyOKjtQhGRIoirZDiFJMcu1cK1/42wNbNEHDnUqFLNkWYX/SEKF1TWRyxMn3EzTsmJ7b5Cr7Sx
 313Z3+mnv9VTLdN7oNC84/d3C0NlIwT1Grk9rV0yFGugCh/+3YSxHMvMXwOESCVtn2kobw2sAU0
 N0zm2L38DeCgZH6TcB1UaQZ6GysOHrZaljPi6Kvu0KBJzSdKe1Q7CjxZylA+un7KMJHCoknlleA
 tASZmficbVHpZwA==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The series adds a driver for the haptics module found in the Qualcomm
PMI8998 and PM660 PMICs, used together with SDM845 and SDM660 in phones
such as the OnePlus 6 and 6T, Xiaomi Poco F1, SHIFT6mq and Xiaomi Redmi
Note 7, and enables it on those boards.

The driver supports both linear resonant actuators (LRA) and eccentric
rotating mass (ERM) motors via the input force-feedback framework,
allowing userspace to upload and play FF_RUMBLE, FF_CONSTANT and
FF_PERIODIC (FF_SINE and FF_CUSTOM) effects and modulate drive strength
via FF_GAIN. Rumble, constant and sine effects use the board's
configured play mode (direct or buffer), with the drive voltage scaling
the amplitude of the waveform. A custom effect carries up to eight
samples, matching the module's 8-sample waveform buffer, and is played
in buffer mode.

For LRA actuators, the haptics module measures the resonance while it is
driven. The measured drive period is read back from the hardware and
used to track resonance drift caused by temperature and actuator aging.

The actuator type, play mode, waveform shape, brake pattern, waveform
and sample repeat counts, sample play rate and auto-resonance detection
options are configured from the device tree, matching the vendor driver.

This is not the hardware handled by the qcom-spmi-haptics driver for
PMIH0108 [1]. That one drives the HAP530_HV module of PMIH0108, which has
separate CFG and PTN register blocks, an 8 KB PCM FIFO and a 50 mV VMAX
step. PMI8998 and PM660 have a single register block at 0xc000, an
8-sample waveform buffer, a 116 mV VMAX step and a different
auto-resonance and fault interface; several register offsets even collide
with different meanings. Fenglin Wu confirmed that the new driver is not
meant to cover it [2], so the compatible strings qcom,pmi8998-haptics and
qcom,pm660-haptics are used on their own, without a qcom,spmi-haptics
fallback, and the qcom,spmi-pmic schema is taught to accept either
haptics binding.

This continues Casey Connolly's v7 series from 2022.

[1] https://lore.kernel.org/linux-input/20260828-qcom-spmi-haptics-v7-0-0367b3ac2e1e@oss.qualcomm.com/
[2] https://lore.kernel.org/linux-input/7dc6b68a-db8d-490a-89aa-596d70d2638c@oss.qualcomm.com/

---
Changes in v8:
- Complete rework, no longer memory-less, supports multiple modes, ERM support, etc.
- Link to v7: https://lore.kernel.org/all/20221015172915.1436236-1-caleb@connolly.tech/

---
David Heidelberg (9):
      dt-bindings: input: Add Qualcomm PMI8998 / PM660 haptics
      dt-bindings: mfd: qcom,spmi-pmic: Allow the PMI8998 haptics child node
      Input: qcom-pmi8998-haptics - Add Qualcomm PMI8998 haptics driver
      arm64: dts: qcom: pmi8998: Add haptics node
      arm64: dts: qcom: sdm845-oneplus: Enable haptics
      arm64: dts: qcom: sdm845-xiaomi-beryllium: Enable haptics
      arm64: dts: qcom: sdm845-shift-axolotl: Enable haptics
      arm64: dts: qcom: pm660: Add haptics node
      arm64: dts: qcom: sdm660-xiaomi-lavender: Enable haptics

 .../bindings/input/qcom,pmi8998-haptics.yaml       |  256 +++
 .../devicetree/bindings/mfd/qcom,spmi-pmic.yaml    |    4 +-
 MAINTAINERS                                        |    9 +
 arch/arm64/boot/dts/qcom/pm660.dtsi                |   11 +
 arch/arm64/boot/dts/qcom/pmi8998.dtsi              |   11 +
 .../arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts |   11 +
 .../arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi |   16 +
 arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts  |   13 +
 .../dts/qcom/sdm845-xiaomi-beryllium-common.dtsi   |   13 +
 drivers/input/misc/Kconfig                         |   13 +
 drivers/input/misc/Makefile                        |    1 +
 drivers/input/misc/qcom-pmi8998-haptics.c          | 2025 ++++++++++++++++++++
 include/dt-bindings/input/qcom,haptics.h           |   46 +
 13 files changed, 2428 insertions(+), 1 deletion(-)
---
base-commit: 909ef7a9a30fa139e69e555e3606680f5cca7726
change-id: 20260909-qcom-pmi8998-haptics-c46c81e00fe0

Best regards,
--  
David Heidelberg <david@ixit.cz>

