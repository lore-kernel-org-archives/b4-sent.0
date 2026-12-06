From: David Heidelberg <david@ixit.cz>
Subject: [PATCH v9 00/10] input: Add support for the Qualcomm PMI8998 and
 PM660 haptics
Date: Mon, 07 Dec 2026 00:12:51 +0100
Message-Id: <20261207-qcom-pmi8998-haptics-v9-0-96f5d7ab4ee9@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/22NSw6CQBAFr0J6bZvmE5xx5T0MC2haaRM+zowEJ
 dxdwK3LSt6rmsGLU/FwjmZwMqrXvlvBHiLgpuzuglqvDAklOVmy+OS+xaFVY63BphyCskfOcja
 xEN2EYL0OTm467dpr8WP/qh7CYXNti0Z96N17745m2+2JOE7pf2I0SFjmmXB9Suq0qi46aTjyB
 4plWb57qlnZyAAAAA==
X-Change-ID: 20260909-qcom-pmi8998-haptics-c46c81e00fe0
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Lee Jones <lee@kernel.org>, 
 Stephen Boyd <sboyd@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 David Heidelberg <david@ixit.cz>
Cc: Subbaraman Narayanamurthy <subbaraman.narayanamurthy@oss.qualcomm.com>, 
 Kamal Wadhwa <kamal.wadhwa@oss.qualcomm.com>, 
 Fenglin Wu <fenglin.wu@oss.qualcomm.com>, 
 Casey Connolly <casey@connolly.tech>, linux-arm-msm@vger.kernel.org, 
 linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, mfd@lists.linux.dev, 
 phone-devel@vger.kernel.org, Andrey Derkach <gabin278@gmail.com>, 
 Alexey Minnekhanov <alexeymin@minlexx.ru>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=6859; i=david@ixit.cz;
 h=from:subject:message-id; bh=IeVsr2IU2qlpSYnRp63/lpnp9961aTIqRBN49HsamaM=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrFev1rOpo0dEVL885sAJfLWDwWMTqBvYS9XVGz
 cbd4NHa//+JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCaxXr9QAKCRBgAj/E00kg
 ciOdD/4oqaa8O/6nbdh6504SfwnNQtGBvirLd6VFQL+2uPtarKuftUuPHIzY7t0pzhX6dpgGFND
 0CCSDuIDfP9zMQ8E4he7A/oKrXSinPnwTJy9/9uVgIoDZOlzE8dPm7oDrajGrQfEcHF1wYEBEpN
 5AWB2aNT92HHocP+pXKAbHqy4BDHsmKu4qSMxxyqv+6d2pQASJFAiknG70JU+UVCaoa1jRr3Wx7
 vGJpLX29EF+PvuxqAStP9E/MSrMbpX/Vfqr3TBaqFxz1H9VO8gZ7JwjfKUWi49VsNw3fiEPxKHo
 +Sn/3huaqQXlkQBIzgp+KjH59Ifzl9zuq2vgL+YxeJdSY7SzV1ZBSu25evK+c1sg8ubOKrYEmPY
 trp0LJojqYOaoDuDxzKiz/Rxjw1MmBzrnJbTdOVvjQOculDrIgydWEk73JQaVoULgVCM2sXlTtl
 jj98QeyJChoLqhqh7aXHlzcWCiiBQrIkKlpjNt80fUf7P9L4+D/an+1r/VnfDjXabTLGWACeVZd
 7LMpl8y7oQkp5EJF1tabpbT8rwkZEVcV2aiI9AorSaQPI22/0jpnF17fQkYiDD2eESJ3W7aciHI
 waYO5nXrFK8xyKaj4VC6qhanXXcHKZz/S+rjWau+eOb5ZqQX2oNwejjjVRuDajr4lll9pWn6e8/
 lmbWXifNXMMhohg==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The series adds a driver for the haptics module found in the Qualcomm
PMI8998 and PM660 PMICs, used together with SDM845 and SDM660 in phones
such as the OnePlus 6 and 6T, Xiaomi Poco F1, SHIFT6mq and Xiaomi Redmi
Note 7, and enables it on those boards.

The driver supports both linear resonant actuators (LRA) and eccentric
rotating mass (ERM) motors via the memoryless input force-feedback
framework (input_ff_create_memless), driving the module in direct mode
with the drive voltage scaled between 116 mV and the board's configured
qcom,vmax-microvolt.

For LRA actuators, the haptics module measures the resonance while it is
driven. On PMI8998, the measured drive period is read back from the
hardware and used to track resonance drift caused by temperature and
actuator aging; PM660 handles auto-resonance period tracking and error
recovery in hardware.

The actuator type, waveform shape, brake pattern, sample/brake play rate
and auto-resonance detection options are configured from the device tree.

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
Changes in v9:
- Switch the driver to input_ff_create_memless() and drop FF_CUSTOM and the
  custom effect scheduler. (Dmitry)
- Drop qcom,play-mode, qcom,wave-rep-cnt, and qcom,wave-samp-rep-cnt from
  the DT bindings, header, driver, and board DTS files; always drive the
  hardware in direct mode. (Dmitry)
- Drop custom regmap wrappers and call regmap helpers directly, adding a
  dedicated read-check-unlock-write helper for secure HAP_TEST2_REG so no
  read occurs between SEC_ACCESS unlock and write. (Dmitry)
- Set HAP_ILIM_CFG_REG to 800 mA with BIT(0) mask instead of 1000 mA (BIT(1)).
  (Andrey)
- Change the "short" interrupt trigger to IRQ_TYPE_EDGE_RISING in bindings
  and PMIC DTSI files; fix short-circuit fault counting, don't reset sc_count
  when SC_FLAG_BIT is clear, don't skip shutdown on SC_CLR write error, and
  don't spam dev_err() once perm_disable is latched. (Dmitry)
- Guard pmi8998_haptics_auto_res_work() against running before auto_res_ready
  or polling in software on PM660, and restore nominal RATE_CFG when
  auto-resonance is disabled on error or out-of-range period. (Sashiko, Dmitry)
- Defer enabling LRA auto-resonance by 20 ms for all LRA modes (both QWD and
  ZXD_EOP) to avoid auto-resonance errors and HAP_BUSY timeouts on short or
  low-voltage pulses, and use DIV_ROUND_CLOSEST() when computing the VMAX
  register step.
- Serialize suspend/resume/shutdown with input_dev->mutex, use
  disable_work_sync() / disable_delayed_work_sync() in shutdown() with a
  comment explaining why it is needed, and register the devm teardown
  action before IRQ and input registration so works are still cancelled on
  unbind when the input device is inhibited (where input_close_device()
  skips ->close()). (Dmitry, Uwe)
- Factor DT parsing out of probe(), use devm_kzalloc_obj(), drop unused
  macros/headers/alignment, use GENMASK/FIELD_GET, and use consistent
  "if (err)" checks with explicit "return 0" in multi-failure helpers.
  (Dmitry, Uwe, Sashiko)
- Mention PM660 in the driver commit message. (Dmitry)
- Link to v8: https://patch.msgid.link/20261130-qcom-pmi8998-haptics-v8-0-a64ecd72d3bb@ixit.cz

Changes in v8:
- Complete rework, no longer memory-less, supports multiple modes, ERM support, etc.
- Link to v7: https://lore.kernel.org/all/20221015172915.1436236-1-caleb@connolly.tech/

To: David Heidelberg <david@ixit.cz>
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
To: Lee Jones <lee@kernel.org>
To: Stephen Boyd <sboyd@kernel.org>
To: Bjorn Andersson <andersson@kernel.org>
To: Konrad Dybcio <konradybcio@kernel.org>
To: Abel Vesa <abelvesa@kernel.org>
Cc: Andrey Derkach <gabin278@gmail.com>
Cc: Alexey Minnekhanov <alexeymin@minlexx.ru>
Cc: linux-arm-msm@vger.kernel.org
Cc: linux-input@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: linux-kernel@vger.kernel.org
Cc: mfd@lists.linux.dev

---
Alexey Minnekhanov (1):
      arm64: dts: qcom: sdm630-sony-xperia-nile: Add haptics node

David Heidelberg (9):
      dt-bindings: input: Add Qualcomm PMI8998 / PM660 haptics
      dt-bindings: mfd: qcom,spmi-pmic: Allow the PMI8998 haptics child node
      Input: qcom-pmi8998-haptics - Add Qualcomm PMI8998 / PM660 haptics driver
      arm64: dts: qcom: pmi8998: Add haptics node
      arm64: dts: qcom: sdm845-oneplus: Enable haptics
      arm64: dts: qcom: sdm845-xiaomi-beryllium: Enable haptics
      arm64: dts: qcom: sdm845-shift-axolotl: Enable haptics
      arm64: dts: qcom: pm660: Add haptics node
      arm64: dts: qcom: sdm660-xiaomi-lavender: Enable haptics

 .../bindings/input/qcom,pmi8998-haptics.yaml       |  224 ++++
 .../devicetree/bindings/mfd/qcom,spmi-pmic.yaml    |    4 +-
 MAINTAINERS                                        |    9 +
 arch/arm64/boot/dts/qcom/pm660.dtsi                |   11 +
 arch/arm64/boot/dts/qcom/pmi8998.dtsi              |   11 +
 .../boot/dts/qcom/sdm630-sony-xperia-nile.dtsi     |   10 +
 .../arm64/boot/dts/qcom/sdm660-xiaomi-lavender.dts |   10 +
 .../arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi |   15 +
 arch/arm64/boot/dts/qcom/sdm845-shift-axolotl.dts  |   12 +
 .../dts/qcom/sdm845-xiaomi-beryllium-common.dtsi   |   12 +
 drivers/input/misc/Kconfig                         |   14 +
 drivers/input/misc/Makefile                        |    1 +
 drivers/input/misc/qcom-pmi8998-haptics.c          | 1237 ++++++++++++++++++++
 include/dt-bindings/input/qcom,haptics.h           |   36 +
 14 files changed, 1605 insertions(+), 1 deletion(-)
---
base-commit: 909ef7a9a30fa139e69e555e3606680f5cca7726
change-id: 20260909-qcom-pmi8998-haptics-c46c81e00fe0

Best regards,
--  
David Heidelberg <david@ixit.cz>

