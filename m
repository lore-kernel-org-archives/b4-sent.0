From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Subject: [PATCH 0/5] arm64: dts: qcom: sm8550-xiaomi-ishtar: Follow-up
 fixes
Date: Wed, 09 Dec 2026 19:15:45 +0100
Message-Id: <20261209-upstream-ishtar-dts-fixes-v1-0-361388b8e19c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMSw7CMAxEr1J5jaFNQyq4CmKRj0uC1A92ipCq3
 p0Ulm9m3qwgxIkErtUKTO8kaRoLNIcKfLTjgzCFwqBqZRpVX3CZJTPZAZPEbBlDFuzThwSDIV2
 3unVd56H4M9OvKPrt/mdZ3JN83g/3hbNC6NiOPu7Ry0/DyfJgNPYTY3c8w7Z9AdYGWJOiAAAA
X-Change-ID: 20261209-upstream-ishtar-dts-fixes-d6e40343b77c
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796840151; l=1619;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=tJU4KJfjXne/42UjQYRlDK48WR3z6McqmRtMmsaT2iQ=;
 b=uf7tbug8qj5Y+UT72NqDW6bbtIQIxGMqI9laQkQWKvG/t9H0IU+TAwiss/LZgp8g0nsRSYY43
 HN/Q7Ub1YwsA29YFyUOnrJhXuxJw+Rr42fE/Y48sU8Nk4K0T4s5iPsZ
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes for the Xiaomi 13 Ultra devicetree applied as d8c28a57051b, from
an automated review of v1 [1] that I only acted on after it had been
applied: a reserved-memory overlap, the PM8550VS PMICs left disabled,
the PM8010 LDO6 input, the sleep clock and a node name.

Tested on the phone: no reserved-memory overlap warning at boot, the
PM8550VS temperature alarms and thermal zones are registered, no
regulator errors; dtbs_check W=1 reports nothing for this board.

Two points of that review do not apply to this board: orientation-gpios
(pmic_glink_altmode sets the switch orientation on every notification,
and GPIO 11 is one line of an I2C pair here) and a vcc-supply for the
FSA4480 (optional in the binding, and the vendor devicetree names no
supply for it).

[1] https://sashiko.dev/#/patchset/20261204-upstream-ishtar-dts-v1-0-b11242304cd1@gmail.com

---
Zhongyuan Zhang (5):
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Drop the overlapping AOP image region
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Enable the PM8550VS PMICs
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Supply PM8010 LDO6 from BOB1
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Correct the sleep clock frequency
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Rename the VPH_PWR regulator node

 arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts | 49 +++++++++++++----------
 1 file changed, 28 insertions(+), 21 deletions(-)
---
base-commit: 6c353dcfe604092f223c2b4f133925a1c4a9d07b
change-id: 20261209-upstream-ishtar-dts-fixes-d6e40343b77c

Best regards,
--  
Zhongyuan Zhang <zhongyuan026@gmail.com>

