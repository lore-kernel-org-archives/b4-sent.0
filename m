From: Robert Ijtsma <robertijtsma@gmail.com>
Subject: [PATCH v2 0/2] arm64: dts: qcom: sc8180x: add SLIMbus and ADSP APR
 audio support
Date: Mon, 07 Dec 2026 14:18:48 +0100
Message-Id: <20261207-sc8180x-audio-dts-v2-0-76fa3de4de5c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NwQ6DIBAFf8VwLg0QUeyp/9F4UFh0myoNq8bG+
 O9Fe+9xknnzNkYQEYjdso1FWJAwjAnUJWO2b8YOOLrETAlVSCVKTtZII1bezA4DdxPxwpVt5Y3
 WlcxZ2r0jeFzP5qP+Mc3tE+x0hA6jR5pC/Jynizy8f/1FcsGtd15oYwvQ+b0bGnxdbRhYve/7F
 3DWG3TEAAAA
X-Change-ID: 20261207-sc8180x-audio-dts-6d7b9f855914
To: Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, devicetree@vger.kernel.org, 
 linux-sound@vger.kernel.org, Robert Ijtsma <robertijtsma@gmail.com>, 
 Srinivas Kandagatla <srini@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796649530; l=1414;
 i=robertijtsma@gmail.com; s=20261122; h=from:subject:message-id;
 bh=72B9Tuh7bcotBfXeIILov7HqlzneWTtSkTe/B8WpjNw=;
 b=m1BUEC9KQnCxiZe/ku7dDZ85MnPNtbej8iUr8Ybmre1RL0ZkK6bzTkJRZVSccbGghMT2wHW6H
 Y7mJC52hg8bDA1EThPL7WDDBItRuDPbSLJYe9M3kyNINFttRgJC845H
X-Developer-Key: i=robertijtsma@gmail.com; a=ed25519;
 pk=qiDyKVqFicxFIR5sB5m+p9SWPKL2/+mMoiQnUx0C9P0=
X-Endpoint-Received: by B4 Relay for robertijtsma@gmail.com/20261122 with auth_id=1604
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the missing SoC-level audio nodes to sc8180x.dtsi:

1. The LPASS SLIMbus NGD v2.1.0 controller (0x171c0000) and its
   remotely controlled BAM DMA controller (0x17184000), disabled by
   default for board-level opt-in.
2. The APR v2 audio service hierarchy (q6core, q6afe, q6asm, and q6adm)
   under the ADSP GLINK edge, including the SC8180X Q6ASM SMMU stream ID
   (0x1b21) and audio_pd protection domain.

Verified on a Microsoft Surface Pro X SQ2 (SC8180X) with WCD9341 over
SLIMbus and stereo WSA8815 amplifiers over SoundWire.

Signed-off-by: Robert Ijtsma <robertijtsma@gmail.com>
---
Changes in v2:
- Use SMMU SID mask 0x8 on slimbam and slim (Konrad Dybcio).
- Set slimbam num-channels to 23 (reg size 0x2a000, qcom,num-ees = 4)
  matching the SC8180X ADSP bam_sec_config pipe allocation
  (0x0003ffe7 | 0x007c0018 = 0x007fffff).
- Link to v1: https://patch.msgid.link/20261207-sc8180x-audio-dts-v1-0-cfdf058c6e54@gmail.com

---
Robert Ijtsma (2):
      arm64: dts: qcom: sc8180x: add SLIMbus controller and BAM DMA nodes
      arm64: dts: qcom: sc8180x: add ADSP APR audio services

 arch/arm64/boot/dts/qcom/sc8180x.dtsi | 87 +++++++++++++++++++++++++++++++++++
 1 file changed, 87 insertions(+)
---
base-commit: 4843f6873f7c4835e62f2c73ba0fd538e57a2f22
change-id: 20261207-sc8180x-audio-dts-6d7b9f855914

Best regards,
--  
Robert Ijtsma <robertijtsma@gmail.com>

