From: Marco Mattiolo <marco.mattiolo@runbox.com>
Subject: [PATCH 0/5] Introduce Samsung S6SY761 (Google Pixel 3 XL)
 touchscreen.
Date: Fri, 04 Dec 2026 23:13:11 +0100
Message-Id: <20261204-crosshatch_touchscreen-v1-0-9f76ff10eab1@runbox.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWduElsrCqxhj6jilw6I1M4WYE
 O5O0eVb/L+BkjAp3LoNhFZWLrnBXjrAFPJEht/N4Ho3Wtd7g1JUU6iYnrUsmBSFKJvRhyH4axx
 ctNDij1Dk7298f/yty2smrOcN9v0AhqRngnoAAAA=
X-Change-ID: 20261204-crosshatch_touchscreen-64a3a45f32f1
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-input@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Marco Mattiolo <marco.mattiolo@runbox.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1512;
 i=marco.mattiolo@runbox.com; h=from:subject:message-id;
 bh=BOLtCBr/h1PfctcbGFZp2JB2YzsgxOwwsZ1GsMEIxrU=;
 b=owEBbQKS/ZANAwAKAXOPlyqe18XHAcsmYgBrEzr+fHnWdKCO9Ptt/uU8lFDtKdRzu6/QzbvNo
 UoQ/gVPA32JAjMEAAEKAB0WIQQa0L7o5CIZYebcNTFzj5cqntfFxwUCaxM6/gAKCRBzj5cqntfF
 x2XJD/40EKdISkYMU53LZPT95Vmzo2KrZGtQ0iJPYVj+NhvM/cFz/OkosSIc3f5PL+ysLWjZwLe
 3BEcpnL0bzqf+XgY1WX4izhAKzD+KlkqpVpAoRfpo8NAuY+DXLVdA83Q+ccYwvRlZ1M9DJNRRAs
 xqRtwI+XunRtviB1kVOd19R3eDQtnJRSQw1LIrP/6ZsTYlZRF7CIkflk5AYMs32ZK1plhY4z920
 2EBQoNrMm+4WTP1JzBKch9cyFl/WhJjy+5yfLHpYc0WWwgJsOfB0VxHs+1pJcxKKSTJjFFqDoVK
 d/DO1L9qYu+2TeM+4rUW0ikSrXnDP27QQvlbMbW+syAQ0RWFtSbkMWMGYMZ9kQyfeSXBBno4pal
 Fsv1e94mbqFSoYqx4K7iQaTl1xTSPmBRMCniN6C1p7BPImryLDyGLUAmf4xW2NLUDEadGeMI0jG
 JahKDtADXMLugCp1YtXSzSLZ/WQH3KGNNem1MtfV6tVdFZv+YqS8DUIlBfXoLlRQBB3eRZ+g7av
 qZbJ4Qgju0ypxgFeDSvAJX3U0peRwASCoEURBYZdqwkrsjmqw83c8KlTVRrEhH8X6gBByoPCkVu
 Loh+bsLdrf1HsJL9VDJk0mJ9QakuTNmC60xFfSvfCBqsO8bvIfq0CAQawmBvNlyerWQpi9sCpWU
 xhwrY6uPNosUnvg==
X-Developer-Key: i=marco.mattiolo@runbox.com; a=openpgp;
 fpr=1AD0BEE8E4221961E6DC3531738F972A9ED7C5C7
X-Endpoint-Received: by B4 Relay for marco.mattiolo@runbox.com/default with auth_id=1746
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Includes refactoring of the existing S6SY761 driver to support
reset and mode-switch pins. S6SY761 driver is already used by
the Galaxy S9 (Korea version, sdm845-samsung-starqltechn) and
a few others.

Patch 4 includes touchscreen support for blueline (Google Pixel 3).

Applied and built on top of sdm845-next-20261120, successfully tested
on the relevant Google Pixel 3 XL (google-crosshatch) device.

Suggested-by: David Heidelberg <david@ixit.cz>
Signed-off-by: Marco Mattiolo <marco.mattiolo@runbox.com>
---
Marco Mattiolo (5):
      dt-bindings: input: touchscreen: samsung,s6sy761: Introduce reset and mode-switch GPIOs
      Input: s6sy761 - Add optional reset GPIO support
      Input: s6sy761 - Add mode-switch support
      arm64: dts: qcom: sdm845-google: Group touchscreen pins, add mode-switch pin
      arm64: dts: qcom: sdm845-google-crosshatch: Add touchscreen support

 .../input/touchscreen/samsung,s6sy761.yaml         | 10 +++++++
 .../arm64/boot/dts/qcom/sdm845-google-blueline.dts | 19 ++++++++++++-
 arch/arm64/boot/dts/qcom/sdm845-google-common.dtsi | 31 ++++++++++++++--------
 .../boot/dts/qcom/sdm845-google-crosshatch.dts     | 23 +++++++++++++---
 drivers/input/touchscreen/s6sy761.c                | 22 +++++++++++++++
 5 files changed, 90 insertions(+), 15 deletions(-)
---
base-commit: e5aad2bdbbee783611d32599f89cea3f12f9593d
change-id: 20261204-crosshatch_touchscreen-64a3a45f32f1

Best regards,
--  
Marco Mattiolo <marco.mattiolo@runbox.com>

