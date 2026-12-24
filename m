From: Erik Peterson <emcp@enser.io>
Subject: [PATCH v2 0/3] media: qcom: camss: Interconnect votes for SDM845
Date: Thu, 24 Dec 2026 03:22:04 +0000
Message-Id: <20261224-b4-camss-sdm845-icc-v2-0-eecdfc9d4822@enser.io>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32PwQ6CMAyGX4XsbHWbCMST72E4bF2RmTDMigRDe
 Hc3vHv8mr9f/66CKXpicS1WEWn27MeQQB8Kgb0JDwLvEgstdaWU1mBLQDMwA7uhKS/gEUG5El2
 DZ0JVi7T5itT5Zbfe2x/z2z4Jp6zKCWuYwEYTsM+jjKdAywT7Ha1VDvWepzF+9m6zyrL/NWYFE
 mRVK+rqWnZO3iik945+FO22bV8+FifW7AAAAA==
X-Change-ID: 20261122-b4-camss-sdm845-icc-1d4cd8c3ec17
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vladimir Zapolskiy <vladimir.zapolskiy@linaro.org>, 
 Loic Poulain <loic.poulain@oss.qualcomm.com>
Cc: Bryan O'Donoghue <bryan.odonoghue@linaro.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Robert Foss <rfoss@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798082525; l=2621;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=DnL94imd+VYIuU5INjzxn2cSJVZlHyaw1Q5MJda5MTo=;
 b=DblAyksucFh4KHKenqWCAJHHXsnZzxLm7WfO2Hwowq7Mpu2Pjt/+alTLgKxmOM9EZ4VfQoCoX
 CTG4n6n2TbOAGie5qgNy4I67RQu5yG+ZzfDRaY19dKRzU4IFUssF4J4
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

CAMSS on SDM845 declares no interconnect paths, so it never votes for
memory bandwidth and runs on whatever the display happens to hold. With
the display off, capture stalls: on a OnePlus 6T, 8 of 10 1080p
captures stopped after 0-1 frames, against 10 of 10 complete with the
display on.

Patch 1 allows the four paths in the binding, patch 2 gives the driver
a bandwidth table for SDM845, and patch 3 adds the paths to sdm845.dtsi.

Patches 1 and 2 are for the media tree and patch 3 for the Qualcomm
tree. The driver gets a NULL path, and so no votes, from a device tree
without the paths, so patch 2 is safe on its own; patch 3 needs patch 1
for dtbs_check.

Tested on a OnePlus 6T on v7.4-rc3, with an out-of-tree IMX519 driver
and sensor nodes: with the display off, 10 of 10 captures of 100 frames
complete through VFE0 and 10 of 10 through VFE1, with no camss errors,
and the camss bandwidth requests go from zero to non-zero while
streaming and back to zero after. With votes on all four paths the same
captures complete, and the aggregate EBI1 vote while streaming is
4434304 kB/s instead of 2337152 kB/s. VFE_LITE and db845c were not
tested. On next-20261221, dt_binding_check, dtbs_check and a W=1 build
of camss add no warnings.

---
Changes in v2:
- Use the QCOM_ICC_TAG_ACTIVE_ONLY and QCOM_ICC_TAG_ALWAYS defines in the
  binding example and in sdm845.dtsi, as the sm6150 binding and
  talos.dtsi do (Bryan)
- Move icc_res_845 next to the other SDM845 tables and drop its comment
- Vote only on the AHB path and the first HF port, as sm6150 and sc7280
  do: capture through VFE0 and VFE1 needs no more, and votes on all four
  paths doubled the DDR bandwidth CAMSS asked for while streaming
- Move the test results from the commit messages to this letter
- Rebase on next-20261221
- Sent under my real name; v1 went out as EMCP333
- Link to v1: https://lore.kernel.org/r/20261122-b4-camss-sdm845-icc-v1-0-0671ef770fd0@enser.io

---
Erik Peterson (3):
      dt-bindings: media: qcom,sdm845-camss: Add interconnects
      media: qcom: camss: Vote interconnect bandwidth on SDM845
      arm64: dts: qcom: sdm845: Add CAMSS interconnects

 .../bindings/media/qcom,sdm845-camss.yaml          | 25 ++++++++++++++++++++++
 arch/arm64/boot/dts/qcom/sdm845.dtsi               | 13 +++++++++++
 drivers/media/platform/qcom/camss/camss.c          | 15 +++++++++++++
 3 files changed, 53 insertions(+)
---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261122-b4-camss-sdm845-icc-1d4cd8c3ec17

Best regards,
--  
Erik Peterson <emcp@enser.io>

