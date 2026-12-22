From: Devon Openheim <devopenm@proton.me>
Subject: [PATCH 0/3] media: venus: add support for Qualcomm MSM8937
Date: Tue, 22 Dec 2026 07:46:49 +0100
Message-Id: <20261222-b4-msm8937-venus-v1-0-269c86b48b28@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBBFr0JmbSOtUsGrGBfTMsCYtJgOEBPC3
 W11+X7+ezsIJSaBe7VDoo2F55hBnyrwE8aRFPeZwdTGamO0clcVJLTd5aY2iquoxmJbd421OPS
 QtXeigT+/5OP5Z1ndi/xSOuXhUEi5hNFPZZoTjxzPAWWhBMfxBWmhdsKUAAAA
X-Change-ID: 20261221-b4-msm8937-venus-56a809566afd
To: Bryan O'Donoghue <bod@kernel.org>, 
 Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Bjorn Andersson <andersson@kernel.org>, 
 Konrad Dybcio <konradybcio@kernel.org>, Abel Vesa <abelvesa@kernel.org>
Cc: linux-media@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797922010; l=2109;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=x0hf0UNjHuBwwDFGqbP/LmInASGgxuapzy/zEbN3cco=;
 b=ROtroDZ1mcQqYBVRVUNlmeZ26qe92JNJBETyU1H55H91vJWxGn/3ae8ZE7QNv6eIqw/uRwv0n
 wnhCpWvGcamCjq3eeX7nF5Guze+vOYENi7Z1ySSmexi5R2cD3WkZlxv
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This series adds Venus hardware video encode and decode support for
Qualcomm MSM8937:

1. Document the qcom,msm8937-venus devicetree binding schema.
2. Add MSM8937 frequency, bandwidth, and resource tables using
   HFI_VERSION_3XX and the default qcom/venus-3.0/venus.mbn firmware
   in the venus driver.
3. Add the disabled-by-default video-codec@1d00000 node and OPP table
   to msm8937.dtsi, and switch iommu-ctx@16000 (VENUS_NS) to
   qcom,msm-iommu-v1-sec so qcom_iommu_sec_ptbl_init() runs before
   PAS authentication.

Runtime dependency: this series depends at runtime on the separate
gcc-msm8917 clock fix series (clk: qcom: gcc-msm8917: fix Venus
vcodec0 clock configuration) authored by Barnabás Czémán, which fixes
the vcodec0_clk_src parent map and marks gcc_venus0_core0_vcodec0_clk
with BRANCH_HALT_SKIP:

https://patch.msgid.link/20261221-b4-gcc-msm8917-venus-clks-v1-0-3ce1fb96cab8@proton.me

Tested on Motorola Moto G5S (motorola-montana, MSM8937) running Linux
7.4.0 with the separate gcc-msm8917 clock fixes applied:
- Default qcom/venus-3.0/venus.mbn firmware and 4 MiB venus_mem region
  initialized cleanly with iommu sec page table size 135168.
- /dev/video0 (encoder) and /dev/video1 (decoder) registered cleanly
  with unpatched mainline hfi_parser.c.
- mpv --hwdec=v4l2m2m-copy decoded 720p30 H.264 cleanly to EOF with
  zero Venus, HFI, or IOMMU errors in dmesg.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Devon Openheim (3):
      dt-bindings: media: qcom: Document MSM8937 Venus
      media: venus: add MSM8937 resources
      arm64: dts: qcom: msm8937: add Venus video codec node

 .../bindings/media/qcom,msm8937-venus.yaml         | 101 +++++++++++++++++++++
 arch/arm64/boot/dts/qcom/msm8937.dtsi              |  49 +++++++++-
 drivers/media/platform/qcom/venus/core.c           |  49 ++++++++++
 3 files changed, 198 insertions(+), 1 deletion(-)
---
base-commit: 36727e33dc6a7655d52370afb22696a0b418d70c
change-id: 20261221-b4-msm8937-venus-56a809566afd

Best regards,
--  
Devon Openheim <devopenm@proton.me>

