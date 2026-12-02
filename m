From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Subject: [PATCH 0/2] remoteproc: qcom_wcnss: Vote VDD_MX/VDD_PX again on
 pronto-v1/v2
Date: Wed, 02 Dec 2026 14:49:19 +0100
Message-Id: <20261202-pronto-v1-send-v1-0-dff86afc652f@atlr-engineering.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAN8hEGsC/yWMwQqDMBBEf0X23IUkpQr9ldJDElfdUjaSVSmI/
 95ELwNvmHk7KGUmhWezQ6aNlZMUsLcG4uRlJOS+MDjjWlsC55xkSbhZVJIenTGPEO+mG3wL5TR
 nGvh3Cl/vi3UNH4pLtdRF8EoYspc41erLsiqeems7OI4/3Qo8JZMAAAA=
X-Change-ID: 20261202-pronto-v1-send-2005bc307fa6
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>, 
 Val Packett <val@packett.cool>, 
 Konrad Dybcio <konrad.dybcio@oss.qualcomm.com>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Luca Weiss <luca@lucaweiss.eu>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org, 
 Luca Weiss <luca.weiss@fairphone.com>, 
 Alexandre Rapaille <arapaille@atlr-engineering.com>, stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796219360; l=1718;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=JHFMbYOYmNV/GQ/w2r24rYR4OHic6/RukJYeq/Tb5Ig=;
 b=JJyN5gA8haULokX5WdnnEPuQ2ClpA9Z5cFcNft8NPus64L9Ox1ry2KGmSBPuMs3pW8YXXQPCt
 NxaHPBCxdeCB/P607Vm90XF5n4es9Y6RqtmYs7nuD0aKVTq37TP+R5n
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Since commit 3dbc90b9c22e, qcom_wcnss no longer requests the MX and PX
regulators on pronto-v1/v2 when CX is a power domain (msm8974 today): it
asks for "vddcx" only and gets a dummy. Patch 1 restores the vote.
Patch 2 then makes msm8974 ask MX for its own range instead of the
msm8916 one, which pm8841_s1 rejects.

Tested on a Fairphone 2 with next-20261201 (plus Sasha's drm/msm build
fix [1], which it needs without IOMMU_API), same config each time, Wi-Fi
up at every boot:

                  WCNSS on pm8841_s1         s1 vote   "unsupportable"
  next-20261201   none (dummy vddcx only)    675 mV    no
  + patch 1       vddmx (request rejected)   675 mV    yes
  + patches 1-2   vddmx 950-1050 mV          950 mV    no

With both patches, 10/10 reboots came up with the vote and Wi-Fi.
pronto-v3 (msm8917/8937/8953/8976) is not tested: no hardware here.
Its vregs list has no PD regulators, so it still takes the skip branch.

dtbs_check over the 14 msm8974/apq8074 DTBs gives the same output with
and without patch 2.

[1] https://lore.kernel.org/r/20261130141501.1793800-1-sashal@kernel.org

Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
Alexandre Rapaille (2):
      remoteproc: qcom_wcnss: Request the MX and PX regulators on pronto-v1/v2
      ARM: dts: qcom: msm8974: Use pronto-v1 for the WCNSS remoteproc

 arch/arm/boot/dts/qcom/qcom-msm8974.dtsi | 2 +-
 drivers/remoteproc/qcom_wcnss.c          | 8 ++------
 2 files changed, 3 insertions(+), 7 deletions(-)
---
base-commit: 20eef29b7c8465ac98d7dd6d6f2ac07a8d8056ca
change-id: 20261202-pronto-v1-send-2005bc307fa6

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

