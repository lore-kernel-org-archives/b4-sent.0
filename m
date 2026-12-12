From: Marco Mattiolo <marco.mattiolo@runbox.com>
Subject: [PATCH v2 0/5] Introduce Samsung S6SY761 (Google Pixel 3 XL)
 touchscreen.
Date: Sat, 12 Dec 2026 19:23:16 +0100
Message-Id: <20261212-crosshatch_touchscreen-v2-0-fddfb2c4ab62@runbox.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQrCMBBFr1KyNpKktaIr7yFF0nFiIpjITFoqJ
 Xe3rQdw+eD992fBSAFZnKtZEI6BQ4oLmF0lwNv4QBnuCwujTKuNaiRQYvY2g7/lNIBnIMQo28b
 Wtjm42jgtlvGb0IVpC1+7H/PQPxHyWlsNHzgn+mzPo169vyejlkqe3LF1Tiu0vb7QEPs07SG9R
 FdK+QK36i2XzwAAAA==
X-Change-ID: 20261204-crosshatch_touchscreen-64a3a45f32f1
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1731;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=1d0gqRZqRU57wA4KiUNjwQeEkF0fKABSN8pdhRo8a4o=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrHZEfJxWC5Df01rmZR1gDj/8y1vdfupgTybSqZ
 qkwYFFC+fWJAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCax2RHwAKCRBzj5cqntfF
 xz5mD/9GcIPoStzdiHT6bRfbvBJWnXZTINmQdg0MneAyTIf3s63pwiVtFJCDkP/TpjSPh11Sv71
 do/DZmJiVz41Ypu7fw0OcWcKVVCDe6Y7oW/pirN8NIph4ZDhNqo6LEUyStwPreU1ndaRrPMW7dw
 mjZpQuoeXk0dnmsxKmCQ2diH5tjj982ggHQqWrWcqse2FGwIGoQGlI1SOLvhm+BWQItnw/6xUkV
 yzY+KX8w+/qemml1pI/XDW/J7mxxaVwpXlXchiZtbc5wil0Zik/LScO/G8qjTLYEKEAULulxe0D
 Gc8ExsLjESgcEP/7OzlSV+mV6uQLLQ57r2MDl++DZe5SaYHNlai0lL+C7t0NF9egL+VrnxPp5+p
 mJ9rLu2ilc9AIrPDufj1HqYgHzW2oktFN7bP0CpzI3hGPjyjwTFx+h/ugbwoYh58aQn6lhrPA9f
 JaZjWnhlFUHXMvqDnU+SJHdgJZcCUW3hk37loMJIZqf1/fsUa/76OaxQXhwQN1LI62KFSDtqBNj
 0oLAGKXUtUbyYGtuTTSrTvy4y1fee2hEtdRNTdQodeztP+AYmQcWsNAVyAHnlnfLp903hT31BZW
 aiGhXq8BxcYCeWK3Q8ug22lfUgzcKAV/fjxXtLhARX5AJRJG4GVF/W0lxZHA9BT7aJsewuKOA5T
 JgGyUebpLwPCrGQ==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Includes refactoring of the existing S6SY761 driver to support
reset and mode-switch pins. S6SY761 driver is already used by
the Galaxy S9 (Korea version, sdm845-samsung-starqltechn) and
a few others.

Applied and built on top of sdm845-next-20261120, successfully tested
on the relevant Google Pixel 3 XL (google-crosshatch) device.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
---
Changes in v2:
- dt-bindings: rephrase mode-switch-gpios description for clarity
- sdm845-google-blueline.dts: drop blueline's touchscreen node included by mistake
- sdm845-google-crosshatch.dts: relocate i2c2 stanza to where it alphabetically belong
- Link to v1: https://patch.msgid.link/20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com

---
Marco Mattiolo (5):
      dt-bindings: input: touchscreen: samsung,s6sy761: Introduce reset and mode-switch GPIOs
      Input: s6sy761 - Add optional reset GPIO support
      Input: s6sy761 - Add mode-switch support
      arm64: dts: qcom: sdm845-google: Group touchscreen pins, add mode-switch pin
      arm64: dts: qcom: sdm845-google-crosshatch: Add touchscreen support

 .../input/touchscreen/samsung,s6sy761.yaml         |  9 +++++++
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi | 31 ++++++++++++++--------
 .../boot/dts/qcom/sdm845-google-crosshatch.dts     | 22 +++++++++++++++
 drivers/input/touchscreen/s6sy761.c                | 22 +++++++++++++++
 4 files changed, 73 insertions(+), 11 deletions(-)
---
base-commit: 15908e5a31434d8e401f705a065ad534c8a6b22a
change-id: 20261204-crosshatch_touchscreen-64a3a45f32f1

Best regards,
--  
Marco Mattiolo <marco.mattiolo@runbox.com>

