From: David Heidelberg <david@ixit.cz>
Subject: [PATCH v2 0/3] Link fuel gauge to a charger and resolve default
 defconfig dependencies
Date: Sun, 13 Dec 2026 14:23:35 +0100
Message-Id: <20261213-oneplus-link-bq-fg-v2-0-971328fc8f8e@ixit.cz>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ6CMBBFr0Jm7RjaGCquvIdhQdsBRkmBFghKe
 ncB9y5f8v77KwTyTAFuyQqeZg7cuQ3kKQHTlK4mZLsxyFRmQgqJnaO+nQK27F6oB6xqJMqVNrl
 V1hJsw95TxcsRfRQ/DpN+khn30m40HMbOv4/XWeze34NZoEBSWZ7J8qouVXrnhcez+UARY/wCC
 05tM8QAAAA=
X-Change-ID: 20261212-oneplus-link-bq-fg-ee97bc9d7dde
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 phone-devel@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=1368; i=david@ixit.cz;
 h=from:subject:message-id; bh=FJ9ubDSa6TWgrDhiXrN2XW2XlrBfxU5MQYQWH0Y87Gs=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrHpxcKe3adS1NN9Owng+J96f4tzz9BPk8LaDwM
 SDtp5maPl+JAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCax6cXAAKCRBgAj/E00kg
 ci6kEACjm7LHu3aTVvW02+8HA/IFmSNBoRZB3XjXAhUTI3BwdaCUBSQZRcAAZdEtJKXlCxr/vjB
 WXIMV/HSF5khKw6VvgFanA8p4P5PXMakj1fa6F92ReqnqJeDBo0c2NtCBoiNpvT1jWs8pbS5hAx
 a0X++deSVAN0WSyDHSd/jZnYfHSgpCV6Vm7ppXg1lUXQNK7r8ExOvhNo0tTe2iK1ZhXx0FWeAb/
 ybaNWzhtvgIvUnIkKSA5GrlS3kheXPni0iTBMn9ndcpXeyWOZ0IvbDoGBy5IhFkJIqeJOgM3B2i
 sHhN6APk0u11rJkMTSJvMfD2jcQ132/oQcWoMpeuFFvjooo/gpuDev/XkAs/WQ92up5GXdPrqir
 hG+QPRhJDJR9gfpNtX1QKpvHmOMqrToJbcOLizdh5zGi5UWbqs7STLK+lSt7y3WVsnSBPYvr4kh
 MAoL0+VeysYuDfR96nLCly73CkEur5cgFwbh0S05DdNhG7dOrxpUGI4LfsTr3/oHi4eXvK0bgr6
 11E2Kdmc98BKLlIWRsiADpYslTo2HjeX63nioinZA4/OxY+7pa3olgYSDbKt2OVsV4YiK2om1oV
 c9hNEr9T1Syw7zGBYba7UmSgyE8OhAWWIr9i789s8JPF57QSboj3FgTGbiUsbeTtXL8waLNn/RV
 7fTeEKc+GQJ+55Q==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This patchset will leave us with fuel gauge, charger and RRADC properly
loaded at the boot time, without need of custom (downstream)
sdm845.config.

Signed-off-by: David Heidelberg <david@ixit.cz>
---
Changes in v2:
- Moved bq27xxx from compiled-in to module.
- Added defconfig entries for charger and RRADC. (Sashiko)
- Link to v1: https://patch.msgid.link/20261212-oneplus-link-bq-fg-v1-1-e76962a874f0@ixit.cz

To: Bjorn Andersson <andersson@kernel.org>
To: Konrad Dybcio <konradybcio@kernel.org>
To: Abel Vesa <abelvesa@kernel.org>
To: Rob Herring <robh@kernel.org>
To: Krzysztof Kozlowski <krzk+dt@kernel.org>
To: Conor Dooley <conor+dt@kernel.org>
Cc: linux-kernel@vger.kernel.org
Cc: linux-arm-msm@vger.kernel.org
Cc: devicetree@vger.kernel.org
Cc: phone-devel@vger.kernel.org

---
David Heidelberg (3):
      arm64: defconfig: Move bq27xxx into a module
      arm64: defconfig: Add modules for Qualcomm charger and RRADC
      arm64: dts: qcom: sdm845-oneplus: Link fuel gauge to charger

 arch/arm64/boot/dts/qcom/sdm845-oneplus-common.dtsi | 2 ++
 arch/arm64/configs/defconfig                        | 4 +++-
 2 files changed, 5 insertions(+), 1 deletion(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261212-oneplus-link-bq-fg-ee97bc9d7dde

Best regards,
--  
David Heidelberg <david@ixit.cz>

