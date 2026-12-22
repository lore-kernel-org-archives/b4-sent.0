From: Erik Peterson <emcp@enser.io>
Subject: [PATCH v3 0/4] ARM: dts: qcom: msm8974-hammerhead: Fix IMU,
 battery status and Wi-Fi
Date: Tue, 22 Dec 2026 23:42:55 +0000
Message-Id: <20261222-b4-hammerhead-imu-mount-matrix-v3-0-46aa9bf73c9d@enser.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42PQU7DMBBFr1J5zdB63KSBFfdALMbJpB4kO8h2o
 qAqd8cOC9i1yzf6ev/PTSWOwkm9Hm4q8iJJplDAPB1U7yhcGWQorPCErdaIYM/gyHuOjmkA8TP
 4aQ4ZPOUoKxhL1KG5XJqGVJF8RR5l3QveP345zfaT+1ytNWEpMdhIoXf1VPEYeM2wVyLqGnKS8
 hS/95mLrrKHFy0aNIxkuqbVA7/09MahPP0sk6qDFvyzlbK7Niw20xKb7nTuRsR/tm3bfgCTHGN
 UUAEAAA==
X-Change-ID: 20261122-b4-hammerhead-imu-mount-matrix-3baa8237755a
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Brian Masney <masneyb@onstation.org>, 
 Luca Weiss <luca@lucaweiss.eu>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797982979; l=2215;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=8bE1vqnDVQ5d8jhjpjF+lcMylHxn0jItsFG11WNVILU=;
 b=EsZJRcZSIKUPqV8wfj5hMlY+Bi5cl2Cgs6BqtygYr0vQ/9tFc/cujgbX7ZQImAenl7g83CAOp
 BivyN8EiBo+CFEs06a6p5xXthGKVF9tm1+rMA1J0XcI8pF7B8KweBoH
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Four fixes for the LG Nexus 5: the IMU probes and has the
right orientation, the battery status follows the charger, and Wi-Fi
survives system suspend.

Tested on a Nexus 5 (D820) with next-20261221. 1/4 was tested with only
device tree changes on top. The other results are from a kernel that also
had the pending MSM8974 IOMMU series [1], which the display needs, and
fixes for other Nexus 5 problems that I will send separately.

      without                        with
1/4   probe fails with -ENXIO        MPU6515, AK8963, BMP280 register
2/4   lying on its left side,        same pose, x = +9.0 m/s^2; upright,
      x = -9.0 m/s^2                 y = +9.8; face up, z = +9.4
3/4   battery Unknown while the      battery Full, as the charger
      charger is Charging
4/4   no Wi-Fi after the first       Wi-Fi works after 10 of 10 short
      s2idle                         s2idle cycles (1 to 6 s)

dtbs_check reports no new warnings for this board.

[1] https://lore.kernel.org/r/20261219-msm8974-iommu-upstream-v2-0-12882002dc07@oss.qualcomm.com

---
Changes in v3:
- Tested on linux-next instead of a 6.16-based kernel (Krzysztof)
- Sent as one series instead of separate patches (Krzysztof)
- Moved the test notes out of the commit messages (Konrad)
- New patch 1/4: the IMU did not probe on linux-next without it
- New patch 4/4
- Link to v2: https://lore.kernel.org/r/20261221-b4-hammerhead-imu-mount-matrix-v2-1-36ae38048f22@enser.io
- Link to v2: https://lore.kernel.org/r/20261221-b4-hammerhead-gauge-supply-v2-1-6dd427d1acd4@enser.io

---
Erik Peterson (4):
      ARM: dts: qcom: msm8974-hammerhead: Power the IMU from lvs1
      ARM: dts: qcom: msm8974-hammerhead: Fix the IMU mount matrix
      ARM: dts: qcom: msm8974-hammerhead: Link the fuel gauge to its charger
      ARM: dts: qcom: msm8974-hammerhead: Keep the Wi-Fi card powered in suspend

 arch/arm/boot/dts/qcom/qcom-msm8974-lge-nexus5-hammerhead.dts | 9 ++++++---
 1 file changed, 6 insertions(+), 3 deletions(-)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261122-b4-hammerhead-imu-mount-matrix-3baa8237755a

Best regards,
--  
Erik Peterson <emcp@enser.io>

