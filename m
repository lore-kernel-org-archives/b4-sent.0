From: David Heidelberg <david@ixit.cz>
Subject: [PATCH 00/10] Add Qualcomm Gen3 (PMI8998/PM660) SPMI PMIC fuel
 gauge support
Date: Wed, 09 Dec 2026 02:15:49 +0100
Message-Id: <20261209-qcom-ported-fuel-gauge-v1-0-44e9c345ec53@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBCF4avIrB2IoVrsVYqLMU50ijU2MUUQ7
 27U5Qfv/RsE9sIBXtkGnv8SxE0JRZ6BGWjqGaVLBq10VWhV4s+4L87OL9yhjTxiTzGtHoqoqnX
 5tKQgnWfPVtYr/G5uh9h+2CxnDfb9AFmmOG96AAAA
X-Change-ID: 20261205-qcom-ported-fuel-gauge-40aa69257fa0
To: Sebastian Reichel <sre@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: Richard Acayan <mailingradian@gmail.com>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>, linux-arm-msm@vger.kernel.org, 
 linux-pm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3107; i=david@ixit.cz;
 h=from:subject:message-id; bh=oTiXS7WDH5GFR5W2GT7xlKl/42giN02AOE2ZdHkNu7M=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrGKvRYavQtz8uPz5rhrk84UWGkSfYrYFpIoyYL
 gpVCdct5OiJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxir0QAKCRBgAj/E00kg
 cttKEADDY8dqI0s2wMno2xuuJVzMzN6WU0v/lfOC8EXRmwkPXZHAA10Fz4Np0gJ59Ksn+hJkehF
 Hsf/2w15EJSI7wPE08a2hufOmHFbhNvc/c2uvMSSBQkOI0KZyH2g2FyRj3pSLJPeyJ1xeGHdUPH
 IV/Eg5VG///bwbjasr3oHC8l/Vc5FDhwc/WX1z8PhZbQ67lMW/qQ9cvN3IWIysUt8jYB+iMBPic
 UOar6NojybFLnjnQdyuzQqfFf3+BUOLOxbD76SinjETFSgZApX0KpLsp3YVdVi51VwvWzYG4+jl
 wc/Jxz+hNl2fZy4A8CXcKbQqs7xDxz1sp56H082ZGc9vmAIGJVWOR+m1I8LI0fWhoLbxTV6Htxa
 G7pBD1CJhsoFDW0quw+lOQWyfKHmp767dtV7DXLWhXKYxbvLjQr5mQBzfqWgzsnwsxNL4lQB3KD
 qb6o6NNOdxufV7dBel5EDG2b41cHjFz9geOXQXhG6g9uvSDlTcoV7C4STM1B+nPfOAyM1ZllBz3
 CO8RLTWS5baJcS2qLQX1EnUJkBzPW3zpDvi6II5Fob/CzWaihpTRBJuaXhppRsZNqBKL1t8LSDJ
 1l7PGl7eEWvFoYIfTGAi/BtqEuwGB1z4smJY4soe2Vp8y4ifAQxLDmfJoAUDN9tTi1ZXbDcfja6
 YF9PbWYJl3Vrqbw==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series introduces a mainline port of the Qualcomm 3rd generation
SPMI PMIC fuel gauge driver (qpnp-fg-gen3 -> qcom_fg_gen3) for PMI8998
and PM660 PMICs, along with complete DT bindings, PMIC nodes,
and board enablement for SDM845 and SDM670.

It's mostly port of existing Android driver, tested and cleaned up for
mainline submission.

The kernel review-prompts found various issues after port, so these has
been fixed in initial submission.

Highlights:
- Full DT binding describing BATT_SOC, BATT_INFO, MEM_IF, PMI8998
  DMA0-DMA2 partitions, all 16 interrupts, RRADC IIO channels, and
  optional NTC thermistor/current-sensing hardware properties.
- Clean MEMIF SRAM transport supporting both DMA (PMI8998) and IMA
  single-word mode (PM660), fixing downstream DMA SEC_ACCESS and
  partition-offset bugs.
- Revision detection via qcom_pmic_get() covering PMI8998 v1/v2 and
  PM660 (including PM660_TSMC_OSC_WA die-temperature calibration).
- Safe hardware init from monitored-battery, hold-soc-while-full,
  ESR clamping, PM suspend/resume/shutdown hooks, and read-only
  debugfs SRAM diagnostics.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
David Heidelberg (10):
      dt-bindings: power: supply: Add Qualcomm Gen3 fuel gauge
      dt-bindings: mfd: qcom,spmi-pmic: Add fuel-gauge child node
      power: supply: Add Qualcomm Gen3 fuel gauge driver
      arm64: dts: qcom: pmi8998: Add fuel gauge node
      arm64: dts: qcom: pm660: Add fuel gauge node
      arm64: dts: qcom: sdm845-xiaomi-beryllium: Enable fuel gauge
      arm64: dts: qcom: sdm845-shift-axolotl: Enable fuel gauge
      arm64: dts: qcom: sdm845-lg-judyln: Enable fuel gauge
      arm64: dts: qcom: sdm845-google: Enable 2nd fuel gauge
      arm64: dts: qcom: sdm670-google: Enable fuel gauge

 .../devicetree/bindings/mfd/qcom,spmi-pmic.yaml    |    5 +
 .../bindings/power/supply/qcom,pmi8998-fg.yaml     |  219 ++
 MAINTAINERS                                        |    8 +
 arch/arm64/boot/dts/qcom/pm660.dtsi                |   37 +
 arch/arm64/boot/dts/qcom/pmi8998.dtsi              |   38 +
 .../boot/dts/qcom/sdm670-google-bonito-tianma.dts  |    1 +
 arch/arm64/boot/dts/qcom/sdm670-google-common.dtsi |   11 +
 arch/arm64/boot/dts/qcom/sdm670-google-sargo.dts   |    1 +
 .../arm64/boot/dts/qcom/sdm845-google-blueline.dts |    1 +
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi |   12 +
 .../boot/dts/qcom/sdm845-google-crosshatch.dts     |    1 +
 arch/arm64/boot/dts/qcom/sdm845-lg-judyln.dts      |    8 +
 arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts  |   12 +
 .../dts/qcom/sdm845-xiaomi-beryllium-common.dtsi   |   11 +
 drivers/power/supply/Kconfig                       |   14 +
 drivers/power/supply/Makefile                      |    1 +
 drivers/power/supply/qcom_fg_gen3.c                | 3773 ++++++++++++++++++++
 17 files changed, 4153 insertions(+)
---
base-commit: 4270fb2ceda67bee93550a31235250223d39708f
change-id: 20261205-qcom-ported-fuel-gauge-40aa69257fa0

Best regards,
--  
David Heidelberg <david@ixit.cz>

