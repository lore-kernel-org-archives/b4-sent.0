From: Zhongyuan Zhang <zhongyuan026@gmail.com>
Subject: [PATCH v2 0/6] arm64: dts: qcom: sm8550-xiaomi-ishtar: Follow-up
 fixes
Date: Tue, 15 Dec 2026 18:15:59 +0100
Message-Id: <20261215-upstream-ishtar-dts-fixes-v2-0-a5883c2ebbc4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42OwRKCMAxEf4Xp2SilWNCT/+F4aEuEOhY0qYyOw
 7/b6g94fJvdzb4FI3lksS/egnD27KcxQbUqhBvM2CP4LrGoykrLqtzB48aR0ATwPERD0EWGs38
 iQ6exLlWtbNM4kfI3wu8hxY+nH/PDXtDFXJgd1jCCJTO6IUt3N4WNoaBrOE8EzXqbTYPnONHru
 3CWueyfMbOEEpSWqm1ti3LnDn0w/rpOL8RpWZYPRHVIsfkAAAA=
X-Change-ID: 20261209-upstream-ishtar-dts-fixes-d6e40343b77c
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, phone-devel@vger.kernel.org, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Zhongyuan Zhang <zhongyuan026@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797355004; l=2321;
 i=zhongyuan026@gmail.com; s=20261204; h=from:subject:message-id;
 bh=7rl99KSv8Wbzv9waNcRsmy4z0jD+iruAhuolZnU2PkU=;
 b=Ck6g2SRf8afz69IpoNJjJKLUHv3Pj4IN9/7oszsrry61hp+VmtoBOWZLB3n5vt/7tTnhKTxec
 h9tsvvi53OCBqQu1Y4e4u0v09aD5rCguRdh+3X1WH19PMiRjdSqsA4X
X-Developer-Key: i=zhongyuan026@gmail.com; a=ed25519;
 pk=LXUzJruFhHk72kGUipnMzWjZmowP81WocjfgTfEt5CU=
X-Endpoint-Received: by B4 Relay for zhongyuan026@gmail.com/20261204 with auth_id=1741
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fixes for the Xiaomi 13 Ultra devicetree applied as d8c28a57051b, from
an automated review of v1 [1] that I only acted on after it had been
applied: a reserved-memory overlap, the PM8550VS PMICs left disabled,
the PM8010 LDO6 input, the sleep clock, a node name and a stale
comment.

Tested on the phone: no reserved-memory overlap warning at boot, the
PM8550VS temperature alarms and thermal zones are registered, no
regulator errors; dtbs_check W=1 reports nothing for this board.

Two points of that review do not apply to this board: orientation-gpios
(pmic_glink_altmode sets the switch orientation on every notification,
and GPIO 11 is one line of an I2C pair here) and a vcc-supply for the
FSA4480 (optional in the binding, and the vendor devicetree names no
supply for it).

[1] https://sashiko.dev/#/patchset/20261204-upstream-ishtar-dts-v1-0-b11242304cd1@gmail.com

Tool use (Documentation/process/generated-content.rst): these patches
and their descriptions were prepared with an AI coding assistant,
Claude (claude-opus-5-5), which also ran the tests on the phone. I
reviewed them and take responsibility for them.

---
Changes in v2:
- Split the last patch: the node rename and the comment removal are
  now separate patches (Konrad).
- Dropped the Assisted-by tags; tool use is described above instead.
- Collected Konrad's Reviewed-by on patches 1-4.
- Link to v1: https://patch.msgid.link/20261209-upstream-ishtar-dts-fixes-v1-0-361388b8e19c@gmail.com

---
Zhongyuan Zhang (6):
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Drop the overlapping AOP image region
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Enable the PM8550VS PMICs
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Supply PM8010 LDO6 from BOB1
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Correct the sleep clock frequency
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Rename the VPH_PWR regulator node
      arm64: dts: qcom: sm8550-xiaomi-ishtar: Drop the splash region comment

 arch/arm64/boot/dts/qcom/sm8550-xiaomi-ishtar.dts | 49 +++++++++++++----------
 1 file changed, 28 insertions(+), 21 deletions(-)
---
base-commit: 6c353dcfe604092f223c2b4f133925a1c4a9d07b
change-id: 20261209-upstream-ishtar-dts-fixes-d6e40343b77c

Best regards,
--  
Zhongyuan Zhang <zhongyuan026@gmail.com>

