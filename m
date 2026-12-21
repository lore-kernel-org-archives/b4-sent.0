From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 07:47:51 +0000
Subject: [PATCH] arm64: dts: qcom: sm8250: Add the CDSP's interconnect path
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-sm8250-cdsp-icc-v1-1-bbaa1006f0dc@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOTQrCMBCFr1KydrANsQavIl0k06kZwbRkolRK7
 m6juPwe729TQolJ1KXZVKIXC89xh+7QKAwu3gh43FnpVved7ix4A/Kw+tQCjrIAI4KmXptxMmd
 nJ7UHl0QTr9/S6/Bjefo7Ya5N1eGdEPjkIoYqVTxGWjP8Z6opsOQ5veu1UsoHUbrxr6oAAAA=
X-Change-ID: 20261218-b4-sm8250-cdsp-icc-2e624df47a8f
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>
Cc: Abel Vesa <abelvesa@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797839294; l=1754;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=k4jYs6lPvLRKWt6C/aqweegm+vI8QG7q+5xlxTmwUzk=;
 b=oTs3ernQ0GtdD8bb90AEjVtj9a9bHA3Tj87i4HvkNyjDaRBQYWMurTNbcLKLLSbFFt3s+9jpI
 N08zJzKriiNB2v0uG5G0gldYj+lYh6CU6oKLDBVKnI61IeKg5ZA/EGO
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CDSP node has no interconnects property, so once the compute NoC has
synced its state, nothing votes the CDSP's path to DDR while it boots.
On a Samsung Galaxy Tab S7+ running a v7.2-based kernel, the secure
world then refused to authenticate the CDSP firmware:

  qcom_q6v5_pas 8300000.remoteproc: failed to authenticate image and release reset

The same image loads once the path is voted. The vendor kernel holds
such a vote ("pil-cdsp", the compute DSP's master to EBI) next to its
proxy clock and regulator votes.

qcom_q6v5_prepare() already votes the remoteproc's interconnect path
from start until handover. Describe the path, from the compute NoC's
NPU master (qnm_npu, which carries the CDSP's traffic on SM8250) to EBI,
as sm8350.dtsi does for its CDSP.

The code and this changelog were prepared with the help of an AI coding
assistant. The submitter has reviewed both and takes responsibility for
them.

Signed-off-by: Erik Peterson <emcp@enser.io>
---
---
 arch/arm64/boot/dts/qcom/sm8250.dtsi | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/arch/arm64/boot/dts/qcom/sm8250.dtsi b/arch/arm64/boot/dts/qcom/sm8250.dtsi
index 992284e64d38..3b73edb164b1 100644
--- a/arch/arm64/boot/dts/qcom/sm8250.dtsi
+++ b/arch/arm64/boot/dts/qcom/sm8250.dtsi
@@ -3812,6 +3812,9 @@ cdsp: remoteproc@8300000 {
 
 			power-domains = <&rpmhpd RPMHPD_CX>;
 
+			interconnects = <&compute_noc MASTER_NPU QCOM_ICC_TAG_ALWAYS
+					 &mc_virt SLAVE_EBI_CH0 QCOM_ICC_TAG_ALWAYS>;
+
 			memory-region = <&cdsp_mem>;
 
 			qcom,qmp = <&aoss_qmp>;

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-sm8250-cdsp-icc-2e624df47a8f

Best regards,
--  
Erik Peterson <emcp@enser.io>

