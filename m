From: Alexandre Hamamdjian <azkali.limited@gmail.com>
Subject: [PATCH 0/2] arm64: dts: qcom: qcs8550-ayaneo-pocket-ds: build and
 PCIe fixes
Date: Thu, 17 Dec 2026 23:13:22 +0700
Message-Id: <20261217-pocketds-fixes-v1-0-3768eb15af77@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMUQqDMBCE4avIPhtIUiy2VxEfbHaqa0ElqyKId
 zfVx4/hn50UUaD0znaKWEVlHBJcnlHomqGFEU4mb/3TWfcw0xh+mFnNVzaoeTE7bgBflJZSNEV
 cQ2qq+rYunx5h/r/QcZw9TxvbcgAAAA==
X-Change-ID: 20261013-pocketds-fixes-9dd1daee2580
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Teguh Sobirin <teguh@sobir.in>
Cc: Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 Alexandre Hamamdjian <azkali.limited@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797524004; l=732;
 i=azkali.limited@gmail.com; s=20260510; h=from:subject:message-id;
 bh=7I1iP64XAgbkPgN+ZTcljwRXiWK3J4tAJPiQXkQdXNI=;
 b=bC7Q1T/dUW1qpLB/cwuS5277lI4KZabxlVm/DdSe/H9j5Tqg32ruzNXK+QtGUDUMsggyoDyKa
 t4gToBtbMDJCah+ItA3ph6r6JB3/VjVuWQfaNsQEXv4ILxN5iH3xDct
X-Developer-Key: i=azkali.limited@gmail.com; a=ed25519;
 pk=I0Z0IdCdQJqNGX+FQUnXhrHg950u3cM6Xzz3YT6JOyQ=
X-Endpoint-Received: by B4 Relay for azkali.limited@gmail.com/20260510 with auth_id=774
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for the Ayaneo Pocket DS: the DTB is not built, and
PERST#/WAKE# are still on the RC nodes. Tested on the device.

Signed-off-by: Alexandre Hamamdjian <azkali.limited@gmail.com>
---
Alexandre Hamamdjian (2):
      arm64: dts: qcom: build the Ayaneo Pocket DS DTB
      arm64: dts: qcom: qcs8550-ayaneo-pocket-ds: move PCIe GPIOs to root ports

 arch/arm64/boot/dts/qcom/Makefile                     |  1 +
 arch/arm64/boot/dts/qcom/qcs8550-ayaneo-pocket-ds.dts | 12 ++++++------
 2 files changed, 7 insertions(+), 6 deletions(-)
---
base-commit: 7689e5ba871e9f586cf016f475187f3a31f645bd
change-id: 20261013-pocketds-fixes-9dd1daee2580

Best regards,
--  
Alexandre Hamamdjian <azkali.limited@gmail.com>

